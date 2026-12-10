create or replace function public.validate_customer_coupon(
  p_business_id uuid,
  p_coupon_code text,
  p_subtotal numeric,
  p_loyalty_discount numeric default 0
)
returns jsonb
language plpgsql
security invoker
set search_path = ''
as $function$
declare
  v_coupon public.coupons%rowtype;
  v_remaining_subtotal numeric;
  v_discount numeric;
  v_code text;
begin
  if auth.uid() is null then
    return jsonb_build_object(
      'valid', false,
      'discount', 0,
      'message', 'Kuponu doğrulamak için giriş yapmalısın.'
    );
  end if;

  v_code := upper(btrim(coalesce(p_coupon_code, '')));
  if v_code = '' then
    return jsonb_build_object('valid', false, 'discount', 0, 'message', 'Kupon kodu gir.');
  end if;

  if coalesce(p_subtotal, 0) <= 0 or coalesce(p_loyalty_discount, 0) < 0 then
    return jsonb_build_object('valid', false, 'discount', 0, 'message', 'Sepet tutarı geçersiz.');
  end if;

  select coupon.*
    into v_coupon
  from public.coupons coupon
  where coupon.business_id = p_business_id
    and upper(coupon.code) = v_code
    and coupon.is_active
    and (coupon.starts_at is null or coupon.starts_at <= now())
    and (coupon.ends_at is null or coupon.ends_at > now())
  limit 1;

  if not found then
    return jsonb_build_object(
      'valid', false,
      'discount', 0,
      'message', 'Kupon kodu geçersiz veya kullanım süresi dolmuş.'
    );
  end if;

  if v_coupon.usage_limit is not null
     and v_coupon.usage_count >= v_coupon.usage_limit then
    return jsonb_build_object(
      'valid', false,
      'discount', 0,
      'message', 'Kuponun kullanım hakkı dolmuş.'
    );
  end if;

  if p_subtotal < v_coupon.minimum_order then
    return jsonb_build_object(
      'valid', false,
      'discount', 0,
      'message', 'Kupon için minimum sepet tutarı sağlanmıyor.'
    );
  end if;

  v_remaining_subtotal := greatest(
    p_subtotal - least(p_loyalty_discount, p_subtotal),
    0
  );

  if v_coupon.discount_type = 'fixed' then
    v_discount := least(v_coupon.discount_value, v_remaining_subtotal);
  elsif v_coupon.discount_type = 'percentage'
        and v_coupon.discount_value <= 100 then
    v_discount := least(
      v_remaining_subtotal * v_coupon.discount_value / 100,
      v_remaining_subtotal
    );
  else
    return jsonb_build_object(
      'valid', false,
      'discount', 0,
      'message', 'Kupon türü veya indirim oranı geçersiz.'
    );
  end if;

  if v_discount <= 0 then
    return jsonb_build_object(
      'valid', false,
      'discount', 0,
      'message', 'Bu sepet için kupon indirimi uygulanamıyor.'
    );
  end if;

  return jsonb_build_object(
    'valid', true,
    'discount', round(v_discount, 2),
    'message', 'Kupon uygulandı. İndirim toplam tutara yansıtıldı.'
  );
end;
$function$;

revoke all on function public.validate_customer_coupon(uuid, text, numeric, numeric)
  from public, anon;
grant execute on function public.validate_customer_coupon(uuid, text, numeric, numeric)
  to authenticated;
