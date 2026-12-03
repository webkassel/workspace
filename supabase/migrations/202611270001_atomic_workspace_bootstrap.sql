-- Correct the first-admin bootstrap. The previous policy queried organizations
-- through RLS before the user had a membership, so the creator check always failed.
create or replace function public.is_org_creator(target_org_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.organizations o
    where o.id = target_org_id and o.created_by = (select auth.uid())
  );
$$;
revoke all on function public.is_org_creator(uuid) from public;
grant execute on function public.is_org_creator(uuid) to authenticated;

drop policy if exists "creator joins organization as admin" on public.organization_members;
create policy "creator joins organization as admin"
  on public.organization_members
  for insert to authenticated
  with check (
    user_id = (select auth.uid())
    and role = 'admin'
    and public.is_org_creator(organization_id)
  );

-- Atomic and retry-safe: also adopts an orphan organization if an earlier
-- client-side bootstrap inserted the organization before its RLS check failed.
create or replace function public.create_workspace_for_current_user(workspace_name text default 'AllICanEat')
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  current_user_id uuid := (select auth.uid());
  target_org_id uuid;
  user_email text;
begin
  if current_user_id is null then
    raise exception 'Authentication required' using errcode = '28000';
  end if;

  select m.organization_id into target_org_id
  from public.organization_members m
  where m.user_id = current_user_id
  order by m.created_at asc
  limit 1;
  if target_org_id is not null then
    return target_org_id;
  end if;

  select o.id into target_org_id
  from public.organizations o
  where o.created_by = current_user_id
    and not exists (
      select 1 from public.organization_members m where m.organization_id = o.id
    )
  order by o.created_at desc
  limit 1;

  if target_org_id is null then
    insert into public.organizations (name, created_by)
    values (coalesce(nullif(btrim(workspace_name), ''), 'AllICanEat'), current_user_id)
    returning id into target_org_id;
  end if;

  insert into public.organization_members (organization_id, user_id, role)
  values (target_org_id, current_user_id, 'admin')
  on conflict (organization_id, user_id) do nothing;

  select u.email into user_email from auth.users u where u.id = current_user_id;
  insert into public.profiles (id, full_name)
  values (current_user_id, coalesce(nullif(split_part(user_email, '@', 1), ''), 'Admin'))
  on conflict (id) do nothing;

  return target_org_id;
end;
$$;
revoke all on function public.create_workspace_for_current_user(text) from public;
grant execute on function public.create_workspace_for_current_user(text) to authenticated;
