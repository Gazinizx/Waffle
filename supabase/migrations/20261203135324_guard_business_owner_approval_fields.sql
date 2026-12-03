create or replace function private.guard_business_owner_approval_fields()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
begin
  if auth.uid() is not null
     and old.owner_id = auth.uid()
     and not private.is_platform_admin() then
    if new.status is distinct from old.status then
      raise exception 'İşletme onay durumu yalnızca platform yöneticisi tarafından değiştirilebilir.'
        using errcode = '42501';
    end if;

    if new.id is distinct from old.id then
      raise exception 'İşletme kimliği değiştirilemez.'
        using errcode = '42501';
    end if;
  end if;

  return new;
end;
$function$;

revoke all on function private.guard_business_owner_approval_fields()
  from public, anon, authenticated;

drop trigger if exists businesses_guard_owner_approval_fields on public.businesses;

create trigger businesses_guard_owner_approval_fields
before update of id, status on public.businesses
for each row
execute function private.guard_business_owner_approval_fields();
