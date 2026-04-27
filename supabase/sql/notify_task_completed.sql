-- Task completed → notify task creator (unless they completed it themselves).
-- Also notifies collaborators via granted_access edges.

CREATE OR REPLACE FUNCTION api.notify_task_completed()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = api, pg_temp
AS $$
DECLARE
  v_title     text;
  v_completer uuid;
  v_uid       uuid;
BEGIN
  IF new.type IS DISTINCT FROM 'task' THEN RETURN new; END IF;
  IF new.status IS NOT DISTINCT FROM old.status THEN RETURN new; END IF;
  IF new.status != 'completed' THEN RETURN new; END IF;

  v_title := coalesce(nullif(trim(new.name), ''), 'Untitled task');

  -- The completer is whoever last updated the row (best proxy; actor_id is on the event, not the object).
  -- In practice the assignee or creator is completing. We notify the *other* party.
  v_completer := coalesce(
    nullif(trim(coalesce(new.meta->>'assigned_to', '')), '')::uuid,
    new.created_by
  );

  -- Notify creator if they didn't complete it
  IF new.created_by IS DISTINCT FROM v_completer THEN
    INSERT INTO api.notifications (id, user_id, title, message, type, related_id, is_read, created_at, data)
    VALUES (
      gen_random_uuid(), new.created_by,
      'Task completed',
      '"' || left(v_title, 120) || '" has been completed.',
      'task_completed', new.id::text, false, now(),
      jsonb_build_object('object_id', new.id::text, 'object_type', 'task')
    );
  END IF;

  -- Notify collaborators (granted_access edges where subject = user, target = task)
  FOR v_uid IN
    SELECT r.subject_id
    FROM api.relationship r
    WHERE r.target_id = new.id
      AND r.predicate = 'granted_access'
      AND r.valid_until IS NULL
      AND r.subject_id IS DISTINCT FROM v_completer
      AND r.subject_id IS DISTINCT FROM new.created_by
  LOOP
    INSERT INTO api.notifications (id, user_id, title, message, type, related_id, is_read, created_at, data)
    VALUES (
      gen_random_uuid(), v_uid,
      'Task completed',
      '"' || left(v_title, 120) || '" has been completed.',
      'task_completed', new.id::text, false, now(),
      jsonb_build_object('object_id', new.id::text, 'object_type', 'task')
    );
  END LOOP;

  RETURN new;
END;
$$;

DROP TRIGGER IF EXISTS tr_notify_task_completed ON api.object;

CREATE TRIGGER tr_notify_task_completed
  AFTER UPDATE ON api.object
  FOR EACH ROW
  WHEN (NEW.type = 'task' AND NEW.status = 'completed' AND OLD.status IS DISTINCT FROM 'completed')
  EXECUTE FUNCTION api.notify_task_completed();
