-- Replace the privileged public-review view with an invoker-security view.
-- Public users can read only non-identifying review display fields.
drop view if exists public.business_public_reviews;

drop policy if exists "Public can read review display fields" on public.business_reviews;
create policy "Public can read review display fields"
on public.business_reviews
for select
to anon, authenticated
using (true);

revoke select on table public.business_reviews from anon, authenticated;
grant select (business_id, rating, comment, created_at)
  on table public.business_reviews to anon;
grant select (id, business_id, order_id, rating, comment, created_at)
  on table public.business_reviews to authenticated;

create view public.business_public_reviews
with (security_invoker = true)
as
select business_id, rating, comment, created_at
from public.business_reviews;

revoke all on table public.business_public_reviews from anon, authenticated;
grant select on table public.business_public_reviews to anon, authenticated;
