-- Task priority, status, or due_date changed → notify assignee (exclude the person who made the change).
-- Does NOT fire for: completed (handled by notify_task_completed), assignment changes (handled by notify_assignment_from_object).

CREATE OR REPLACE FUNCTION api.notify_task_updated()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = api, pg_temp
AS $$
DECLARE
  v_assignee  uuid;
  v_title     text;
  v_changes   text[] := ARRAY[]::text[];
  v_message   text;
  v_uid       uuid;
  v_recipients uuid[] := ARRAY[]::uuid[];
BEGIN
  IF new.type IS DISTINCT FROM 'task' THEN RETURN new; END IF;

  -- Skip if this is a completion (handled by separate trigger)
  IF new.status = 'completed' AND old.status IS DISTINCT FROM 'completed' THEN RETURN new; END IF;

  -- Skip if only assignment changed (handled by assignment trigger)
  IF new.meta->>'assigned_to' IS DISTINCT FROM old.meta->>'assigned_to'
     AND new.status IS NOT DISTINCT FROM old.status
     AND new.meta->>'priority' IS NOT DISTINCT FROM old.meta->>'priority'
     AND new.meta->>'due_date' IS NOT DISTINCT FROM old.meta->>'due_date'
  THEN
    RETURN new;
  END IF;

  v_assignee := nullif(trim(coalesce(new.meta->>'assigned_to', '')), '')::uuid;
  v_title := coalesce(nullif(trim(new.name), ''), 'Untitled task');

  -- Detect what changed
  IF new.status IS DISTINCT FROM old.status THEN
    v_changes := array_append(v_changes, 'status → ' || new.status);
  END IF;
  IF new.meta->>'priority' IS DISTINCT FROM old.meta->>'priority' THEN
    v_changes := array_append(v_changes, 'priority → ' || coalesce(new.meta->>'priority', 'none'));
  END IF;
  IF new.meta->>'due_date' IS DISTINCT FROM old.meta->>'due_date' THEN
    v_changes := array_append(v_changes, 'due date updated');
  END IF;

  IF array_length(v_changes, 1) IS NULL THEN RETURN new; END IF;

  v_message := '"' || left(v_title, 100) || '" updated: ' || array_to_string(v_changes, ', ') || '.';

  -- Notify assignee if they didn't make the change
  IF v_assignee IS NOT NULL AND v_assignee IS DISTINCT FROM new.created_by THEN
    v_recipients := array_append(v_recipients, v_assignee);
  END IF;

  -- Notify creator if assignee made the change
  IF v_assignee IS NOT NULL AND v_assignee IS NOT DISTINCT FROM new.created_by THEN
    -- assignee IS the creator; no one extra to notify from these two
    NULL;
  ELSIF v_assignee IS NOT NULL AND new.created_by IS DISTINCT FROM v_assignee THEN
    -- also notify creator when a third party updates
    IF NOT (new.created_by = ANY(v_recipients)) THEN
      v_recipients := array_append(v_recipients, new.created_by);
    END IF;
  END IF;

  IF array_length(v_recipients, 1) IS NULL THEN RETURN new; END IF;

  FOREACH v_uid IN ARRAY v_recipients LOOP
    INSERT INTO api.notifications (id, user_id, title, message, type, related_id, is_read, created_at, data)
    VALUES (
      gen_random_uuid(), v_uid,
      'Task updated',
      v_message,
      'task_updated', new.id::text, false, now(),
      jsonb_build_object('object_id', new.id::text, 'object_type', 'task', 'changes', to_jsonb(v_changes))
    );
  END LOOP;

  RETURN new;
END;
$$;

DROP TRIGGER IF EXISTS tr_notify_task_updated ON api.object;

CREATE TRIGGER tr_notify_task_updated
  AFTER UPDATE ON api.object
  FOR EACH ROW
  WHEN (NEW.type = 'task')
  EXECUTE FUNCTION api.notify_task_updated();
