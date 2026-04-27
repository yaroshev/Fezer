-- ============================================================================
-- FEZER V2 - CORE SCHEMA
-- 5 query-surface tables (object, location, event, relationship, users)
-- 2 tenancy tables (org, org_member)
-- Existing tables (users, notifications, chats, chat_messages,
--   chat_participants, user_credentials) are untouched.
-- ============================================================================
-- Run against Supabase Postgres. Safe to re-run (IF NOT EXISTS everywhere).
-- ============================================================================

-- ---------------------------------------------------------------------------
-- 0. EXTENSIONS
-- ---------------------------------------------------------------------------

create extension if not exists "pg_trgm";

-- ---------------------------------------------------------------------------
-- 1. TABLES
-- ---------------------------------------------------------------------------

-- TENANCY --------------------------------------------------------------------

create table if not exists api.org (
    id              uuid primary key default gen_random_uuid(),
    name            text not null,
    slug            text unique not null,
    image_url       text,
    parent_id       uuid references api.org(id),
    created_by      uuid not null references api.users(id),
    created_at      timestamptz not null default now(),
    updated_at      timestamptz not null default now(),
    meta            jsonb not null default '{}'::jsonb
);

-- MEMBERSHIP -----------------------------------------------------------------

create table if not exists api.org_member (
    id              uuid primary key default gen_random_uuid(),
    org_id          uuid not null references api.org(id) on delete cascade,
    user_id         uuid not null references api.users(id) on delete cascade,
    role            text not null default 'member',
    joined_at       timestamptz not null default now(),
    unique (org_id, user_id),
    constraint org_member_role_check
        check (role in ('owner', 'admin', 'member', 'field_crew', 'viewer'))
);

-- WHAT - universal object spine ----------------------------------------------

create table if not exists api.object (
    id              uuid primary key default gen_random_uuid(),
    org_id          uuid not null references api.org(id),
    type            text not null,
    name            text not null,
    status          text not null default 'active',
    meta            jsonb not null default '{}',
    created_by      uuid references api.users(id),
    created_at      timestamptz not null default now(),
    updated_at      timestamptz not null default now()
);

-- WHERE - append-only location history ---------------------------------------

create table if not exists api.location (
    id              uuid primary key default gen_random_uuid(),
    object_id       uuid not null references api.object(id) on delete cascade,
    org_id          uuid not null references api.org(id),
    lat             double precision,
    lng             double precision,
    label           text,
    site_id         uuid references api.object(id),
    source          text not null default 'manual',
    recorded_by     uuid references api.users(id),
    recorded_at     timestamptz not null default now()
);

-- WHEN + HOW - immutable audit log -------------------------------------------

create table if not exists api.event (
    id              uuid primary key default gen_random_uuid(),
    object_id       uuid not null references api.object(id) on delete cascade,
    org_id          uuid not null references api.org(id),
    type            text not null,
    actor_id        uuid references api.users(id),
    payload         jsonb not null default '{}',
    occurred_at     timestamptz not null default now()
);

-- CONNECTIONS - temporal edges between objects --------------------------------

create table if not exists api.relationship (
    id              uuid primary key default gen_random_uuid(),
    subject_id      uuid not null references api.object(id) on delete cascade,
    predicate       text not null,
    target_id       uuid not null references api.object(id) on delete cascade,
    org_id          uuid not null references api.org(id),
    created_by      uuid references api.users(id),
    valid_from      timestamptz not null default now(),
    valid_until     timestamptz,
    meta            jsonb not null default '{}',
    created_at      timestamptz not null default now(),
    constraint no_self_relationship check (subject_id <> target_id)
);

-- ---------------------------------------------------------------------------
-- 2. INDEXES
-- ---------------------------------------------------------------------------

-- org
create index if not exists idx_org_parent on api.org(parent_id);

-- org_member
create index if not exists idx_orgm_org    on api.org_member(org_id);
create index if not exists idx_orgm_user   on api.org_member(user_id);

-- object
create index if not exists idx_obj_org     on api.object(org_id);
create index if not exists idx_obj_type    on api.object(org_id, type);
create index if not exists idx_obj_status  on api.object(org_id, status);
create index if not exists idx_obj_created on api.object(created_by);
create index if not exists idx_obj_name    on api.object using gin(name gin_trgm_ops);
create index if not exists idx_obj_meta    on api.object using gin(meta);

