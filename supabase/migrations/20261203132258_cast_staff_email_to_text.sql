create or replace function private.get_business_staff_internal(p_business_id uuid)
returns table(member_id uuid, user_id uuid, full_name text, email text, phone text)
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
    users.email::text,
    profile.phone
  from public.business_members member
  join auth.users users on users.id = member.user_id
  left join public.profiles profile on profile.id = member.user_id
  where member.business_id = p_business_id
    and member.role = 'staff'
  order by member.created_at desc;
end;
$function$;
