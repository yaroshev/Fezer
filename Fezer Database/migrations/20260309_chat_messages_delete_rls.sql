-- Add RLS policy for chat_messages DELETE.
-- Participants in a chat may delete messages in that chat (for CRUD completeness).

DROP POLICY IF EXISTS chat_messages_delete ON api.chat_messages;

CREATE POLICY chat_messages_delete ON api.chat_messages
  FOR DELETE TO authenticated
  USING (
    api.is_chat_participant(chat_id)
  );
