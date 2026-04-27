-- Assignment / manager notifications → api.notifications → webhook → push-on-notification → APNs
--
-- Covers `api.object` INSERT/UPDATE when:
--   • type = task | checklist_item | tool  → meta.assigned_to
--   • type = project                       → meta.manager_id
--
-- Skips: no assignee, unchanged assignee on UPDATE, or assignee = created_by (self-assign / self-manager).
--
-- If INSERT fails ("column data does not exist"), run:
--   alter table api.notifications add column if not exists data jsonb default '{}'::jsonb;

drop trigger if exists tr_notify_task_assignee_from_object on api.object;
drop function if exists api.notify_task_assignee_from_object();

create or replace function api.notify_assignment_from_object()
returns trigger
language plpgsql
security definer
set search_path = api, pg_temp
as $$
declare
  v_assignee uuid;
  v_title text;
  v_notif_type text;
  v_push_title text;
  v_message text;
  v_data jsonb;
begin
  if new.type = 'project' then
    v_assignee := nullif(trim(coalesce(new.meta->>'manager_id', '')), '')::uuid;
  elsif new.type in ('task', 'checklist_item', 'tool') then
    v_assignee := nullif(trim(coalesce(new.meta->>'assigned_to', '')), '')::uuid;
  else
    return new;
  end if;

  if v_assignee is null then
    return new;
  end if;

  if TG_OP = 'UPDATE' then
    if new.type = 'project' then
      if old.meta->>'manager_id' is not distinct from new.meta->>'manager_id' then
        return new;
      end if;
    else
      if old.meta->>'assigned_to' is not distinct from new.meta->>'assigned_to' then
        return new;
      end if;
    end if;
  end if;

  if v_assignee = new.created_by then
    return new;
  end if;

  v_title := coalesce(nullif(trim(new.name), ''), '');

  if new.type = 'task' then
    v_notif_type := 'task_assigned';
    v_push_title := 'Task assigned';
    v_message := 'You were assigned to “' || left(v_title, 120) || '”.';
    v_data := jsonb_build_object(
      'object_id', new.id::text,
      'object_type', new.type,
      'task_id', new.id::text
    );
  elsif new.type = 'checklist_item' then
    v_notif_type := 'checklist_item_assigned';
    v_push_title := 'Checklist item assigned';
    v_message := 'You were assigned to “' || left(v_title, 120) || '”.';
    v_data := jsonb_build_object(
      'object_id', new.id::text,
      'object_type', new.type
    );
  elsif new.type = 'tool' then
    v_notif_type := 'tool_assigned';
    v_push_title := 'Tool assigned';
    v_message := 'You were assigned to tool “' || left(v_title, 120) || '”.';
    v_data := jsonb_build_object(
      'object_id', new.id::text,
      'object_type', new.type
    );
  elsif new.type = 'project' then
    v_notif_type := 'project_assigned';
    v_push_title := 'Project assigned';
    v_message := 'You were assigned as project manager for “' || left(v_title, 120) || '”.';
    v_data := jsonb_build_object(
      'object_id', new.id::text,
      'object_type', new.type
    );
  else
    return new;
  end if;

  insert into api.notifications (
    id,
    user_id,
    title,
    message,
    type,
    related_id,
    is_read,
    created_at,
    data
  )
  values (
    gen_random_uuid(),
    v_assignee,
    v_push_title,
    v_message,
    v_notif_type,
    new.id::text,
    false,
    now(),
    v_data
  );

  return new;
end;
$$;

drop trigger if exists tr_notify_assignment_from_object on api.object;

create trigger tr_notify_assignment_from_object
  after insert or update on api.object
  for each row
  execute function api.notify_assignment_from_object();