-- location (current = max recorded_at per object_id)
create index if not exists idx_loc_obj     on api.location(object_id, recorded_at desc);
create index if not exists idx_loc_org     on api.location(org_id, recorded_at desc);
create index if not exists idx_loc_site    on api.location(site_id, recorded_at desc);

-- event (latest first per object)
create index if not exists idx_evt_obj     on api.event(object_id, occurred_at desc);
create index if not exists idx_evt_org     on api.event(org_id, occurred_at desc);
create index if not exists idx_evt_actor   on api.event(actor_id, occurred_at desc);
create index if not exists idx_evt_type    on api.event(org_id, type, occurred_at desc);
create index if not exists idx_evt_payload on api.event using gin(payload);

-- relationship (active edges)
create index if not exists idx_rel_subj    on api.relationship(subject_id)
    where valid_until is null;
create index if not exists idx_rel_tgt     on api.relationship(target_id)
    where valid_until is null;
create index if not exists idx_rel_pred    on api.relationship(org_id, predicate)
    where valid_until is null;

-- ---------------------------------------------------------------------------
-- 3. HELPER FUNCTIONS
-- ---------------------------------------------------------------------------

create or replace function api.user_in_org(oid uuid)
returns boolean
language sql stable security definer
set search_path to 'api', 'pg_catalog'
as $$
    select exists (
        select 1 from api.org_member
        where org_id = oid and user_id = auth.uid()
    );
$$;

create or replace function api.user_org_role(oid uuid)
returns text
language sql stable security definer
set search_path to 'api', 'pg_catalog'
as $$
    select role from api.org_member
    where org_id = oid and user_id = auth.uid()
    limit 1;
$$;

-- True if current user has an active granted_access edge to this target (bypasses RLS; used in policies only).
create or replace function api.user_has_granted_access_to_target(p_target_id uuid)
returns boolean
language sql stable security definer
set search_path to 'api', 'pg_catalog'
as $$
    select exists (
        select 1
        from api.relationship g
        where g.target_id = p_target_id
          and g.predicate = 'granted_access'
          and g.valid_until is null
          and g.subject_id = auth.uid()
    );
$$;

-- Current location for any object (one-row convenience)
create or replace function api.current_location(p_object_id uuid)
returns table (
    lat         double precision,
    lng         double precision,
    label       text,
    site_id     uuid,
    source      text,
    recorded_at timestamptz
)
language sql stable security invoker
as $$
    select lat, lng, label, site_id, source, recorded_at
    from api.location
    where object_id = p_object_id
    order by recorded_at desc
    limit 1;
$$;

-- Latest event of a given type for an object
create or replace function api.latest_event(p_object_id uuid, p_type text)
returns table (
    id          uuid,
    type        text,
    actor_id    uuid,
    payload     jsonb,
    occurred_at timestamptz
)
language sql stable security invoker
as $$
    select id, type, actor_id, payload, occurred_at
    from api.event
    where object_id = p_object_id and type = p_type
    order by occurred_at desc
    limit 1;
$$;

-- ---------------------------------------------------------------------------
-- 4. TRIGGERS
-- ---------------------------------------------------------------------------

-- updated_at auto-maintenance
create or replace function api.trg_set_updated_at()
returns trigger language plpgsql as $$
begin
    new.updated_at = now();
    return new;
end;
$$;

do $$ begin
    if not exists (
        select 1 from pg_trigger where tgname = 'trg_org_updated_at'
    ) then
        create trigger trg_org_updated_at
            before update on api.org
            for each row execute function api.trg_set_updated_at();
    end if;

    if not exists (
        select 1 from pg_trigger where tgname = 'trg_object_updated_at'
    ) then
        create trigger trg_object_updated_at
            before update on api.object
            for each row execute function api.trg_set_updated_at();
    end if;
end $$;

-- ---------------------------------------------------------------------------
-- 5. ROW-LEVEL SECURITY
-- ---------------------------------------------------------------------------

