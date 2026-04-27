-- Note share grants -> api.notifications -> push-on-notification -> APNs.
--
-- Client-side notification inserts are blocked by notifications RLS. Keep the
-- authority on the relationship insert itself: if a user receives an active
-- granted_access edge to an api.object(type = 'note'), create one inbox row.

alter table api.notifications
    add column if not exists data jsonb not null default '{}'::jsonb;

create or replace function api.notify_note_shared_from_relationship()
returns trigger
language plpgsql
security definer
set search_path = api, pg_temp
as $$
declare
    v_note record;
    v_actor_name text;
    v_note_name text;
begin
    if new.predicate <> 'granted_access' or new.valid_until is not null then
        return new;
    end if;

    select id, name, type, created_by
      into v_note
      from api.object
     where id = new.target_id
       and type = 'note'
     limit 1;

    if not found then
        return new;
    end if;

    if new.subject_id is null
       or new.subject_id = new.created_by
       or new.subject_id = v_note.created_by then
        return new;
    end if;

    select nullif(trim(concat_ws(' ', first_name, last_name)), '')
      into v_actor_name
      from api.users
     where id = new.created_by
     limit 1;

    v_actor_name := coalesce(v_actor_name, 'Someone');
    v_note_name := coalesce(nullif(trim(v_note.name), ''), 'Note');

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
        new.subject_id,
        'Note shared with you',
        v_actor_name || ' shared "' || left(v_note_name, 80) || '" with you',
        'note_shared',
        new.target_id::text,
        false,
        now(),
        jsonb_build_object(
            'note_id', new.target_id::text,
            'note_name', v_note_name,
            'actor_id', coalesce(new.created_by::text, '')
        )
    );

    return new;
end;
$$;

drop trigger if exists tr_notify_note_shared_from_relationship on api.relationship;

create trigger tr_notify_note_shared_from_relationship
after insert on api.relationship
for each row
execute function api.notify_note_shared_from_relationship();
