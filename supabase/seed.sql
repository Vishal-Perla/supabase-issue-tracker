-- create a test org owned by the current user
insert into public.orgs (name, created_by)
values ('Demo Org', auth.uid())
returning id \gset

-- add me as owner
insert into public.org_members (org_id, user_id, role)
values (' :id'::uuid, auth.uid(), 'owner');

-- project
insert into public.projects (org_id, name, created_by)
values (' :id'::uuid, 'Demo Project', auth.uid())
returning id \gset

-- issue
insert into public.issues (org_id, project_id, title, body, created_by)
values (' :id'::uuid, :'id', 'First Issue', 'Hello world', auth.uid());