alter table api.org              enable row level security;
alter table api.org_member       enable row level security;
alter table api.object           enable row level security;
alter table api.location         enable row level security;
alter table api.event            enable row level security;
alter table api.relationship     enable row level security;

-- ORG (read: member, write: admin) ------------------------------------------

create policy org_select on api.org
    for select to authenticated
    using (api.user_in_org(id));

create policy org_insert on api.org
    for insert to authenticated
    with check (created_by = auth.uid());

create policy org_update on api.org
    for update to authenticated
    using (api.user_org_role(id) in ('owner', 'admin'));

-- ORG_MEMBER (read: same org, write: admin) ----------------------------------

create policy orgm_select on api.org_member
    for select to authenticated
    using (api.user_in_org(org_id));

create policy orgm_insert on api.org_member
    for insert to authenticated
    with check (api.user_org_role(org_id) in ('owner', 'admin'));

create policy orgm_update on api.org_member
    for update to authenticated
    using (api.user_org_role(org_id) in ('owner', 'admin'));

create policy orgm_delete on api.org_member
    for delete to authenticated
    using (api.user_org_role(org_id) in ('owner', 'admin'));

-- OBJECT (read: same org, create: admin/member, edit: admin or owner) --------

create policy obj_select on api.object
    for select to authenticated
    using (
        api.user_in_org(org_id)
        or api.user_has_granted_access_to_target(id)
        or exists (
            select 1
            from api.relationship link
            where link.subject_id = id
              and link.valid_until is null
              and link.predicate in ('attached_to', 'child_of')
              and api.user_has_granted_access_to_target(link.target_id)
        )
        or exists (
            select 1
            from api.relationship alloc
            where alloc.subject_id = id
              and alloc.valid_until is null
              and alloc.predicate = 'allocated_to_task'
              and api.user_has_granted_access_to_target(alloc.target_id)
        )
        or (
            type = 'task'
            and (meta ? 'parent_task_id')
            and api.user_has_granted_access_to_target((api.object.meta->>'parent_task_id')::uuid)
        )
    );

create policy obj_insert on api.object
    for insert to authenticated
    with check (
        api.user_in_org(org_id)
        and api.user_org_role(org_id) in ('owner', 'admin', 'member')
    );

create policy obj_update_admin on api.object
    for update to authenticated
    using (
        api.user_org_role(org_id) in ('owner', 'admin')
    );

create policy obj_update_own on api.object
    for update to authenticated
    using (
        api.user_org_role(org_id) = 'member'
        and created_by = auth.uid()
    );

create policy obj_delete on api.object
    for delete to authenticated
    using (api.user_org_role(org_id) in ('owner', 'admin'));

-- LOCATION (read: same org, append: admin/member/field_crew) -----------------

create policy loc_select on api.location
    for select to authenticated
    using (api.user_in_org(org_id));

create policy loc_insert on api.location
    for insert to authenticated
    with check (
        api.user_in_org(org_id)
        and api.user_org_role(org_id) in ('owner', 'admin', 'member', 'field_crew')
    );

-- EVENT (read: same org, append: admin/member/field_crew) --------------------

create policy evt_select on api.event
    for select to authenticated
    using (api.user_in_org(org_id));

create policy evt_insert on api.event
    for insert to authenticated
    with check (
        api.user_in_org(org_id)
        and api.user_org_role(org_id) in ('owner', 'admin', 'member', 'field_crew')
    );

-- RELATIONSHIP (read: same org, write: admin/member) -------------------------

create policy rel_select on api.relationship
    for select to authenticated
    using (
        api.user_in_org(org_id)
        or (
            subject_id = auth.uid()
            and predicate = 'granted_access'
            and valid_until is null
        )
        or (
            valid_until is null
            and predicate in (
                'granted_access',
                'attached_to',
                'child_of',
                'allocated_to_task'
            )
            and api.user_has_granted_access_to_target(api.relationship.target_id)
        )
    );

create policy rel_insert on api.relationship
    for insert to authenticated
    with check (
        api.user_in_org(org_id)
        and api.user_org_role(org_id) in ('owner', 'admin', 'member')
    );

