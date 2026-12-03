create or replace function private.add_business_staff_by_email_internal(
  p_business_id uuid,
  p_email text
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_owner_id uuid;
  v_user_id uuid;
begin
  if auth.uid() is null then
    raise exception 'Giriş yapmalısın.' using errcode = '28000';
  end if;

  if btrim(coalesce(p_email, '')) = '' or position('@' in p_email) < 2 then
    raise exception 'Geçerli bir e-posta gir.' using errcode = '22023';
  end if;

  select business.owner_id into v_owner_id
  from public.businesses business
  where business.id = p_business_id
  for update;

  if v_owner_id is null or v_owner_id <> auth.uid() then
    raise exception 'Bu işletmede çalışan yönetme yetkin yok.' using errcode = '42501';
  end if;

  select users.id into v_user_id
  from auth.users users
  where lower(users.email) = lower(btrim(p_email))
    and users.email_confirmed_at is not null
  limit 1;

  if v_user_id is null then
    raise exception 'Bu e-posta ile doğrulanmış bir Wafflecım hesabı bulunamadı.' using errcode = 'P0002';
  end if;

  if v_user_id = v_owner_id then
    raise exception 'İşletme sahibi çalışan olarak eklenemez.' using errcode = '22023';
  end if;

  insert into public.business_members (business_id, user_id, role)
  values (p_business_id, v_user_id, 'staff')
  on conflict (business_id, user_id) do nothing;

  return v_user_id;
end;
$function$;

create or replace function private.remove_business_staff_internal(
  p_business_id uuid,
  p_member_id uuid
)
returns void
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_owner_id uuid;
begin
  if auth.uid() is null then
    raise exception 'Giriş yapmalısın.' using errcode = '28000';
  end if;

  select business.owner_id into v_owner_id
  from public.businesses business
  where business.id = p_business_id;

  if v_owner_id is null or v_owner_id <> auth.uid() then
    raise exception 'Bu işletmede çalışan yönetme yetkin yok.' using errcode = '42501';
  end if;

  delete from public.business_members
  where id = p_member_id
    and business_id = p_business_id
    and role = 'staff';
end;
$function$;

create or replace function private.get_business_staff_internal(p_business_id uuid)
returns table(
  member_id uuid,
  user_id uuid,
  full_name text,
  email text,
  phone text
)
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_owner_id uuid;
begin
  if auth.uid() is null then
    raise exception 'Giriş yapmalısın.' using errcode = '28000';
  end if;

  select business.owner_id into v_owner_id
  from public.businesses business
  where business.id = p_business_id;

  if v_owner_id is null or v_owner_id <> auth.uid() then
    raise exception 'Bu işletmede çalışanları görüntüleme yetkin yok.' using errcode = '42501';
  end if;

  return query
  select
    member.id,
    member.user_id,
    coalesce(profile.full_name, users.raw_user_meta_data ->> 'full_name', 'Çalışan'),
    users.email,
    profile.phone
  from public.business_members member
  join auth.users users on users.id = member.user_id
  left join public.profiles profile on profile.id = member.user_id
  where member.business_id = p_business_id
    and member.role = 'staff'
  order by member.created_at desc;
end;
$function$;

revoke all on function private.add_business_staff_by_email_internal(uuid, text)
  from public, anon;
revoke all on function private.remove_business_staff_internal(uuid, uuid)
  from public, anon;
revoke all on function private.get_business_staff_internal(uuid)
  from public, anon;

grant execute on function private.add_business_staff_by_email_internal(uuid, text) to authenticated;
grant execute on function private.remove_business_staff_internal(uuid, uuid) to authenticated;
grant execute on function private.get_business_staff_internal(uuid) to authenticated;

create or replace function public.add_business_staff_by_email(p_business_id uuid, p_email text)
returns uuid
language sql
security invoker
set search_path = ''
as $function$
  select private.add_business_staff_by_email_internal(p_business_id, p_email);
$function$;

create or replace function public.remove_business_staff(p_business_id uuid, p_member_id uuid)
returns void
language sql
security invoker
set search_path = ''
as $function$
  select private.remove_business_staff_internal(p_business_id, p_member_id);
$function$;

create or replace function public.get_business_staff(p_business_id uuid)
returns table(member_id uuid, user_id uuid, full_name text, email text, phone text)
language sql
security invoker
set search_path = ''
as $function$
  select * from private.get_business_staff_internal(p_business_id);
$function$;

revoke all on function public.add_business_staff_by_email(uuid, text) from public, anon;
revoke all on function public.remove_business_staff(uuid, uuid) from public, anon;
revoke all on function public.get_business_staff(uuid) from public, anon;

grant execute on function public.add_business_staff_by_email(uuid, text) to authenticated;
grant execute on function public.remove_business_staff(uuid, uuid) to authenticated;
grant execute on function public.get_business_staff(uuid) to authenticated;
