alter table public.orders
add column if not exists checkout_idempotency_key text;

create unique index if not exists idx_orders_user_checkout_idempotency_key
on public.orders (user_id, checkout_idempotency_key)
where checkout_idempotency_key is not null;

create unique index if not exists idx_orders_stripe_payment_intent_id_unique
on public.orders (stripe_payment_intent_id)
where stripe_payment_intent_id is not null;

create or replace function public.place_order_v2_idempotent(
  p_address jsonb,
  p_address_id uuid,
  p_delivery_type text,
  p_delivery_slot text,
  p_payment_method text,
  p_payment_status text,
  p_stripe_payment_intent_id text,
  p_use_rewards boolean,
  p_cart_items jsonb,
  p_promo_code text default null,
  p_idempotency_key text default null
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_user_id uuid := auth.uid();
  v_idempotency_key text := nullif(trim(coalesce(p_idempotency_key, '')), '');
  v_payment_intent_id text := nullif(trim(coalesce(p_stripe_payment_intent_id, '')), '');
  v_existing record;
  v_result jsonb;
  v_order_id uuid;
begin
  if v_user_id is null then
    raise exception 'Not authenticated';
  end if;

  if v_idempotency_key is not null then
    select
      o.id,
      o.order_number,
      o.qr_code_value,
      o.subtotal_cents,
      o.delivery_fee_cents,
      o.promo_discount_cents,
      o.promo_delivery_fee_waived_cents,
      o.promo_bonus_points,
      o.reward_discount_cents,
      o.points_redeemed,
      o.total_cents
    into v_existing
    from public.orders o
    where o.user_id = v_user_id
      and o.checkout_idempotency_key = v_idempotency_key
    order by o.created_at desc
    limit 1;

    if found then
      return jsonb_build_object(
        'order_id', v_existing.id,
        'order_number', v_existing.order_number,
        'qr_code_value', v_existing.qr_code_value,
        'subtotal_cents', coalesce(v_existing.subtotal_cents, 0),
        'delivery_fee_cents', coalesce(v_existing.delivery_fee_cents, 0),
        'promo_discount_cents', coalesce(v_existing.promo_discount_cents, 0),
        'promo_delivery_fee_waived_cents', coalesce(v_existing.promo_delivery_fee_waived_cents, 0),
        'promo_bonus_points', coalesce(v_existing.promo_bonus_points, 0),
        'reward_discount_cents', coalesce(v_existing.reward_discount_cents, 0),
        'points_redeemed', coalesce(v_existing.points_redeemed, 0),
        'total_cents', coalesce(v_existing.total_cents, 0)
      );
    end if;
  end if;

  if v_payment_intent_id is not null then
    select
      o.id,
      o.order_number,
      o.qr_code_value,
      o.subtotal_cents,
      o.delivery_fee_cents,
      o.promo_discount_cents,
      o.promo_delivery_fee_waived_cents,
      o.promo_bonus_points,
      o.reward_discount_cents,
      o.points_redeemed,
      o.total_cents
    into v_existing
    from public.orders o
    where o.user_id = v_user_id
      and o.stripe_payment_intent_id = v_payment_intent_id
    order by o.created_at desc
    limit 1;

    if found then
      return jsonb_build_object(
        'order_id', v_existing.id,
        'order_number', v_existing.order_number,
        'qr_code_value', v_existing.qr_code_value,
        'subtotal_cents', coalesce(v_existing.subtotal_cents, 0),
        'delivery_fee_cents', coalesce(v_existing.delivery_fee_cents, 0),
        'promo_discount_cents', coalesce(v_existing.promo_discount_cents, 0),
        'promo_delivery_fee_waived_cents', coalesce(v_existing.promo_delivery_fee_waived_cents, 0),
        'promo_bonus_points', coalesce(v_existing.promo_bonus_points, 0),
        'reward_discount_cents', coalesce(v_existing.reward_discount_cents, 0),
        'points_redeemed', coalesce(v_existing.points_redeemed, 0),
        'total_cents', coalesce(v_existing.total_cents, 0)
      );
    end if;
  end if;

  v_result := public.place_order_v2_atomic(
    p_address,
    p_address_id,
    p_delivery_type,
    p_delivery_slot,
    p_payment_method,
    p_payment_status,
    p_stripe_payment_intent_id,
    p_use_rewards,
    p_cart_items,
    p_promo_code
  );

  v_order_id := nullif(v_result->>'order_id', '')::uuid;
  if v_order_id is null then
    raise exception 'Order creation returned an invalid order id';
  end if;

  if v_idempotency_key is not null then
    update public.orders
    set checkout_idempotency_key = v_idempotency_key
    where id = v_order_id
      and user_id = v_user_id;
  end if;

  return v_result;
exception
  when unique_violation then
    if v_idempotency_key is not null then
      select
        o.id,
        o.order_number,
        o.qr_code_value,
        o.subtotal_cents,
        o.delivery_fee_cents,
        o.promo_discount_cents,
        o.promo_delivery_fee_waived_cents,
        o.promo_bonus_points,
        o.reward_discount_cents,
        o.points_redeemed,
        o.total_cents
      into v_existing
      from public.orders o
      where o.user_id = v_user_id
        and o.checkout_idempotency_key = v_idempotency_key
      order by o.created_at desc
      limit 1;

      if found then
        return jsonb_build_object(
          'order_id', v_existing.id,
          'order_number', v_existing.order_number,
          'qr_code_value', v_existing.qr_code_value,
          'subtotal_cents', coalesce(v_existing.subtotal_cents, 0),
          'delivery_fee_cents', coalesce(v_existing.delivery_fee_cents, 0),
          'promo_discount_cents', coalesce(v_existing.promo_discount_cents, 0),
          'promo_delivery_fee_waived_cents', coalesce(v_existing.promo_delivery_fee_waived_cents, 0),
          'promo_bonus_points', coalesce(v_existing.promo_bonus_points, 0),
          'reward_discount_cents', coalesce(v_existing.reward_discount_cents, 0),
          'points_redeemed', coalesce(v_existing.points_redeemed, 0),
          'total_cents', coalesce(v_existing.total_cents, 0)
        );
      end if;
    end if;

    if v_payment_intent_id is not null then
      select
        o.id,
        o.order_number,
        o.qr_code_value,
        o.subtotal_cents,
        o.delivery_fee_cents,
        o.promo_discount_cents,
        o.promo_delivery_fee_waived_cents,
        o.promo_bonus_points,
        o.reward_discount_cents,
        o.points_redeemed,
        o.total_cents
      into v_existing
      from public.orders o
      where o.user_id = v_user_id
        and o.stripe_payment_intent_id = v_payment_intent_id
      order by o.created_at desc
      limit 1;

      if found then
        return jsonb_build_object(
          'order_id', v_existing.id,
          'order_number', v_existing.order_number,
          'qr_code_value', v_existing.qr_code_value,
          'subtotal_cents', coalesce(v_existing.subtotal_cents, 0),
          'delivery_fee_cents', coalesce(v_existing.delivery_fee_cents, 0),
          'promo_discount_cents', coalesce(v_existing.promo_discount_cents, 0),
          'promo_delivery_fee_waived_cents', coalesce(v_existing.promo_delivery_fee_waived_cents, 0),
          'promo_bonus_points', coalesce(v_existing.promo_bonus_points, 0),
          'reward_discount_cents', coalesce(v_existing.reward_discount_cents, 0),
          'points_redeemed', coalesce(v_existing.points_redeemed, 0),
          'total_cents', coalesce(v_existing.total_cents, 0)
        );
      end if;
    end if;

    raise;
end;
$$;

grant execute on function public.place_order_v2_idempotent(
  jsonb,
  uuid,
  text,
  text,
  text,
  text,
  text,
  boolean,
  jsonb,
  text,
  text
) to authenticated;
