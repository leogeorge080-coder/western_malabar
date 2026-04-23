create table if not exists public.promo_campaigns (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  description text,
  status text not null default 'draft'
    check (status in ('draft', 'active', 'paused', 'archived')),
  benefit_type text not null
    check (benefit_type in ('amount_off', 'percent_off', 'free_delivery', 'bonus_points')),
  amount_off_cents integer,
  percent_off_basis_points integer,
  max_discount_cents integer,
  bonus_points integer,
  min_subtotal_cents integer not null default 0,
  allowed_delivery_type text
    check (allowed_delivery_type in ('home_delivery', 'local_pickup')),
  stack_mode text not null default 'exclusive'
    check (stack_mode in ('exclusive', 'stackable_with_loyalty', 'stackable_all')),
  usage_limit_total integer,
  usage_limit_per_user integer,
  starts_at timestamptz,
  ends_at timestamptz,
  created_at timestamptz not null default timezone('utc', now()),
  updated_at timestamptz not null default timezone('utc', now()),
  check (
    amount_off_cents is not null or
    percent_off_basis_points is not null or
    bonus_points is not null or
    benefit_type = 'free_delivery'
  ),
  check (amount_off_cents is null or amount_off_cents >= 0),
  check (percent_off_basis_points is null or percent_off_basis_points between 1 and 10000),
  check (max_discount_cents is null or max_discount_cents >= 0),
  check (bonus_points is null or bonus_points >= 0),
  check (min_subtotal_cents >= 0),
  check (usage_limit_total is null or usage_limit_total > 0),
  check (usage_limit_per_user is null or usage_limit_per_user > 0),
  check (ends_at is null or starts_at is null or ends_at >= starts_at)
);

create table if not exists public.promo_codes (
  id uuid primary key default gen_random_uuid(),
  campaign_id uuid not null references public.promo_campaigns(id) on delete cascade,
  code text not null,
  normalized_code text not null unique,
  status text not null default 'active'
    check (status in ('active', 'disabled')),
  usage_limit_total integer,
  usage_limit_per_user integer,
  starts_at timestamptz,
  ends_at timestamptz,
  created_at timestamptz not null default timezone('utc', now()),
  updated_at timestamptz not null default timezone('utc', now()),
  check (usage_limit_total is null or usage_limit_total > 0),
  check (usage_limit_per_user is null or usage_limit_per_user > 0),
  check (ends_at is null or starts_at is null or ends_at >= starts_at)
);

create index if not exists idx_promo_codes_campaign_id
  on public.promo_codes(campaign_id);

create table if not exists public.promo_redemptions (
  id uuid primary key default gen_random_uuid(),
  campaign_id uuid not null references public.promo_campaigns(id) on delete restrict,
  promo_code_id uuid not null references public.promo_codes(id) on delete restrict,
  user_id uuid references auth.users(id) on delete set null,
  order_id uuid references public.orders(id) on delete set null,
  status text not null default 'reserved'
    check (status in ('reserved', 'applied', 'voided')),
  discount_cents integer not null default 0,
  bonus_points integer not null default 0,
  metadata jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default timezone('utc', now()),
  updated_at timestamptz not null default timezone('utc', now()),
  check (discount_cents >= 0),
  check (bonus_points >= 0)
);

create index if not exists idx_promo_redemptions_campaign_id
  on public.promo_redemptions(campaign_id);

create index if not exists idx_promo_redemptions_code_id
  on public.promo_redemptions(promo_code_id);

create index if not exists idx_promo_redemptions_user_id
  on public.promo_redemptions(user_id);

create table if not exists public.loyalty_events (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  order_id uuid references public.orders(id) on delete set null,
  event_type text not null
    check (event_type in ('earned', 'redeemed', 'bonus', 'adjusted', 'reversed', 'expired')),
  points_delta integer not null,
  balance_after integer,
  source text,
  note text,
  metadata jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default timezone('utc', now())
);

create index if not exists idx_loyalty_events_user_id_created_at
  on public.loyalty_events(user_id, created_at desc);

create or replace function public.set_timestamp_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = timezone('utc', now());
  return new;
end;
$$;

drop trigger if exists trg_promo_campaigns_updated_at on public.promo_campaigns;
create trigger trg_promo_campaigns_updated_at
before update on public.promo_campaigns
for each row
execute function public.set_timestamp_updated_at();

drop trigger if exists trg_promo_codes_updated_at on public.promo_codes;
create trigger trg_promo_codes_updated_at
before update on public.promo_codes
for each row
execute function public.set_timestamp_updated_at();

drop trigger if exists trg_promo_redemptions_updated_at on public.promo_redemptions;
create trigger trg_promo_redemptions_updated_at
before update on public.promo_redemptions
for each row
execute function public.set_timestamp_updated_at();

