alter table public.delivery_zones
  add column if not exists estimated_delivery_minutes integer not null default 30;

alter table public.delivery_zones
  drop constraint if exists delivery_zones_estimated_delivery_minutes_check;

alter table public.delivery_zones
  add constraint delivery_zones_estimated_delivery_minutes_check
  check (estimated_delivery_minutes >= 5 and estimated_delivery_minutes <= 180);
