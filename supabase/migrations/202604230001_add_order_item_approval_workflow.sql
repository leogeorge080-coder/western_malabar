alter table public.order_items
  add column if not exists approval_status text not null default 'not_requested'
    check (
      approval_status in (
        'not_requested',
        'approval_required',
        'approved_replacement_added',
        'declined',
        'no_response'
      )
    ),
  add column if not exists approval_contact_method text
    check (approval_contact_method in ('whatsapp', 'phone_call')),
  add column if not exists approval_notes text,
  add column if not exists approval_requested_at timestamptz,
  add column if not exists approval_resolved_at timestamptz,
  add column if not exists replacement_order_item_id uuid references public.order_items(id) on delete set null,
  add column if not exists replacement_product_id uuid references public.products(id) on delete set null,
  add column if not exists replacement_product_name text,
  add column if not exists replacement_barcode text,
  add column if not exists replaced_order_item_id uuid references public.order_items(id) on delete set null,
  add column if not exists is_replacement boolean not null default false;

create or replace function public.request_order_item_approval_atomic(
  p_order_id uuid,
  p_order_item_id uuid,
  p_contact_method text,
  p_notes text default null
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_item public.order_items%rowtype;
  v_contact_method text := lower(trim(coalesce(p_contact_method, '')));
  v_notes text := nullif(trim(coalesce(p_notes, '')), '');
begin
  if v_contact_method not in ('whatsapp', 'phone_call') then
    raise exception 'Please choose WhatsApp or phone call';
  end if;

  select *
  into v_item
  from public.order_items
  where id = p_order_item_id
    and order_id = p_order_id
  for update;

  if not found then
    raise exception 'Order item not found';
  end if;

  if coalesce(v_item.picked_qty, 0) + coalesce(v_item.short_pick_qty, 0) >= coalesce(v_item.qty, 0) then
    raise exception 'This item is already resolved';
  end if;

  update public.order_items
  set picking_status = 'approval_required',
      approval_status = 'approval_required',
      approval_contact_method = v_contact_method,
      approval_notes = v_notes,
      approval_requested_at = timezone('utc', now()),
      approval_resolved_at = null
  where id = v_item.id;

  return jsonb_build_object(
    'ok', true,
    'order_item_id', v_item.id,
    'approval_status', 'approval_required'
  );
end;
$$;

create or replace function public.add_approved_replacement_by_barcode_atomic(
  p_order_id uuid,
  p_order_item_id uuid,
  p_barcode text,
  p_contact_method text default null,
  p_notes text default null
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_item public.order_items%rowtype;
  v_remaining_qty integer;
  v_clean_barcode text := trim(coalesce(p_barcode, ''));
  v_contact_method text := nullif(lower(trim(coalesce(p_contact_method, ''))), '');
  v_notes text := nullif(trim(coalesce(p_notes, '')), '');
  v_product_id uuid;
  v_product_name text;
  v_product_barcode text;
  v_product_brand_name text;
  v_product_is_frozen boolean;
  v_new_order_item_id uuid;
begin
  if v_clean_barcode = '' then
    raise exception 'Please enter a barcode';
  end if;

  if v_contact_method is not null and v_contact_method not in ('whatsapp', 'phone_call') then
    raise exception 'Invalid contact method';
  end if;

  select *
  into v_item
  from public.order_items
  where id = p_order_item_id
    and order_id = p_order_id
  for update;

  if not found then
    raise exception 'Order item not found';
  end if;

  if coalesce(v_item.is_replacement, false) then
    raise exception 'Replacement items cannot be replaced again here';
  end if;

  v_remaining_qty := greatest(
    coalesce(v_item.qty, 0) - coalesce(v_item.picked_qty, 0) - coalesce(v_item.short_pick_qty, 0),
    0
  );

  if v_remaining_qty <= 0 then
    raise exception 'This item has no remaining quantity to replace';
  end if;

  if coalesce(v_item.replacement_order_item_id::text, '') <> '' then
    raise exception 'An approved replacement was already added for this item';
  end if;

  select
    p.id,
    p.name,
    p.barcode,
    coalesce(p.is_frozen, false),
    b.name
  into
    v_product_id,
    v_product_name,
    v_product_barcode,
    v_product_is_frozen,
    v_product_brand_name
  from public.products p
  left join public.brands b on b.id = p.brand_id
  where trim(coalesce(p.barcode, '')) = v_clean_barcode
    and coalesce(p.is_active, true) = true
  limit 1;

  if v_product_id is null then
    raise exception 'No active product found for barcode %', v_clean_barcode;
  end if;

  insert into public.order_items (
    order_id,
    product_id,
    product_name,
    brand_name,
    qty,
    unit_price_cents,
    line_total_cents,
    is_frozen,
    picking_status,
    picked_qty,
    short_pick_qty,
    packed_qty,
    approval_status,
    is_replacement,
    replaced_order_item_id
  )
  values (
    v_item.order_id,
    v_product_id,
    v_product_name,
    v_product_brand_name,
    v_remaining_qty,
    v_item.unit_price_cents,
    coalesce(v_item.unit_price_cents, 0) * v_remaining_qty,
    v_product_is_frozen,
    'pending',
    0,
    0,
    0,
    'not_requested',
    true,
    v_item.id
  )
  returning id into v_new_order_item_id;

  update public.order_items
  set short_pick_qty = coalesce(short_pick_qty, 0) + v_remaining_qty,
      short_pick_reason = coalesce(
        nullif(short_pick_reason, ''),
        'Approved replacement added after customer confirmation'
      ),
      short_picked_at = timezone('utc', now()),
      picking_status = 'short_picked',
      approval_status = 'approved_replacement_added',
      approval_contact_method = coalesce(v_contact_method, approval_contact_method),
      approval_notes = coalesce(v_notes, approval_notes),
      approval_resolved_at = timezone('utc', now()),
      replacement_order_item_id = v_new_order_item_id,
      replacement_product_id = v_product_id,
      replacement_product_name = v_product_name,
      replacement_barcode = v_product_barcode
  where id = v_item.id;

  return jsonb_build_object(
    'ok', true,
    'replacement_order_item_id', v_new_order_item_id,
    'replacement_product_id', v_product_id,
    'replacement_product_name', v_product_name,
    'message', format(
      '%s added as approved replacement for %s',
      v_product_name,
      v_item.product_name
    )
  );
end;
$$;

grant execute on function public.request_order_item_approval_atomic(uuid, uuid, text, text) to authenticated;
grant execute on function public.add_approved_replacement_by_barcode_atomic(uuid, uuid, text, text, text) to authenticated;