create policy rel_update on api.relationship
    for update to authenticated
    using (
        api.user_org_role(org_id) in ('owner', 'admin', 'member')
        or (
            subject_id = auth.uid()
            and predicate = 'granted_access'
        )
    );

create policy rel_delete on api.relationship
    for delete to authenticated
    using (api.user_org_role(org_id) in ('owner', 'admin'));

-- ---------------------------------------------------------------------------
-- 6. GRANTS
-- ---------------------------------------------------------------------------

grant usage on schema api to anon, authenticated;

grant select, insert, update    on api.org          to authenticated;
grant select, insert, update,
                        delete  on api.org_member   to authenticated;
grant select, insert, update,
                        delete  on api.object       to authenticated;
grant select, insert            on api.location     to authenticated;
grant select, insert            on api.event        to authenticated;
grant select, insert, update,
                        delete  on api.relationship to authenticated;

grant execute on function api.user_in_org(uuid)           to authenticated;
grant execute on function api.user_org_role(uuid)         to authenticated;
grant execute on function api.user_has_granted_access_to_target(uuid) to authenticated;
grant execute on function api.current_location(uuid)      to authenticated;
grant execute on function api.latest_event(uuid, text)    to authenticated;

-- ---------------------------------------------------------------------------
-- 7. CONVENIENCE VIEWS
-- ---------------------------------------------------------------------------

-- Current location per object (one row each)
create or replace view api.v_current_location as
select distinct on (l.object_id)
    l.object_id,
    l.lat,
    l.lng,
    l.label,
    l.site_id,
    l.source,
    l.recorded_by,
    l.recorded_at
from api.location l
order by l.object_id, l.recorded_at desc;

grant select on api.v_current_location to authenticated;

-- Object snapshot: current state + location + last event + active assignments
create or replace view api.v_object_snapshot as
select
    o.id,
    o.org_id,
    o.type,
    o.name,
    o.status,
    o.meta,
    o.created_by,
    o.created_at,
    loc.lat,
    loc.lng,
    loc.label       as location_label,
    loc.recorded_at as location_as_of
from api.object o
left join api.v_current_location loc on loc.object_id = o.id;

grant select on api.v_object_snapshot to authenticated;

-- ---------------------------------------------------------------------------
-- 8. CROSS-ORG RPCs  (security definer - bypass RLS intentionally)
-- ---------------------------------------------------------------------------

-- Resolve a QR code to minimal tool info, visible to any authenticated user.
-- Returns one row if found, zero rows if not. Never exposes full meta.
create or replace function api.resolve_qr(p_qr_code text)
returns table (
    object_id       uuid,
    object_name     text,
    object_type     text,
    object_status   text,
    image_url       text,
    org_id          uuid,
    org_name        text,
    org_slug        text,
    is_member       boolean,
    has_pending     boolean
)
language sql stable security definer
set search_path to 'api', 'pg_catalog'
as $$
    select
        o.id,
        o.name,
        o.type,
        o.status,
        o.meta ->> 'image_url',
        o.org_id,
        g.name,
        g.slug,
        exists (
            select 1 from api.org_member
            where org_id = o.org_id and user_id = auth.uid()
        ),
        exists (
            select 1 from api.event
            where object_id = o.id
              and type = 'access_request'
              and actor_id = auth.uid()
              and (payload ->> 'status') = 'pending'
        )
    from api.object o
    join api.org g on g.id = o.org_id
    where o.meta ->> 'qr_code' ilike p_qr_code
    limit 1;
$$;

-- Request access to an object (and its org). Creates an event the org admins
-- can see. Idempotent: silently no-ops if a pending request already exists.
create or replace function api.request_access(
    p_object_id uuid,
    p_message   text default null
)
returns uuid
language plpgsql security definer
set search_path to 'api', 'pg_catalog'
as $$
declare
    v_org_id  uuid;
    v_uid     uuid := auth.uid();
    v_evt_id  uuid;