create or replace function public.validate_promo_code_atomic(
  p_code text,
  p_user_id uuid default null,
  p_subtotal_cents integer default 0,
  p_delivery_type text default null
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_now timestamptz := timezone('utc', now());
  v_code text := upper(trim(coalesce(p_code, '')));
  v_promo public.promo_codes%rowtype;
  v_campaign public.promo_campaigns%rowtype;
  v_total_code_uses integer := 0;
  v_total_campaign_uses integer := 0;
  v_user_code_uses integer := 0;
  v_user_campaign_uses integer := 0;
  v_discount_cents integer := 0;
  v_bonus_points integer := 0;
  v_waives_delivery_fee boolean := false;
begin
  if v_code = '' then
    return jsonb_build_object(
      'ok', false,
      'message', 'Please enter a promo code'
    );
  end if;

  if coalesce(p_subtotal_cents, 0) < 0 then
    raise exception 'Subtotal cannot be negative';
  end if;

  select *
  into v_promo
  from public.promo_codes
  where normalized_code = v_code
  limit 1;

  if not found then
    return jsonb_build_object(
      'ok', false,
      'message', 'Promo code not found'
    );
  end if;

  select *
  into v_campaign
  from public.promo_campaigns
  where id = v_promo.campaign_id
  limit 1;

  if not found then
    return jsonb_build_object(
      'ok', false,
      'message', 'Promo campaign not found'
    );
  end if;

  if v_promo.status <> 'active' or v_campaign.status <> 'active' then
    return jsonb_build_object(
      'ok', false,
      'message', 'Promo code is not active'
    );
  end if;

  if (v_promo.starts_at is not null and v_now < v_promo.starts_at) or
     (v_campaign.starts_at is not null and v_now < v_campaign.starts_at) then
    return jsonb_build_object(
      'ok', false,
      'message', 'Promo code is not live yet'
    );
  end if;

  if (v_promo.ends_at is not null and v_now > v_promo.ends_at) or
     (v_campaign.ends_at is not null and v_now > v_campaign.ends_at) then
    return jsonb_build_object(
      'ok', false,
      'message', 'Promo code has expired'
    );
  end if;

  if v_campaign.allowed_delivery_type is not null and
     coalesce(trim(p_delivery_type), '') <> v_campaign.allowed_delivery_type then
    return jsonb_build_object(
      'ok', false,
      'message', 'Promo code is not valid for this delivery method'
    );
  end if;

  if coalesce(p_subtotal_cents, 0) < v_campaign.min_subtotal_cents then
    return jsonb_build_object(
      'ok', false,
      'message', format(
        'Minimum spend for this promo is £%s',
        to_char(v_campaign.min_subtotal_cents / 100.0, 'FM999999990.00')
      )
    );
  end if;

  select count(*)
  into v_total_code_uses
  from public.promo_redemptions
  where promo_code_id = v_promo.id
    and status in ('reserved', 'applied');

  select count(*)
  into v_total_campaign_uses
  from public.promo_redemptions
  where campaign_id = v_campaign.id
    and status in ('reserved', 'applied');

  if v_promo.usage_limit_total is not null and v_total_code_uses >= v_promo.usage_limit_total then
    return jsonb_build_object(
      'ok', false,
      'message', 'Promo code usage limit reached'
    );
  end if;

  if v_campaign.usage_limit_total is not null and v_total_campaign_uses >= v_campaign.usage_limit_total then
    return jsonb_build_object(
      'ok', false,
      'message', 'Promo campaign usage limit reached'
    );
  end if;

  if p_user_id is not null then
    select count(*)
    into v_user_code_uses
    from public.promo_redemptions
    where promo_code_id = v_promo.id
      and user_id = p_user_id
      and status in ('reserved', 'applied');

    select count(*)
    into v_user_campaign_uses
    from public.promo_redemptions
    where campaign_id = v_campaign.id
      and user_id = p_user_id
      and status in ('reserved', 'applied');

    if v_promo.usage_limit_per_user is not null and v_user_code_uses >= v_promo.usage_limit_per_user then
      return jsonb_build_object(
        'ok', false,
        'message', 'Promo code already used by this account'
      );
    end if;

    if v_campaign.usage_limit_per_user is not null and v_user_campaign_uses >= v_campaign.usage_limit_per_user then
      return jsonb_build_object(
        'ok', false,
        'message', 'Promo campaign already used by this account'
      );
    end if;
  end if;

  if v_campaign.benefit_type = 'amount_off' then
    v_discount_cents := least(coalesce(v_campaign.amount_off_cents, 0), coalesce(p_subtotal_cents, 0));
  elsif v_campaign.benefit_type = 'percent_off' then
    v_discount_cents := floor(coalesce(p_subtotal_cents, 0) * coalesce(v_campaign.percent_off_basis_points, 0) / 10000.0);
    if v_campaign.max_discount_cents is not null then
      v_discount_cents := least(v_discount_cents, v_campaign.max_discount_cents);
    end if;
  elsif v_campaign.benefit_type = 'free_delivery' then
    v_waives_delivery_fee := true;
  elsif v_campaign.benefit_type = 'bonus_points' then
    v_bonus_points := coalesce(v_campaign.bonus_points, 0);
  end if;

  return jsonb_build_object(
    'ok', true,
    'campaign_id', v_campaign.id,
    'promo_code_id', v_promo.id,
    'campaign_name', v_campaign.name,
    'benefit_type', v_campaign.benefit_type,
    'stack_mode', v_campaign.stack_mode,
    'discount_cents', greatest(v_discount_cents, 0),
    'bonus_points', greatest(v_bonus_points, 0),
    'waives_delivery_fee', v_waives_delivery_fee,
    'message', 'Promo code applied'
  );
end;
$$;

create or replace function public.sync_profile_reward_points_atomic(
  p_user_id uuid
)
returns integer
language plpgsql
security definer
set search_path = public
as $$
declare
  v_points integer := 0;
begin
  select coalesce(sum(points_delta), 0)
  into v_points
  from public.loyalty_events
  where user_id = p_user_id;

  update public.profiles
  set reward_points = v_points,
      next_reward_at = 200
  where id = p_user_id;

  return v_points;
end;
$$;

grant select, insert, update on public.promo_campaigns to authenticated;
grant select, insert, update on public.promo_codes to authenticated;
grant select, insert, update on public.promo_redemptions to authenticated;
grant select, insert on public.loyalty_events to authenticated;

grant execute on function public.validate_promo_code_atomic(text, uuid, integer, text) to authenticated;
grant execute on function public.sync_profile_reward_points_atomic(uuid) to authenticated;
