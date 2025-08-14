-- Enable UUIDs & timestamps
create extension if not exists "uuid-ossp";

-- Roles enum
do $$ begin
  create type public.role_type as enum ('owner','admin','member');
exception when duplicate_object then null; end $$;

-- Orgs
create table if not exists public.orgs (
  id uuid primary key default uuid_generate_v4(),
  name text not null,
  created_by uuid not null references auth.users(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- Org members
create table if not exists public.org_members (
  org_id uuid not null references public.orgs(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  role public.role_type not null default 'member',
  created_at timestamptz not null default now(),
  primary key (org_id, user_id)
);

-- Projects
create table if not exists public.projects (
  id uuid primary key default uuid_generate_v4(),
  org_id uuid not null references public.orgs(id) on delete cascade,
  name text not null,
  created_by uuid not null references auth.users(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- Issues
create table if not exists public.issues (
  id uuid primary key default uuid_generate_v4(),
  org_id uuid not null references public.orgs(id) on delete cascade,
  project_id uuid not null references public.projects(id) on delete cascade,
  title text not null,
  body text,
  status text not null default 'open',
  created_by uuid not null references auth.users(id),
  assigned_to uuid references auth.users(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- Comments
create table if not exists public.comments (
  id uuid primary key default uuid_generate_v4(),
  issue_id uuid not null references public.issues(id) on delete cascade,
  org_id uuid not null references public.orgs(id) on delete cascade,
  body text not null,
  created_by uuid not null references auth.users(id),
  created_at timestamptz not null default now()
);

-- updated_at triggers
create or replace function public.touch_updated_at()
returns trigger language plpgsql as $$
begin
  new.updated_at = now(); 
  return new;
end $$;

drop trigger if exists trg_orgs_updated on public.orgs;
create trigger trg_orgs_updated before update on public.orgs
for each row execute function public.touch_updated_at();

drop trigger if exists trg_projects_updated on public.projects;
create trigger trg_projects_updated before update on public.projects
for each row execute function public.touch_updated_at();

drop trigger if exists trg_issues_updated on public.issues;
create trigger trg_issues_updated before update on public.issues
for each row execute function public.touch_updated_at();

-- Helpful indexes
create index if not exists idx_org_members_user on public.org_members(user_id);
create index if not exists idx_projects_org on public.projects(org_id);
create index if not exists idx_issues_org on public.issues(org_id);
create index if not exists idx_issues_project on public.issues(project_id);
create index if not exists idx_comments_issue on public.comments(issue_id);

-- RLS ON
alter table public.orgs        enable row level security;
alter table public.org_members enable row level security;
alter table public.projects    enable row level security;
alter table public.issues      enable row level security;
alter table public.comments    enable row level security;

-- Membership predicate shortcut
create or replace function public.is_member(p_org uuid)
returns boolean language sql stable as $$
  select exists (
    select 1
    from public.org_members m
    where m.org_id = p_org and m.user_id = auth.uid()
  )
$$;

create or replace function public.is_admin(p_org uuid)
returns boolean language sql stable as $$
  select exists (
    select 1
    from public.org_members m
    where m.org_id = p_org 
      and m.user_id = auth.uid()
      and m.role in ('owner','admin')
  )
$$;

-- ORGS policies
create policy "orgs_select_members"
  on public.orgs for select
  using ( public.is_member(id) or created_by = auth.uid() );

create policy "orgs_insert_creator"
  on public.orgs for insert
  with check ( created_by = auth.uid() );

create policy "orgs_update_owner"
  on public.orgs for update
  using ( exists (select 1 from public.org_members m 
                  where m.org_id = id and m.user_id = auth.uid() and m.role='owner') );

-- ORG_MEMBERS policies
create policy "members_select_self_orgs"
  on public.org_members for select
  using ( user_id = auth.uid() or public.is_admin(org_id) );

create policy "members_insert_owner_only"
  on public.org_members for insert
  with check ( public.is_admin(org_id) );

create policy "members_update_owner_admin"
  on public.org_members for update
  using ( public.is_admin(org_id) );

create policy "members_delete_owner"
  on public.org_members for delete
  using ( exists (select 1 from public.org_members m 
                  where m.org_id = org_id and m.user_id = auth.uid() and m.role='owner') );

-- PROJECTS policies
create policy "projects_select_members"
  on public.projects for select
  using ( public.is_member(org_id) );

create policy "projects_insert_members"
  on public.projects for insert
  with check ( public.is_member(org_id) and created_by = auth.uid() );

create policy "projects_update_admins"
  on public.projects for update
  using ( public.is_admin(org_id) );

-- ISSUES policies
create policy "issues_select_members"
  on public.issues for select
  using ( public.is_member(org_id) );

create policy "issues_insert_members"
  on public.issues for insert
  with check ( public.is_member(org_id) and created_by = auth.uid() );

create policy "issues_update_author_or_admin"
  on public.issues for update
  using ( created_by = auth.uid() or public.is_admin(org_id) );

-- COMMENTS policies
create policy "comments_select_members"
  on public.comments for select
  using ( public.is_member(org_id) );

create policy "comments_insert_members"
  on public.comments for insert
  with check ( public.is_member(org_id) and created_by = auth.uid() );

create policy "comments_update_author_or_admin"
  on public.comments for update
  using ( created_by = auth.uid() or public.is_admin(org_id) );
