create or replace function private.create_business_after_approval()
returns trigger language plpgsql security definer set search_path = ''
as $function$
declare new_business_id uuid; new_slug text;
begin
  if old.status is distinct from 'approved' and new.status = 'approved' then
    new_slug := trim(both '-' from regexp_replace(lower(new.business_name), '[^a-z0-9]+', '-', 'g')) || '-' || substr(gen_random_uuid()::text, 1, 8);
    insert into public.businesses (owner_id, name, slug, phone, address, city, district, status)
    values (new.applicant_id, new.business_name, new_slug, new.contact_phone, new.address, new.city, new.district, 'active')
    returning id into new_business_id;
    insert into public.business_loyalty_settings (business_id) values (new_business_id) on conflict (business_id) do nothing;
    new.reviewed_at := now();
    new.reviewed_by := (select auth.uid());
  end if;
  return new;
end;
$function$;

create or replace function private.review_business_application(p_application_id uuid, p_approve boolean)
returns uuid language plpgsql security definer set search_path = ''
as $function$
declare v_application public.business_applications%rowtype; v_business_id uuid; v_slug text;
begin
  if auth.uid() is null or not private.is_platform_admin() then raise exception 'Bu işlem için yönetici yetkisi gerekli.' using errcode = '42501'; end if;
  select * into v_application from public.business_applications where id = p_application_id for update;
  if not found then raise exception 'Başvuru bulunamadı.' using errcode = 'P0002'; end if;
  if v_application.status <> 'pending' then raise exception 'Bu başvuru daha önce değerlendirilmiş.'; end if;
  if p_approve then
    v_slug := coalesce(nullif(trim(both '-' from regexp_replace(lower(v_application.business_name), '[^a-z0-9]+', '-', 'g')), ''), 'waffle') || '-' || substr(gen_random_uuid()::text, 1, 8);
    insert into public.businesses (owner_id, name, slug, phone, address, city, district, status)
    values (v_application.applicant_id, v_application.business_name, v_slug, v_application.contact_phone, v_application.address, v_application.city, v_application.district, 'active')
    returning id into v_business_id;
    insert into public.business_loyalty_settings (business_id) values (v_business_id) on conflict (business_id) do nothing;
  end if;
  update public.business_applications
  set status = case when p_approve then 'approved' else 'rejected' end, reviewed_by = auth.uid(), reviewed_at = now()
  where id = p_application_id;
  return v_business_id;
end;
$function$;

drop policy if exists businesses_public_owner_member_admin_read on public.businesses;
create policy businesses_public_owner_member_admin_read on public.businesses for select
using (status = 'active' or owner_id = (select auth.uid()) or (select private.is_platform_admin()));

drop policy if exists "Business members can read their reviews" on public.business_reviews;
create policy "Business owners can read their reviews" on public.business_reviews for select
using (exists (select 1 from public.businesses b where b.id = business_reviews.business_id and b.owner_id = (select auth.uid())));

drop policy if exists loyalty_transactions_read_related_wallet on public.loyalty_transactions;
create policy loyalty_transactions_read_related_wallet on public.loyalty_transactions for select
using (exists (select 1 from public.loyalty_wallets w where w.id = loyalty_transactions.wallet_id and (
  w.customer_id = (select auth.uid()) or exists (select 1 from public.businesses b where b.id = w.business_id and b.owner_id = (select auth.uid()))
)));

drop policy if exists wallets_read_customer_business_or_admin on public.loyalty_wallets;
create policy wallets_read_customer_business_or_admin on public.loyalty_wallets for select
using (customer_id = (select auth.uid()) or exists (select 1 from public.businesses b where b.id = loyalty_wallets.business_id and b.owner_id = (select auth.uid())) or (select private.is_platform_admin()));

drop policy if exists order_items_read_related_order on public.order_items;
create policy order_items_read_related_order on public.order_items for select
using (exists (select 1 from public.orders o where o.id = order_items.order_id and (
  o.customer_id = (select auth.uid()) or exists (select 1 from public.businesses b where b.id = o.business_id and b.owner_id = (select auth.uid()))
)));

drop policy if exists orders_read_customer_business_or_admin on public.orders;
create policy orders_read_customer_business_or_admin on public.orders for select
using (customer_id = (select auth.uid()) or exists (select 1 from public.businesses b where b.id = orders.business_id and b.owner_id = (select auth.uid())) or (select private.is_platform_admin()));

drop policy if exists orders_update_by_business on public.orders;
create policy orders_update_by_business on public.orders for update
using (exists (select 1 from public.businesses b where b.id = orders.business_id and b.owner_id = (select auth.uid())))
with check (exists (select 1 from public.businesses b where b.id = orders.business_id and b.owner_id = (select auth.uid())));

drop function if exists public.add_business_staff_by_email(uuid, text);
drop function if exists public.remove_business_staff(uuid, uuid);
drop function if exists public.get_business_staff(uuid);
drop function if exists private.add_business_staff_by_email_internal(uuid, text);
drop function if exists private.remove_business_staff_internal(uuid, uuid);
drop function if exists private.get_business_staff_internal(uuid);
drop function if exists private.is_business_member(uuid);
drop table if exists public.business_members;
