# Supabase Multi-Tenant Issue Tracker (Auth + RLS)

**What this shows**
- Email/password Auth (Supabase)
- Multi-tenant orgs with roles: **owner/admin/member**
- Strict **RLS** policies across orgs, projects, issues, comments
- Migrations, indexes, updated_at triggers

## Run locally

1) `supabase init`
2) In the Supabase dashboard → **SQL Editor** → run `supabase/migrations/000_init.sql`  
3) Enable **Email/Password** auth in Auth settings  
4) Create a user in **Auth → Users** (or sign up from your client)  
5) While logged in as that user, run `supabase/seed.sql` in the SQL editor to create a demo org/project/issue.

## Tables
- `orgs`, `org_members` (roles: owner/admin/member)
- `projects` (belongs to org)
- `issues` (belongs to org + project)
- `comments` (belongs to issue + org)

## Security
- All tables have **RLS enabled**  
- Policies ensure users can only access rows in orgs where they’re members  
- Updates limited to authors or org admins/owners