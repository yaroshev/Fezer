# Production API Schema (PostgREST)

API surface of the **remote production** Supabase database — tables, views, RPCs, and enums exposed to the PostgREST API.

## Source

- **Project:** Supabase production (`project-id: bpnwodgubpmhhkpoygip`)
- **TypeScript types:** `supabase/production_api_schema.ts` (generated)

## Regenerate

From repo root:

```bash
cd "Fezer Database"
supabase gen types typescript --project-id bpnwodgubpmhhkpoygip \
  --schema public --schema api --schema user_management --schema team_management \
  > supabase/production_api_schema.ts
```

Requires Supabase CLI and either `supabase login` or `SUPABASE_ACCESS_TOKEN`.

---

## Schemas

### `api`

**Tables:**  
attendance, chat_messages, chat_participants, chats, companies, company_invitations, company_join_requests, company_members, drawing_annotations, notifications, pins, points_events, project_drawings, project_phases, project_task_photos, projects, supplies, supply_logs, swap_requests, task_attachments, task_categories, task_checklist_items, task_collaborators, task_drawings, task_share_invites, task_templates, task_updates, tasks, team_members, teams, tool_access_grants, tool_bundles, tool_categories, tool_inspection_templates, tool_inspections, tool_logs, tool_tag_assignments, tool_tags, tools, user_credentials, users

**Views:**  
chats_with_last_message, company_with_counts, shared_tasks_detailed, task_statistics, tasks_detailed, teams_with_counts, user_points_totals

**Functions (RPC):**  
accept_company_invitation, accept_task_invite, approve_join_request, award_points, can_view_user, deactivate_user, decline_task_invite, delete_user_cascade, deny_join_request, ensure_user_self, is_admin, is_chat_creator, is_chat_participant, is_developer, is_task_member, reactivate_user, resolve_scanned_tool, share_tool, user_has_bundle_access, user_has_tool_grant, user_has_tool_grant_write, user_in_company

**Enums:**  
squad_role (lead | member), team_role (leader | member)

---

### `public`

**Tables:**  
swap_requests

**Functions:**  
cleanup_old_notifications, get_avatar_url, get_credential_url, update_user_avatar

---

`user_management` and `team_management` are included in the type generation; if they expose no extra objects in production, they will not appear as separate keys in the generated `Database` type.
