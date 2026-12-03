create unique index if not exists restaurants_id_org_unique
  on public.restaurants(id, organization_id);

create table if not exists public.restaurant_onboarding_tasks (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations(id) on delete cascade,
  restaurant_id uuid not null,
  title text not null check (length(trim(title)) between 1 and 500),
  is_complete boolean not null default false,
  sort_order integer not null default 0,
  created_by uuid not null references auth.users(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint restaurant_onboarding_tasks_restaurant_org_fk
    foreign key (restaurant_id, organization_id)
    references public.restaurants(id, organization_id) on delete cascade
);

create index if not exists restaurant_onboarding_tasks_order_idx
  on public.restaurant_onboarding_tasks(organization_id, restaurant_id, sort_order, created_at);

alter table public.restaurant_onboarding_tasks enable row level security;

create policy "workspace members read restaurant onboarding tasks"
  on public.restaurant_onboarding_tasks for select to authenticated
  using (public.is_org_member(organization_id));
create policy "workspace members insert restaurant onboarding tasks"
  on public.restaurant_onboarding_tasks for insert to authenticated
  with check (public.is_org_member(organization_id) and created_by = auth.uid());
create policy "workspace members update restaurant onboarding tasks"
  on public.restaurant_onboarding_tasks for update to authenticated
  using (public.is_org_member(organization_id)) with check (public.is_org_member(organization_id));
create policy "workspace members delete restaurant onboarding tasks"
  on public.restaurant_onboarding_tasks for delete to authenticated
  using (public.is_org_member(organization_id));

grant select, insert, update, delete on public.restaurant_onboarding_tasks to authenticated;

do $$ begin
  if exists(select 1 from pg_publication where pubname='supabase_realtime')
     and not exists(select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='restaurant_onboarding_tasks') then
    alter publication supabase_realtime add table public.restaurant_onboarding_tasks;
  end if;
end $$;
