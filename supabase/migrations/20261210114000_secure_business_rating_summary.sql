-- Replace the SECURITY DEFINER aggregate view with a public, read-only summary table.
drop view if exists public.business_rating_summary;

create table public.business_rating_summary (
  business_id uuid primary key references public.businesses(id) on delete cascade,
  average_rating numeric(3,1) not null default 0,
  rating_count integer not null default 0 check (rating_count >= 0),
  updated_at timestamptz not null default now()
);

insert into public.business_rating_summary (business_id, average_rating, rating_count)
select business_id, round(avg(rating)::numeric, 1), count(*)::integer
from public.business_reviews
group by business_id;

alter table public.business_rating_summary enable row level security;

create policy "Anyone can read business rating summaries"
  on public.business_rating_summary
  for select
  to anon, authenticated
  using (true);

grant select on public.business_rating_summary to anon, authenticated;
revoke insert, update, delete, truncate, references, trigger
  on public.business_rating_summary from anon, authenticated;

create or replace function private.rebuild_business_rating_summary(p_business_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $function$
begin
  insert into public.business_rating_summary (
    business_id, average_rating, rating_count, updated_at
  )
  select
    p_business_id,
    round(avg(review.rating)::numeric, 1),
    count(*)::integer,
    now()
  from public.business_reviews review
  where review.business_id = p_business_id
  having count(*) > 0
  on conflict (business_id) do update
  set average_rating = excluded.average_rating,
      rating_count = excluded.rating_count,
      updated_at = excluded.updated_at;

  if not exists (
    select 1
    from public.business_reviews review
    where review.business_id = p_business_id
  ) then
    delete from public.business_rating_summary
    where business_id = p_business_id;
  end if;
end;
$function$;

create or replace function private.handle_business_review_rating_change()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
begin
  if tg_op = 'DELETE' then
    perform private.rebuild_business_rating_summary(old.business_id);
    return old;
  end if;

  if tg_op = 'UPDATE' and old.business_id is distinct from new.business_id then
    perform private.rebuild_business_rating_summary(old.business_id);
  end if;

  perform private.rebuild_business_rating_summary(new.business_id);
  return new;
end;
$function$;

revoke all on function private.rebuild_business_rating_summary(uuid)
  from public, anon, authenticated;
revoke all on function private.handle_business_review_rating_change()
  from public, anon, authenticated;

drop trigger if exists business_reviews_refresh_rating_summary
  on public.business_reviews;
create trigger business_reviews_refresh_rating_summary
  after insert or update or delete on public.business_reviews
  for each row execute function private.handle_business_review_rating_change();
