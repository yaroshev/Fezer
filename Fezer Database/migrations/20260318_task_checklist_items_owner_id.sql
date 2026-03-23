-- Add owner_id (assignee) to task_checklist_items for per-item assignment.
-- Run this if your schema does not yet have owner_id.
-- Idempotent: safe to run even if column exists (will no-op).

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'api'
      AND table_name = 'task_checklist_items'
      AND column_name = 'owner_id'
  ) THEN
    ALTER TABLE public.task_checklist_items
    ADD COLUMN owner_id UUID REFERENCES public.users(id) ON DELETE SET NULL;

    COMMENT ON COLUMN public.task_checklist_items.owner_id IS 'User assigned to complete this checklist item';
  END IF;
END $$;
