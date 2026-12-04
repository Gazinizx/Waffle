create unique index if not exists coupons_business_upper_code_uidx on public.coupons (business_id, upper(code));
