create extension if not exists pgcrypto;

create table public.organizations (
  id uuid primary key default gen_random_uuid(), name text not null,
  created_by uuid not null references auth.users(id), created_at timestamptz not null default now()
);
create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  full_name text not null default '', avatar_url text, created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create table public.organization_members (
  organization_id uuid not null references public.organizations(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  role text not null default 'member' check (role in ('admin','member')),
  created_at timestamptz not null default now(), primary key (organization_id,user_id)
);
create table public.projects (
  id uuid primary key default gen_random_uuid(), organization_id uuid not null references public.organizations(id) on delete cascade,
  name text not null, description text not null default '', status text not null default 'planning' check(status in ('planning','active','paused','completed','cancelled')),
  priority text not null default 'medium' check(priority in ('low','medium','high','critical')),
  owner_id uuid references auth.users(id) on delete set null, start_date date, end_date date,
  created_by uuid not null references auth.users(id), created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create table public.sprints (
  id uuid primary key default gen_random_uuid(), organization_id uuid not null references public.organizations(id) on delete cascade,
  number integer not null, title text not null, goal text not null default '', status text not null default 'planning',
  starts_on date, ends_on date, report text not null default '', created_at timestamptz not null default now(), unique(organization_id,number)
);
create table public.tasks (
  id uuid primary key default gen_random_uuid(), organization_id uuid not null references public.organizations(id) on delete cascade,
  project_id uuid references public.projects(id) on delete set null, sprint_id uuid references public.sprints(id) on delete set null,
  title text not null, description text not null default '', status text not null default 'open' check(status in ('open','planned','in_progress','in_review','blocked','done')),
  priority text not null default 'medium' check(priority in ('low','medium','high','critical')),
  assignee_id uuid references auth.users(id) on delete set null, created_by uuid not null references auth.users(id),
  starts_on date, due_at date, completed_at timestamptz, created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create table public.task_comments (
  id uuid primary key default gen_random_uuid(), organization_id uuid not null references public.organizations(id) on delete cascade,
  task_id uuid not null references public.tasks(id) on delete cascade, author_id uuid not null references auth.users(id),
  body text not null check(length(body) between 1 and 10000), created_at timestamptz not null default now()
);
create table public.restaurants (
  id uuid primary key default gen_random_uuid(), organization_id uuid not null references public.organizations(id) on delete cascade,
  name text not null, restaurant_type text, street text, postal_code text, city text, website text, phone text, email text,
  contact_name text, contact_email text, contact_phone text, acquisition_source text,
  owner_id uuid references auth.users(id) on delete set null,
  stage text not null default 'new_lead' check(stage in ('research','new_lead','outreach_planned','contacted','awaiting_reply','meeting','demo','offer','negotiation','onboarding','active','lost')),
  first_contact_at timestamptz, last_contact_at timestamptz, next_contact_at timestamptz, notes text not null default '',
  archived_at timestamptz, created_by uuid not null references auth.users(id), created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create table public.restaurant_activities (
  id uuid primary key default gen_random_uuid(), organization_id uuid not null references public.organizations(id) on delete cascade,
  restaurant_id uuid not null references public.restaurants(id) on delete cascade, activity_type text not null,
  body text not null default '', occurred_at timestamptz not null default now(), created_by uuid not null references auth.users(id), created_at timestamptz not null default now()
);
create table public.calendar_events (
  id uuid primary key default gen_random_uuid(), organization_id uuid not null references public.organizations(id) on delete cascade,
  title text not null, description text not null default '', event_type text not null default 'other',
  starts_at timestamptz not null, ends_at timestamptz, owner_id uuid references auth.users(id) on delete set null,
  project_id uuid references public.projects(id) on delete set null, restaurant_id uuid references public.restaurants(id) on delete set null,
  created_by uuid not null references auth.users(id), created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create table public.expenses (
  id uuid primary key default gen_random_uuid(), organization_id uuid not null references public.organizations(id) on delete cascade,
  amount numeric(12,2) not null check(amount>=0), currency text not null default 'EUR' check(currency='EUR'), category text not null,
  vendor text, description text not null default '', occurred_on date not null, recurring boolean not null default false,
  created_by uuid not null references auth.users(id), created_at timestamptz not null default now()
);
create table public.revenue_entries (
  id uuid primary key default gen_random_uuid(), organization_id uuid not null references public.organizations(id) on delete cascade,
  amount numeric(12,2) not null check(amount>=0), currency text not null default 'EUR' check(currency='EUR'), category text not null,
  description text not null default '', restaurant_id uuid references public.restaurants(id) on delete set null, occurred_on date not null,
  created_by uuid not null references auth.users(id), created_at timestamptz not null default now()
);
create table public.documents (
  id uuid primary key default gen_random_uuid(), organization_id uuid not null references public.organizations(id) on delete cascade,
  title text not null, body text not null default '', category text not null default 'general', tags text[] not null default '{}',
  project_id uuid references public.projects(id) on delete set null, restaurant_id uuid references public.restaurants(id) on delete set null,
  created_by uuid not null references auth.users(id), created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);

create index tasks_org_status_due_idx on public.tasks(organization_id,status,due_at);
create index tasks_assignee_idx on public.tasks(assignee_id,status,due_at);
create index projects_org_status_idx on public.projects(organization_id,status);
create index restaurants_org_stage_idx on public.restaurants(organization_id,stage) where archived_at is null;
create index restaurants_followup_idx on public.restaurants(organization_id,next_contact_at) where archived_at is null;
create index events_org_start_idx on public.calendar_events(organization_id,starts_at);
create index comments_task_created_idx on public.task_comments(task_id,created_at);

create or replace function public.is_org_member(org_id uuid)
returns boolean language sql stable security definer set search_path=public
as $$ select exists(select 1 from public.organization_members m where m.organization_id=org_id and m.user_id=auth.uid()) $$;
create or replace function public.is_org_admin(org_id uuid)
returns boolean language sql stable security definer set search_path=public
as $$ select exists(select 1 from public.organization_members m where m.organization_id=org_id and m.user_id=auth.uid() and m.role='admin') $$;
revoke all on function public.is_org_member(uuid) from public;
revoke all on function public.is_org_admin(uuid) from public;
grant execute on function public.is_org_member(uuid) to authenticated;
grant execute on function public.is_org_admin(uuid) to authenticated;

alter table public.organizations enable row level security;
alter table public.profiles enable row level security;
alter table public.organization_members enable row level security;
alter table public.projects enable row level security;
alter table public.sprints enable row level security;
alter table public.tasks enable row level security;
alter table public.task_comments enable row level security;
alter table public.restaurants enable row level security;
alter table public.restaurant_activities enable row level security;
alter table public.calendar_events enable row level security;
alter table public.expenses enable row level security;
alter table public.revenue_entries enable row level security;
alter table public.documents enable row level security;

create policy "members read organizations" on public.organizations for select to authenticated using(public.is_org_member(id));
create policy "admins update organizations" on public.organizations for update to authenticated using(public.is_org_admin(id)) with check(public.is_org_admin(id));
create policy "creator creates organization" on public.organizations for insert to authenticated with check(created_by=auth.uid());
create policy "profile visible to workspace members" on public.profiles for select to authenticated using(id=auth.uid() or exists(select 1 from public.organization_members a join public.organization_members b using(organization_id) where a.user_id=auth.uid() and b.user_id=id));
create policy "user updates own profile" on public.profiles for update to authenticated using(id=auth.uid()) with check(id=auth.uid());
create policy "user creates own profile" on public.profiles for insert to authenticated with check(id=auth.uid());
create policy "members read membership" on public.organization_members for select to authenticated using(public.is_org_member(organization_id));
create policy "admins manage membership" on public.organization_members for all to authenticated using(public.is_org_admin(organization_id)) with check(public.is_org_admin(organization_id));
create policy "creator joins organization as admin" on public.organization_members for insert to authenticated with check(user_id=auth.uid() and role='admin' and exists(select 1 from public.organizations o where o.id=organization_id and o.created_by=auth.uid()));

do $$ declare t text; begin foreach t in array array['projects','sprints','tasks','task_comments','restaurants','restaurant_activities','calendar_events','documents'] loop
 execute format('create policy "workspace members read %1$s" on public.%1$I for select to authenticated using(public.is_org_member(organization_id))',t);
 execute format('create policy "workspace members insert %1$s" on public.%1$I for insert to authenticated with check(public.is_org_member(organization_id))',t);
 execute format('create policy "workspace members update %1$s" on public.%1$I for update to authenticated using(public.is_org_member(organization_id)) with check(public.is_org_member(organization_id))',t);
 execute format('create policy "workspace members delete %1$s" on public.%1$I for delete to authenticated using(public.is_org_member(organization_id))',t);
 end loop; end $$;
create policy "admins read expenses" on public.expenses for select to authenticated using(public.is_org_admin(organization_id));
create policy "admins add expenses" on public.expenses for insert to authenticated with check(public.is_org_admin(organization_id) and created_by=auth.uid());
create policy "admins update expenses" on public.expenses for update to authenticated using(public.is_org_admin(organization_id)) with check(public.is_org_admin(organization_id));
create policy "admins delete expenses" on public.expenses for delete to authenticated using(public.is_org_admin(organization_id));
create policy "admins read revenues" on public.revenue_entries for select to authenticated using(public.is_org_admin(organization_id));
create policy "admins add revenues" on public.revenue_entries for insert to authenticated with check(public.is_org_admin(organization_id) and created_by=auth.uid());
create policy "admins update revenues" on public.revenue_entries for update to authenticated using(public.is_org_admin(organization_id)) with check(public.is_org_admin(organization_id));
create policy "admins delete revenues" on public.revenue_entries for delete to authenticated using(public.is_org_admin(organization_id));

grant usage on schema public to authenticated;
grant select,insert,update,delete on public.organizations,public.profiles,public.organization_members,public.projects,public.sprints,public.tasks,public.task_comments,public.restaurants,public.restaurant_activities,public.calendar_events,public.expenses,public.revenue_entries,public.documents to authenticated;

do $$ declare t text; begin
  foreach t in array array['projects','tasks','restaurants'] loop
    if not exists(select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename=t) then
      execute format('alter publication supabase_realtime add table public.%I',t);
    end if;
  end loop;
end $$;
