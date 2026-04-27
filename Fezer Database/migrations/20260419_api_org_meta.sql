-- Company profile & flexible org fields (v2 JSONB), consumed by iOS Store / api.org select.
-- Fixes: PostgREST 42703 "column org.meta does not exist"

alter table api.org
    add column if not exists meta jsonb not null default '{}'::jsonb;

comment on column api.org.meta is 'Org-scoped JSONB: statement, address, phone, join anchors, etc.';
