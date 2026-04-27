-- Comment on a task → notify task assignee + creator + collaborators (exclude commenter).
-- Trigger fires on api.event INSERT where type = 'comment'.

CREATE OR REPLACE FUNCTION api.notify_task_comment()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = api, pg_temp
AS $$
DECLARE
  v_task       record;
  v_assignee   uuid;
  v_preview    text;
  v_title      text;
  v_recipients uuid[] := ARRAY[]::uuid[];
  v_uid        uuid;
BEGIN
  IF new.type IS DISTINCT FROM 'comment' THEN RETURN new; END IF;
  IF new.actor_id IS NULL THEN RETURN new; END IF;

  SELECT o.id, o.name, o.type AS obj_type, o.created_by, o.meta
  INTO v_task
  FROM api.object o
  WHERE o.id = new.object_id
  LIMIT 1;

  IF v_task IS NULL OR v_task.obj_type NOT IN ('task', 'checklist_item') THEN
    RETURN new;
  END IF;

  v_title := coalesce(nullif(trim(v_task.name), ''), 'Untitled');
  v_preview := left(coalesce(new.payload->>'content', ''), 180);
  v_assignee := nullif(trim(coalesce(v_task.meta->>'assigned_to', '')), '')::uuid;

  -- Collect: creator
  IF v_task.created_by IS DISTINCT FROM new.actor_id THEN
    v_recipients := array_append(v_recipients, v_task.created_by);
  END IF;

  -- Collect: assignee
  IF v_assignee IS NOT NULL
     AND v_assignee IS DISTINCT FROM new.actor_id
     AND v_assignee IS DISTINCT FROM v_task.created_by
  THEN
    v_recipients := array_append(v_recipients, v_assignee);
  END IF;

  -- Collect: collaborators
  FOR v_uid IN
    SELECT r.subject_id
    FROM api.relationship r
    WHERE r.target_id = v_task.id
      AND r.predicate = 'granted_access'
      AND r.valid_until IS NULL
      AND r.subject_id IS DISTINCT FROM new.actor_id
      AND NOT (r.subject_id = ANY(v_recipients))
  LOOP
    v_recipients := array_append(v_recipients, v_uid);
  END LOOP;

  IF array_length(v_recipients, 1) IS NULL THEN RETURN new; END IF;

  FOREACH v_uid IN ARRAY v_recipients LOOP
    INSERT INTO api.notifications (id, user_id, title, message, type, related_id, is_read, created_at, data)
    VALUES (
      gen_random_uuid(), v_uid,
      'Comment on "' || left(v_title, 60) || '"',
      v_preview,
      'task_comment', v_task.id::text, false, now(),
      jsonb_build_object('object_id', v_task.id::text, 'object_type', v_task.obj_type, 'event_id', new.id::text)
    );
  END LOOP;

  RETURN new;
END;
$$;

DROP TRIGGER IF EXISTS tr_notify_task_comment ON api.event;

CREATE TRIGGER tr_notify_task_comment
  AFTER INSERT ON api.event
  FOR EACH ROW
  WHEN (NEW.type = 'comment')
  EXECUTE FUNCTION api.notify_task_comment();
