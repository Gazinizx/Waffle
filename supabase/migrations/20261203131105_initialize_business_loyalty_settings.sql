create or replace function private.initialize_business_loyalty_settings()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
begin
  insert into public.business_loyalty_settings (business_id)
  values (new.id)
  on conflict (business_id) do nothing;
  return new;
end;
$function$;

revoke all on function private.initialize_business_loyalty_settings() from public, anon, authenticated;

drop trigger if exists businesses_initialize_loyalty_settings on public.businesses;
create trigger businesses_initialize_loyalty_settings
after insert on public.businesses
for each row
execute function private.initialize_business_loyalty_settings();

insert into public.business_loyalty_settings (business_id)
select b.id
from public.businesses b
on conflict (business_id) do nothing;
