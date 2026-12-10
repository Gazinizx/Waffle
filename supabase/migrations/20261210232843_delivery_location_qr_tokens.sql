alter table public.orders
  add column if not exists delivery_location_token uuid;

update public.orders
set delivery_location_token = pg_catalog.gen_random_uuid()
where fulfillment_type = 'delivery'
  and delivery_location_token is null;

create unique index if not exists orders_delivery_location_token_uidx
  on public.orders(delivery_location_token)
  where delivery_location_token is not null;

create or replace function private.assign_delivery_location_token()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if new.fulfillment_type = 'delivery'
     and new.delivery_location_token is null then
    new.delivery_location_token := pg_catalog.gen_random_uuid();
  end if;
  return new;
end;
$$;

drop trigger if exists orders_assign_delivery_location_token on public.orders;
create trigger orders_assign_delivery_location_token
before insert on public.orders
for each row
execute function private.assign_delivery_location_token();
