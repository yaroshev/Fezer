# Fezer Database

Production PostgREST API schema and docs only. Source of truth is the remote Supabase project.

- **API schema (types):** [supabase/production_api_schema.ts](./supabase/production_api_schema.ts)
- **API schema (doc):** [docs/API_SCHEMA.md](./docs/API_SCHEMA.md)

Regenerate types from production:

```bash
cd "Fezer Database"
supabase gen types typescript --project-id bpnwodgubpmhhkpoygip --schema public --schema api --schema user_management --schema team_management > supabase/production_api_schema.ts
```

Requires Supabase CLI (`supabase login` or `SUPABASE_ACCESS_TOKEN`).
