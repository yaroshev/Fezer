-- Gamification: Points events, totals, and RPC
-- Safe to run multiple times (uses IF NOT EXISTS guards)

-- 1) Enum-like validation via CHECK constraint (simple and portable)
-- Allowed values mirror the iOS catalog: clock_in_on_time, task_completed, received_thumbs_up, first_login, custom

create table if not exists api.points_events (
    id uuid primary key default gen_random_uuid(),
    user_id uuid not null references api.users(id) on delete cascade,
    event_type text not null,
    metadata jsonb not null default '{}'::jsonb,
    points integer not null,
    occurred_at timestamptz not null default now(),
    constraint chk_points_events_type check (
        event_type in ('clock_in_on_time', 'task_completed', 'received_thumbs_up', 'first_login', 'custom')
    )
);

-- Indexes for common queries
create index if not exists idx_points_events_user on api.points_events(user_id);
create index if not exists idx_points_events_time on api.points_events(occurred_at desc);

-- 2) Compute rule points centrally to keep client and server in sync
-- This function maps event types to points centrally
create or replace function api.award_points(
    p_user_id uuid,
    p_event_type text,
    p_metadata jsonb default '{}'::jsonb
)
returns api.points_events
language plpgsql
security definer
set search_path = public
as $$
declare
    v_points integer;
    v_event api.points_events;
begin
    if p_event_type = 'clock_in_on_time' then v_points := 2;
    elsif p_event_type = 'task_completed' then v_points := 2;
    elsif p_event_type = 'received_thumbs_up' then v_points := 1;
    elsif p_event_type = 'first_login' then v_points := 5;
    else v_points := coalesce((p_metadata->>'points')::int, 0);
    end if;

    insert into api.points_events (user_id, event_type, metadata, points)
    values (p_user_id, p_event_type, coalesce(p_metadata, '{}'::jsonb), v_points)
    returning * into v_event;

    return v_event;
end $$;

comment on function api.award_points(uuid, text, jsonb) is 'Awards points to a user with server-side rule mapping.';

-- 3) Leaderboard/totals view per tenant
create or replace view api.user_points_totals as
select
    pe.user_id,
    sum(pe.points) as total_points,
    min(pe.occurred_at) as first_event_at,
    max(pe.occurred_at) as last_event_at
from api.points_events pe
group by pe.user_id;

-- 4) RLS: Allow inserts for authenticated users on themselves; allow global read for authenticated users
alter table api.points_events enable row level security;

do $$ begin
    if not exists (
        select 1 from pg_policies
        where schemaname = 'api' and tablename = 'points_events' and policyname = 'read_points_events_authenticated'
    ) then
        create policy read_points_events_authenticated on api.points_events
            for select using (auth.uid() is not null);
    end if;
end $$;

do $$ begin
    if not exists (
        select 1 from pg_policies
        where schemaname = 'api' and tablename = 'points_events' and policyname = 'self_insert_points_events'
    ) then
        create policy self_insert_points_events on api.points_events
            for insert with check (
                user_id = auth.uid()
            );
    end if;
end $$;

-- Optional: grant execute on RPC to authenticated users (Supabase role)
grant execute on function api.award_points(uuid, text, jsonb) to authenticated;


