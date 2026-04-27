-- Bypasses RLS for the read path: collaborators often could not SELECT api.relationship / api.object
-- even with policy fixes (policy drift, PostgREST quirks, or FK/ID mismatches).
-- This function runs as owner (security definer), filters strictly by auth.uid(), and returns rows
-- the client could not reliably assemble with nested RLS-bound queries.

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

notify pgrst, 'reload schema';
