revoke select on table public.businesses from anon;
grant select (
  id, name, slug, description, logo_url, cover_url, phone, address, city,
  district, status, pickup_enabled, delivery_enabled, minimum_order,
  estimated_prep_minutes, created_at, updated_at, delivery_latitude,
  delivery_longitude
) on table public.businesses to anon;
