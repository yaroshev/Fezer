-- Run in Supabase SQL Editor. Creates api.ensure_user_self (no-arg RPC the iOS app calls)
-- and api.ensure_personal_org (bootstrap personal org + owner member).
-- Then: NOTIFY reloads PostgREST schema cache so RPCs appear immediately.

-- ---------------------------------------------------------------------------
-- ensure_user_self: mirror auth.users -> api.users for FK (e.g. org.created_by)
-- ---------------------------------------------------------------------------

create or replace function api.ensure_user_self()
returns void
language plpgsql
security definer
set search_path to 'api', 'auth', 'pg_catalog'
as $$
declare
    v_uid uuid := auth.uid();
begin
    if v_uid is null then
        raise exception 'Not authenticated';
    end if;

    if not exists (select 1 from auth.users au where au.id = v_uid) then
        raise exception 'auth.users row missing for %', v_uid;
    end if;

    insert into api.users (id, email, first_name, last_name, role, created_at, updated_at)
    select
        au.id,
        coalesce(au.email, ''),
        nullif(trim(coalesce(au.raw_user_meta_data->>'first_name', '')), ''),
        nullif(trim(coalesce(au.raw_user_meta_data->>'last_name', '')), ''),
        'user',
        now(),
        now()
    from auth.users au
    where au.id = v_uid
    on conflict (id) do nothing;
end;
$$;

revoke all on function api.ensure_user_self() from public;
grant execute on function api.ensure_user_self() to authenticated;

-- ---------------------------------------------------------------------------
-- ensure_personal_org: idempotent personal org (calls ensure_user_self first)
-- ---------------------------------------------------------------------------

create or replace function api.ensure_personal_org()
returns uuid
language plpgsql
security definer
set search_path to 'api', 'auth', 'pg_catalog'
as $$
declare
    v_uid    uuid := auth.uid();
    v_slug   text;
    v_org_id uuid;
begin
    if v_uid is null then
        raise exception 'Not authenticated';
    end if;

    perform api.ensure_user_self();

    v_slug := 'personal-' || v_uid::text;

    select o.id into v_org_id
    from api.org o
    where o.slug = v_slug
    limit 1;

    if v_org_id is not null then
        insert into api.org_member (id, org_id, user_id, role, joined_at)
        values (gen_random_uuid(), v_org_id, v_uid, 'owner', now())
        on conflict (org_id, user_id) do nothing;
        return v_org_id;
    end if;

    begin
        insert into api.org (id, name, slug, created_by)
        values (gen_random_uuid(), 'Personal Workspace', v_slug, v_uid)
        returning id into v_org_id;
    exception
        when unique_violation then
            select o.id into v_org_id
            from api.org o
            where o.slug = v_slug
            limit 1;
    end;

    if v_org_id is null then
        raise exception 'Could not resolve personal org for slug %', v_slug;
    end if;

    insert into api.org_member (id, org_id, user_id, role, joined_at)
    values (gen_random_uuid(), v_org_id, v_uid, 'owner', now())
    on conflict (org_id, user_id) do nothing;

    return v_org_id;
end;
$$;

revoke all on function api.ensure_personal_org() from public;
grant execute on function api.ensure_personal_org() to authenticated;

notify pgrst, 'reload schema';
