create table if not exists public.customer_addresses (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  label text not null default 'Ev' check (char_length(label) between 1 and 40),
  recipient_name text not null check (char_length(recipient_name) between 1 and 100),
  phone text not null check (char_length(phone) between 10 and 24),
  city text not null check (char_length(city) between 1 and 80),
  district text not null check (char_length(district) between 1 and 80),
  address_line text not null check (char_length(address_line) between 5 and 500),
  is_default boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists customer_addresses_user_created_idx
  on public.customer_addresses(user_id, created_at desc);
create unique index if not exists customer_addresses_one_default_per_user_idx
  on public.customer_addresses(user_id) where is_default;

alter table public.customer_addresses enable row level security;

drop policy if exists "Customers can read their own addresses" on public.customer_addresses;
create policy "Customers can read their own addresses"
  on public.customer_addresses for select to authenticated
  using ((select auth.uid()) = user_id);

drop policy if exists "Customers can add their own addresses" on public.customer_addresses;
create policy "Customers can add their own addresses"
  on public.customer_addresses for insert to authenticated
  with check ((select auth.uid()) = user_id);

drop policy if exists "Customers can update their own addresses" on public.customer_addresses;
create policy "Customers can update their own addresses"
  on public.customer_addresses for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

drop policy if exists "Customers can delete their own addresses" on public.customer_addresses;
create policy "Customers can delete their own addresses"
  on public.customer_addresses for delete to authenticated
  using ((select auth.uid()) = user_id);

create or replace function public.set_customer_default_address(p_address_id uuid)
returns void
language plpgsql
security invoker
set search_path = ''
as $$
begin
  if not exists (
    select 1 from public.customer_addresses
    where id = p_address_id and user_id = (select auth.uid())
  ) then
    raise exception 'Address not found';
  end if;

  update public.customer_addresses
  set is_default = (id = p_address_id), updated_at = now()
  where user_id = (select auth.uid());
end;
$$;

revoke all on function public.set_customer_default_address(uuid) from public, anon;
grant execute on function public.set_customer_default_address(uuid) to authenticated;
grant select, insert, update, delete on public.customer_addresses to authenticated;
