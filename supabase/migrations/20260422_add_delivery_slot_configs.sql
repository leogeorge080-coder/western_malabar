create table if not exists public.delivery_slot_configs (
  id uuid primary key default gen_random_uuid(),
  delivery_type text not null check (
    delivery_type in ('home_delivery', 'local_pickup')
  ),
  slot_label text not null,
  sort_order integer not null default 0,
  capacity integer null check (capacity is null or capacity > 0),
  is_active boolean not null default true,
  helper_text text null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (delivery_type, slot_label)
);

insert into public.delivery_slot_configs (
  delivery_type,
  slot_label,
  sort_order,
  capacity,
  is_active,
  helper_text
)
values
  ('home_delivery', 'Tomorrow • 6 PM - 8 PM', 10, 15, true, 'Early evening delivery'),
  ('home_delivery', 'Tomorrow • 8 PM - 10 PM', 20, 15, true, 'Late evening delivery'),
  ('home_delivery', 'Saturday • 10 AM - 12 PM', 30, 20, true, 'Weekend morning delivery'),
  ('local_pickup', 'Tomorrow • 6 PM - 8 PM', 10, null, true, 'Store pickup window'),
  ('local_pickup', 'Tomorrow • 8 PM - 10 PM', 20, null, true, 'Store pickup window'),
  ('local_pickup', 'Saturday • 10 AM - 12 PM', 30, null, true, 'Store pickup window')
on conflict (delivery_type, slot_label) do update
set
  sort_order = excluded.sort_order,
  capacity = excluded.capacity,
  is_active = excluded.is_active,
  helper_text = excluded.helper_text,
  updated_at = now();

create or replace function public.get_delivery_slot_options(
  p_delivery_type text
)
returns table (
  delivery_type text,
  slot_label text,
  sort_order integer,
  capacity integer,
  booked_count integer,
  remaining_capacity integer,
  is_active boolean,
  is_available boolean,
  helper_text text
)
language sql
security definer
set search_path = public
as $$
  with configs as (
    select
      c.delivery_type,
      c.slot_label,
      c.sort_order,
      c.capacity,
      c.is_active,
      c.helper_text
    from public.delivery_slot_configs c
    where c.delivery_type = p_delivery_type
  ),
  bookings as (
    select
      o.delivery_slot as slot_label,
      count(*)::integer as booked_count
    from public.orders o
    where o.delivery_type = p_delivery_type
      and trim(coalesce(o.delivery_slot, '')) <> ''
      and lower(coalesce(o.status, '')) not in (
        'cancelled',
        'delivered',
        'completed',
        'collected'
      )
      and lower(coalesce(o.delivery_status, '')) <> 'delivered'
    group by o.delivery_slot
  )
  select
    c.delivery_type,
    c.slot_label,
    c.sort_order,
    c.capacity,
    coalesce(b.booked_count, 0) as booked_count,
    case
      when c.capacity is null then null
      else greatest(c.capacity - coalesce(b.booked_count, 0), 0)
    end as remaining_capacity,
    c.is_active,
    case
      when c.is_active is not true then false
      when c.capacity is null then true
      else c.capacity - coalesce(b.booked_count, 0) > 0
    end as is_available,
    c.helper_text
  from configs c
  left join bookings b
    on b.slot_label = c.slot_label
  order by c.sort_order asc, c.slot_label asc;
$$;

revoke all on table public.delivery_slot_configs from public;
grant select on table public.delivery_slot_configs to authenticated;

revoke all on function public.get_delivery_slot_options(text) from public;
grant execute on function public.get_delivery_slot_options(text) to authenticated;
