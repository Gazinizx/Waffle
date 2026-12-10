drop policy if exists "Public can read business reviews" on public.business_reviews;
revoke select on public.business_reviews from anon;

create or replace view public.business_public_reviews
with (security_invoker = false)
as
select business_id, rating, comment, created_at
from public.business_reviews;

grant select on public.business_public_reviews to anon, authenticated;
