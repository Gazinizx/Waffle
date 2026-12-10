create or replace view public.business_rating_summary with (security_invoker = false) as
select business_id,
       round(avg(rating)::numeric, 1) as average_rating,
       count(*)::integer as rating_count
from public.business_reviews
group by business_id;
grant select on public.business_rating_summary to anon, authenticated;