begin
    -- look up the object's org
    select org_id into strict v_org_id
    from api.object where id = p_object_id;

    -- already a member? nothing to request
    if exists (select 1 from api.org_member where org_id = v_org_id and user_id = v_uid) then
        return null;
    end if;

    -- already pending? return existing event id
    select id into v_evt_id
    from api.event
    where object_id = p_object_id
      and type = 'access_request'
      and actor_id = v_uid
      and (payload ->> 'status') = 'pending'
    limit 1;

    if v_evt_id is not null then
        return v_evt_id;
    end if;

    -- create the request event
    v_evt_id := gen_random_uuid();
    insert into api.event (id, object_id, org_id, type, actor_id, payload)
    values (
        v_evt_id,
        p_object_id,
        v_org_id,
        'access_request',
        v_uid,
        jsonb_build_object(
            'status',  'pending',
            'message', coalesce(p_message, '')
        )
    );

    return v_evt_id;
end;
$$;

-- Admin responds to an access request: approve (inserts org_member) or deny.
-- Updates the immutable event payload via security definer (normal users can't UPDATE events).
create or replace function api.respond_access_request(
    p_event_id  uuid,
    p_approved  boolean,
    p_role      text default 'member'
)
returns boolean
language plpgsql security definer
set search_path to 'api', 'pg_catalog'
as $$
declare
    v_org_id   uuid;
    v_actor_id uuid;
    v_caller   uuid := auth.uid();
    v_role     text;
begin
    select org_id, actor_id into strict v_org_id, v_actor_id
    from api.event
    where id = p_event_id and type = 'access_request';

    v_role := (select role from api.org_member where org_id = v_org_id and user_id = v_caller);
    if v_role is null or v_role not in ('owner', 'admin') then
        raise exception 'Not authorized';
    end if;

    update api.event
    set payload = payload || jsonb_build_object(
        'status',      case when p_approved then 'approved' else 'denied' end,
        'responded_by', v_caller::text,
        'responded_at', now()::text
    )
    where id = p_event_id;

    if p_approved then
        insert into api.org_member (id, org_id, user_id, role, joined_at)
        values (gen_random_uuid(), v_org_id, v_actor_id, p_role, now())
        on conflict (org_id, user_id) do nothing;
    end if;

    return true;
end;
$$;

grant execute on function api.resolve_qr(text)              to authenticated;
grant execute on function api.request_access(uuid, text)    to authenticated;
grant execute on function api.respond_access_request(uuid, boolean, text) to authenticated;

-- Tasks shared via granted_access (subject = collaborator user, target = task): list for current user.
-- Security definer so visibility does not depend on RLS on relationship/object for the client.
create or replace function api.tasks_shared_with_me(
    p_include_completed boolean default false,
    p_limit int default 500
)
returns setof api.object
language sql
stable
security definer
set search_path to 'api', 'pg_catalog'
as $$
    select o.*
    from api.object o
    inner join api.relationship r
        on r.target_id = o.id
        and r.predicate = 'granted_access'
        and r.valid_until is null
        and r.subject_id = auth.uid()
    where o.type = 'task'
      and o.status <> 'archived'
      and (
          p_include_completed
          or o.status <> 'completed'
      )
    order by o.created_at desc
    limit least(greatest(p_limit, 1), 2000);
$$;

revoke all on function api.tasks_shared_with_me(boolean, int) from public;
grant execute on function api.tasks_shared_with_me(boolean, int) to authenticated;

-- Attachments linked by attached_to (target = task or checklist item, etc.).
create or replace function api.attachment_objects_for_target(p_target_id uuid)
returns setof api.object
language sql
stable
security definer
set search_path to 'api', 'pg_catalog'
as $$
    select o.*
    from api.object o
    inner join api.relationship r
        on r.subject_id = o.id
       and r.predicate = 'attached_to'
       and r.valid_until is null
       and r.target_id = p_target_id
    where o.type = 'attachment'
      and o.status <> 'archived'
      and (
          api.user_has_granted_access_to_target(p_target_id)
          or exists (
              select 1
              from api.object t
              where t.id = p_target_id
                and api.user_in_org(t.org_id)
          )
          or exists (
              select 1
              from api.relationship c
              where c.subject_id = p_target_id
                and c.predicate = 'child_of'
                and c.valid_until is null
                and api.user_has_granted_access_to_target(c.target_id)
          )
      );
$$;

revoke all on function api.attachment_objects_for_target(uuid) from public;
grant execute on function api.attachment_objects_for_target(uuid) to authenticated;
