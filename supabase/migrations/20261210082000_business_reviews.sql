create table if not exists public.business_reviews (
 id uuid primary key default gen_random_uuid(),
 business_id uuid not null references public.businesses(id) on delete cascade,
 order_id uuid not null unique references public.orders(id) on delete cascade,
 customer_id uuid not null references auth.users(id) on delete cascade,
 rating smallint not null check (rating between 1 and 5),
 comment text check (comment is null or char_length(comment) <= 500),
 created_at timestamptz not null default now()
);
create index if not exists business_reviews_business_created_idx on public.business_reviews(business_id,created_at desc);
alter table public.business_reviews enable row level security;
create policy "Customers can read their own business reviews" on public.business_reviews for select to authenticated using (customer_id=(select auth.uid()));
create policy "Business members can read their reviews" on public.business_reviews for select to authenticated using (
 exists(select 1 from public.business_members m where m.business_id=business_reviews.business_id and m.user_id=(select auth.uid()))
 or exists(select 1 from public.businesses b where b.id=business_reviews.business_id and b.owner_id=(select auth.uid()))
);
create policy "Customers can review their completed orders" on public.business_reviews for insert to authenticated with check (
 customer_id=(select auth.uid()) and exists(select 1 from public.orders o where o.id=business_reviews.order_id and o.business_id=business_reviews.business_id and o.customer_id=(select auth.uid()) and o.status='completed')
);
create policy "Customers can update their own review" on public.business_reviews for update to authenticated using(customer_id=(select auth.uid())) with check (
 customer_id=(select auth.uid()) and exists(select 1 from public.orders o where o.id=business_reviews.order_id and o.business_id=business_reviews.business_id and o.customer_id=(select auth.uid()) and o.status='completed')
);
grant select,insert,update on public.business_reviews to authenticated;
