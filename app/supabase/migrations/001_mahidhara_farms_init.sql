-- ⚠️ DO NOT RE-RUN after 002/003: re-running undoes staff/idempotency fixes (B5).
-- =====================================================================
-- Mahidhara Farms — complete Supabase schema, version 1.2 (20 Dec 2026)
-- FREE TIER friendly. Creates: 11 tables, indexes, triggers,
-- Row Level Security policies, 3 RPCs (place_order, get_order_status,
-- submit_feedback) and seed data (5 categories, 9 products,
-- 13 variants, 10 settings).
-- Run in: Supabase Dashboard -> SQL Editor -> New query -> paste ALL
-- of this file -> Run. Expect: "Success. No rows returned".
-- Safe to re-run: tables/indexes use IF NOT EXISTS, policies are
-- dropped/recreated, seed rows use ON CONFLICT DO NOTHING (so re-running
-- never overwrites prices/settings the company has edited).
--
-- Money is stored as paise integers (₹360 = 36000) — never floats.
-- Guest checkout: customers need no login. Anon users can only read the
-- active catalogue/settings and call three RPCs (place_order,
-- get_order_status, submit_feedback). All order writes go through
-- place_order(), which recomputes prices/totals on the server.
-- =====================================================================

-- No extensions required: gen_random_uuid() is built into
-- PostgreSQL 13+ (Supabase runs PostgreSQL 15+).

-- ---------------------------------------------------------------------
-- Helper: updated_at
-- ---------------------------------------------------------------------
create or replace function public.set_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

-- ---------------------------------------------------------------------
-- Catalogue
-- ---------------------------------------------------------------------
create table if not exists public.categories (
  id          uuid primary key default gen_random_uuid(),
  slug        text not null unique,
  name        text not null,
  sort_order  int  not null default 0,
  is_active   boolean not null default true,
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);

create table if not exists public.products (
  id           uuid primary key default gen_random_uuid(),
  category_id  uuid not null references public.categories(id),
  slug         text not null unique,
  name         text not null,
  local_name   text,
  description  text,
  -- Bundled Flutter asset path (images ship inside the app to save
  -- free-tier storage/bandwidth). Example: assets/images/groundnut_oil.jpg
  image_asset  text,
  usage_info   text,
  storage_info text,
  is_active    boolean not null default true,
  sort_order   int not null default 0,
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now()
);

create table if not exists public.product_variants (
  id           uuid primary key default gen_random_uuid(),
  product_id   uuid not null references public.products(id) on delete cascade,
  pack_label   text not null,              -- '500 ml', '1 L', '1 kg' ...
  pack_value   numeric not null check (pack_value > 0),
  pack_unit    text not null check (pack_unit in ('ml', 'l', 'g', 'kg')),
  price_paise  int not null check (price_paise > 0),
  mrp_paise    int check (mrp_paise is null or mrp_paise >= price_paise),
  sku          text unique,
  is_active    boolean not null default true,
  sort_order   int not null default 0,
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now(),
  unique (product_id, pack_label)
);

create table if not exists public.app_settings (
  key        text primary key,
  value      jsonb not null,
  updated_at timestamptz not null default now()
);

-- ---------------------------------------------------------------------
-- Admins (company staff who log in to Supabase Auth / a future admin app)
-- ---------------------------------------------------------------------
create table if not exists public.admin_users (
  user_id    uuid primary key references auth.users(id) on delete cascade,
  email      text,
  role       text not null default 'admin' check (role in ('admin', 'staff')),
  created_at timestamptz not null default now()
);

create or replace function public.is_admin()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.admin_users where user_id = auth.uid()
  );
$$;

-- ---------------------------------------------------------------------
-- Orders
-- ---------------------------------------------------------------------
create table if not exists public.orders (
  id              uuid primary key default gen_random_uuid(),
  order_code      text not null unique,    -- MF-20261220-0042
  customer_name   text not null check (char_length(trim(customer_name)) >= 2),
  customer_phone  text not null check (customer_phone ~ '^[6-9][0-9]{9}$'),
  address_line    text not null check (char_length(trim(address_line)) >= 10),
  landmark        text,
  city            text,
  pincode         text not null check (pincode ~ '^[1-9][0-9]{5}$'),
  delivery_note   text,
  subtotal_paise     int not null check (subtotal_paise >= 0),
  delivery_fee_paise int not null check (delivery_fee_paise >= 0),
  total_paise        int not null check (total_paise >= 0),
  constraint orders_total_matches
    check (total_paise = subtotal_paise + delivery_fee_paise),
  payment_method  text not null check (payment_method in ('upi', 'cod')),
  payment_status  text not null check (payment_status in
    ('pending_verification', 'verified', 'rejected', 'cod_pending', 'collected')),
  order_status    text not null default 'placed' check (order_status in
    ('placed', 'confirmed', 'packing', 'out_for_delivery', 'delivered', 'cancelled')),
  source          text not null default 'app',
  whatsapp_sent_at timestamptz,
  created_at      timestamptz not null default now(),
  updated_at      timestamptz not null default now()
);

create table if not exists public.order_items (
  id                    uuid primary key default gen_random_uuid(),
  order_id              uuid not null references public.orders(id) on delete cascade,
  product_id            uuid references public.products(id) on delete set null,
  variant_id            uuid references public.product_variants(id) on delete set null,
  product_name_snapshot text not null,
  pack_label_snapshot   text not null,
  unit_price_paise      int not null check (unit_price_paise > 0),
  quantity              int not null check (quantity > 0 and quantity <= 99),
  line_total_paise      int not null
    check (line_total_paise = unit_price_paise * quantity),
  created_at            timestamptz not null default now()
);

create table if not exists public.payments (
  id           uuid primary key default gen_random_uuid(),
  order_id     uuid not null references public.orders(id) on delete cascade,
  method       text not null check (method in ('upi', 'cod')),
  amount_paise int not null check (amount_paise >= 0),
  status       text not null check (status in
    ('pending_verification', 'verified', 'rejected', 'cod_pending', 'collected')),
  utr          text,
  verified_by  uuid references auth.users(id) on delete set null,
  verified_at  timestamptz,
  note         text,
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now()
);

-- One UTR can pay for only one order (blocks duplicate/fake reuse).
create unique index if not exists payments_utr_unique
  on public.payments (utr) where utr is not null;

create table if not exists public.order_status_history (
  id         uuid primary key default gen_random_uuid(),
  order_id   uuid not null references public.orders(id) on delete cascade,
  old_status text,
  new_status text not null,
  changed_by uuid references auth.users(id) on delete set null,
  note       text,
  created_at timestamptz not null default now()
);

create table if not exists public.feedback (
  id             uuid primary key default gen_random_uuid(),
  order_code     text,
  customer_name  text,
  customer_phone text check (customer_phone is null
                              or customer_phone ~ '^[6-9][0-9]{9}$'),
  rating         int check (rating is null or (rating >= 1 and rating <= 5)),
  category       text not null check (category in
    ('product_quality', 'delivery', 'payment', 'app_problem',
     'report_issue', 'other')),
  message        text not null
    check (char_length(trim(message)) between 5 and 2000),
  status         text not null default 'new'
    check (status in ('new', 'reviewed', 'resolved')),
  created_at     timestamptz not null default now()
);

-- Daily counter for order codes (only touched by place_order()).
create table if not exists public.order_code_counters (
  day      date primary key,
  last_seq int not null default 0
);

-- ---------------------------------------------------------------------
-- Indexes
-- ---------------------------------------------------------------------
create index if not exists orders_created_at_idx
  on public.orders (created_at desc);
create index if not exists orders_customer_phone_idx
  on public.orders (customer_phone);
create index if not exists orders_order_status_idx
  on public.orders (order_status);
create index if not exists order_items_order_id_idx
  on public.order_items (order_id);
create index if not exists products_category_active_idx
  on public.products (category_id, is_active);
create index if not exists variants_product_active_idx
  on public.product_variants (product_id, is_active);
create index if not exists feedback_created_status_idx
  on public.feedback (created_at desc, status);
create index if not exists status_history_order_idx
  on public.order_status_history (order_id, created_at);

-- ---------------------------------------------------------------------
-- updated_at triggers
-- ---------------------------------------------------------------------
do $$
declare t text;
begin
  foreach t in array array[
    'categories', 'products', 'product_variants', 'app_settings',
    'orders', 'payments'
  ] loop
    execute format('drop trigger if exists %I on public.%I',
                   t || '_set_updated_at', t);
    execute format(
      'create trigger %I before update on public.%I
         for each row execute function public.set_updated_at()',
      t || '_set_updated_at', t);
  end loop;
end;
$$;

-- Status history trigger (order_status or payment_status changes).
create or replace function public.log_order_status_change()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if new.order_status is distinct from old.order_status
     or new.payment_status is distinct from old.payment_status then
    insert into public.order_status_history
      (order_id, old_status, new_status, changed_by, note)
    values (
      new.id,
      old.order_status,
      new.order_status,
      auth.uid(),
      case
        when new.payment_status is distinct from old.payment_status
        then 'payment: ' || old.payment_status || ' -> ' || new.payment_status
        else null
      end
    );
  end if;
  return new;
end;
$$;

drop trigger if exists orders_log_status on public.orders;
create trigger orders_log_status
  after update on public.orders
  for each row execute function public.log_order_status_change();

-- ---------------------------------------------------------------------
-- Row Level Security
-- ---------------------------------------------------------------------
alter table public.categories          enable row level security;
alter table public.products            enable row level security;
alter table public.product_variants    enable row level security;
alter table public.app_settings        enable row level security;
alter table public.admin_users         enable row level security;
alter table public.orders              enable row level security;
alter table public.order_items         enable row level security;
alter table public.payments            enable row level security;
alter table public.order_status_history enable row level security;
alter table public.feedback            enable row level security;
alter table public.order_code_counters enable row level security;

-- Public (anon + signed-in) may READ the active catalogue + settings.
-- No direct anon access to orders/payments/feedback/admin tables at all.
revoke all on public.categories, public.products, public.product_variants,
  public.app_settings, public.admin_users, public.orders,
  public.order_items, public.payments, public.order_status_history,
  public.feedback, public.order_code_counters
  from anon, authenticated;
grant select on public.categories, public.products,
  public.product_variants, public.app_settings to anon, authenticated;
grant select, insert, update, delete on public.categories, public.products,
  public.product_variants, public.app_settings, public.admin_users,
  public.orders, public.order_items, public.payments,
  public.order_status_history, public.feedback to authenticated;
-- (RLS policies below still restrict authenticated writes to admins.)

drop policy if exists categories_public_read on public.categories;
create policy categories_public_read on public.categories
  for select to anon, authenticated using (is_active);

drop policy if exists products_public_read on public.products;
create policy products_public_read on public.products
  for select to anon, authenticated using (is_active);

drop policy if exists variants_public_read on public.product_variants;
create policy variants_public_read on public.product_variants
  for select to anon, authenticated using (is_active);

drop policy if exists settings_public_read on public.app_settings;
create policy settings_public_read on public.app_settings
  for select to anon, authenticated using (true);

drop policy if exists admin_users_self_read on public.admin_users;
create policy admin_users_self_read on public.admin_users
  for select to authenticated using (user_id = auth.uid() or public.is_admin());

-- Admins manage everything.
do $$
declare t text;
begin
  foreach t in array array[
    'categories', 'products', 'product_variants', 'app_settings',
    'admin_users', 'orders', 'order_items', 'payments',
    'order_status_history', 'feedback'
  ] loop
    execute format('drop policy if exists %I on public.%I',
                   t || '_admin_all', t);
    execute format(
      'create policy %I on public.%I for all to authenticated
         using (public.is_admin()) with check (public.is_admin())',
      t || '_admin_all', t);
  end loop;
end;
$$;

-- ---------------------------------------------------------------------
-- RPC: place_order — the ONLY way guests create orders.
-- Prices/totals are computed here from product_variants + app_settings;
-- anything the client sends about money is ignored.
-- p_items: [{"product_slug":"groundnut_oil","pack_label":"1 L","quantity":2}]
--          (or {"variant_id":"<uuid>","quantity":2})
-- p_client_order_code: optional code already shown to the customer
--          (e.g. in the UPI payment note). Used only if well-formed
--          and unused; otherwise the server generates the next code.
-- ---------------------------------------------------------------------
create or replace function public.place_order(
  p_customer_name     text,
  p_customer_phone    text,
  p_address_line      text,
  p_landmark          text,
  p_city              text,
  p_pincode           text,
  p_delivery_note     text,
  p_payment_method    text,
  p_utr               text,
  p_items             jsonb,
  p_client_order_code text default null
)
returns table (
  order_code         text,
  subtotal_paise     int,
  delivery_fee_paise int,
  total_paise        int,
  payment_status     text,
  order_status       text,
  created_at         timestamptz
)
language plpgsql
security definer
set search_path = public
as $$
declare
  v_item        jsonb;
  v_variant     record;
  v_qty         int;
  v_subtotal    int := 0;
  v_delivery    int;
  v_total       int;
  v_fee_setting int;
  v_free_above  int;
  v_min_order   int;
  v_code        text;
  v_seq         int;
  v_order_id    uuid;
  v_pay_status  text;
  v_created     timestamptz;
  v_lines       jsonb := '[]'::jsonb;
begin
  -- ---- validate customer ----
  if p_customer_name is null or char_length(trim(p_customer_name)) < 2 then
    raise exception 'Please enter your name';
  end if;
  if p_customer_phone is null or p_customer_phone !~ '^[6-9][0-9]{9}$' then
    raise exception 'Please enter a valid 10-digit mobile number';
  end if;
  if p_address_line is null or char_length(trim(p_address_line)) < 10 then
    raise exception 'Please enter your full address';
  end if;
  if p_pincode is null or p_pincode !~ '^[1-9][0-9]{5}$' then
    raise exception 'Please enter a valid 6-digit pincode';
  end if;
  if p_payment_method not in ('upi', 'cod') then
    raise exception 'Invalid payment method';
  end if;
  p_utr := nullif(trim(coalesce(p_utr, '')), '');
  if p_payment_method = 'upi'
     and (p_utr is null or p_utr !~ '^[A-Za-z0-9]{8,24}$') then
    raise exception 'Please enter the UTR / transaction ID';
  end if;
  if p_items is null or jsonb_typeof(p_items) <> 'array'
     or jsonb_array_length(p_items) = 0
     or jsonb_array_length(p_items) > 50 then
    raise exception 'Your cart is empty';
  end if;

  -- ---- price every line from the database ----
  for v_item in select * from jsonb_array_elements(p_items) loop
    v_qty := coalesce((v_item ->> 'quantity')::int, 0);
    if v_qty < 1 or v_qty > 99 then
      raise exception 'Invalid quantity';
    end if;

    select pv.id as variant_id, pv.pack_label, pv.price_paise,
           p.id as product_id, p.name as product_name
      into v_variant
      from public.product_variants pv
      join public.products p on p.id = pv.product_id
     where pv.is_active and p.is_active
       and (
         (v_item ->> 'variant_id' is not null
            and pv.id = (v_item ->> 'variant_id')::uuid)
         or
         (v_item ->> 'variant_id' is null
            and p.slug = v_item ->> 'product_slug'
            and pv.pack_label = v_item ->> 'pack_label')
       )
     limit 1;

    if not found then
      raise exception 'One item in your cart is no longer available';
    end if;

    v_subtotal := v_subtotal + v_variant.price_paise * v_qty;
    v_lines := v_lines || jsonb_build_object(
      'product_id', v_variant.product_id,
      'variant_id', v_variant.variant_id,
      'product_name', v_variant.product_name,
      'pack_label', v_variant.pack_label,
      'unit_price_paise', v_variant.price_paise,
      'quantity', v_qty
    );
  end loop;

  -- ---- delivery rules from settings (with safe defaults) ----
  select coalesce((value #>> '{}')::int, 4900) into v_fee_setting
    from public.app_settings where key = 'delivery_fee_paise';
  select coalesce((value #>> '{}')::int, 99900) into v_free_above
    from public.app_settings where key = 'free_delivery_threshold_paise';
  select coalesce((value #>> '{}')::int, 0) into v_min_order
    from public.app_settings where key = 'min_order_paise';
  v_fee_setting := coalesce(v_fee_setting, 4900);
  v_free_above  := coalesce(v_free_above, 99900);
  v_min_order   := coalesce(v_min_order, 0);

  if v_subtotal < v_min_order then
    raise exception 'Minimum order amount not reached';
  end if;
  v_delivery := case when v_subtotal >= v_free_above then 0
                     else v_fee_setting end;
  v_total := v_subtotal + v_delivery;
  v_pay_status := case when p_payment_method = 'upi'
                       then 'pending_verification' else 'cod_pending' end;

  -- ---- order code ----
  if p_client_order_code is not null
     and p_client_order_code ~ '^MF-[0-9]{8}-[0-9]{4}$'
     and not exists (select 1 from public.orders o
                      where o.order_code = p_client_order_code) then
    v_code := p_client_order_code;
  else
    insert into public.order_code_counters (day, last_seq)
    values (current_date, 1)
    on conflict (day) do update
      set last_seq = public.order_code_counters.last_seq + 1
    returning last_seq into v_seq;
    v_code := 'MF-' || to_char(current_date, 'YYYYMMDD') || '-'
              || lpad(v_seq::text, 4, '0');
    -- Client-reserved codes can collide with the counter; step forward.
    while exists (select 1 from public.orders o where o.order_code = v_code) loop
      update public.order_code_counters
         set last_seq = last_seq + 1
       where day = current_date
      returning last_seq into v_seq;
      v_code := 'MF-' || to_char(current_date, 'YYYYMMDD') || '-'
                || lpad(v_seq::text, 4, '0');
    end loop;
  end if;

  -- ---- insert order + items + payment ----
  begin
    insert into public.orders (
      order_code, customer_name, customer_phone, address_line, landmark,
      city, pincode, delivery_note, subtotal_paise, delivery_fee_paise,
      total_paise, payment_method, payment_status, order_status, source
    ) values (
      v_code, trim(p_customer_name), p_customer_phone, trim(p_address_line),
      nullif(trim(coalesce(p_landmark, '')), ''),
      nullif(trim(coalesce(p_city, '')), ''),
      p_pincode,
      nullif(trim(coalesce(p_delivery_note, '')), ''),
      v_subtotal, v_delivery, v_total,
      p_payment_method, v_pay_status, 'placed', 'app'
    )
    returning orders.id, orders.created_at into v_order_id, v_created;

    insert into public.order_items (
      order_id, product_id, variant_id, product_name_snapshot,
      pack_label_snapshot, unit_price_paise, quantity, line_total_paise
    )
    select v_order_id,
           (line ->> 'product_id')::uuid,
           (line ->> 'variant_id')::uuid,
           line ->> 'product_name',
           line ->> 'pack_label',
           (line ->> 'unit_price_paise')::int,
           (line ->> 'quantity')::int,
           (line ->> 'unit_price_paise')::int * (line ->> 'quantity')::int
      from jsonb_array_elements(v_lines) as line;

    insert into public.payments (order_id, method, amount_paise, status, utr)
    values (
      v_order_id, p_payment_method, v_total, v_pay_status,
      case when p_payment_method = 'upi' then trim(p_utr) else null end
    );
  exception
    when unique_violation then
      raise exception 'This UTR was already used for another order. '
                      'Please check the UTR or contact us on WhatsApp.';
  end;

  insert into public.order_status_history (order_id, old_status, new_status, note)
  values (v_order_id, null, 'placed', 'Order placed from app');

  return query select v_code, v_subtotal, v_delivery, v_total,
                      v_pay_status, 'placed'::text, v_created;
end;
$$;

-- ---------------------------------------------------------------------
-- RPC: get_order_status — guest lookup needs BOTH code and phone.
-- ---------------------------------------------------------------------
create or replace function public.get_order_status(
  p_order_code text,
  p_phone      text
)
returns table (
  order_code     text,
  order_status   text,
  payment_status text,
  total_paise    int,
  created_at     timestamptz
)
language sql
stable
security definer
set search_path = public
as $$
  select o.order_code, o.order_status, o.payment_status,
         o.total_paise, o.created_at
    from public.orders o
   where o.order_code = upper(trim(p_order_code))
     and o.customer_phone = trim(p_phone)
   limit 1;
$$;

-- ---------------------------------------------------------------------
-- RPC: submit_feedback
-- ---------------------------------------------------------------------
create or replace function public.submit_feedback(
  p_rating         int,
  p_category       text,
  p_message        text,
  p_order_code     text default null,
  p_customer_name  text default null,
  p_customer_phone text default null
)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare v_id uuid;
begin
  if p_category not in ('product_quality', 'delivery', 'payment',
                        'app_problem', 'report_issue', 'other') then
    raise exception 'Invalid feedback category';
  end if;
  if p_message is null
     or char_length(trim(p_message)) not between 5 and 2000 then
    raise exception 'Please write a few words (5-2000 characters)';
  end if;
  if p_rating is not null and (p_rating < 1 or p_rating > 5) then
    raise exception 'Rating must be between 1 and 5';
  end if;
  -- Empty/blank phone means "not provided", not an invalid number.
  p_customer_phone := nullif(trim(coalesce(p_customer_phone, '')), '');
  if p_customer_phone is not null
     and p_customer_phone !~ '^[6-9][0-9]{9}$' then
    raise exception 'Invalid phone number';
  end if;

  insert into public.feedback
    (order_code, customer_name, customer_phone, rating, category, message)
  values (
    nullif(upper(trim(coalesce(p_order_code, ''))), ''),
    nullif(trim(coalesce(p_customer_name, '')), ''),
    nullif(trim(coalesce(p_customer_phone, '')), ''),
    p_rating, p_category, trim(p_message)
  )
  returning id into v_id;
  return v_id;
end;
$$;

revoke all on function public.place_order(text, text, text, text, text,
  text, text, text, text, jsonb, text) from public;
revoke all on function public.get_order_status(text, text) from public;
revoke all on function public.submit_feedback(int, text, text, text,
  text, text) from public;
grant execute on function public.place_order(text, text, text, text, text,
  text, text, text, text, jsonb, text) to anon, authenticated;
grant execute on function public.get_order_status(text, text)
  to anon, authenticated;
grant execute on function public.submit_feedback(int, text, text, text,
  text, text) to anon, authenticated;

-- ---------------------------------------------------------------------
-- Seed: settings (edit values later in Table Editor -> app_settings)
-- ---------------------------------------------------------------------
insert into public.app_settings (key, value) values
  ('delivery_fee_paise',            '4900'::jsonb),
  ('free_delivery_threshold_paise', '99900'::jsonb),
  ('min_order_paise',               '0'::jsonb),
  ('whatsapp_number',               '"91XXXXXXXXXX"'::jsonb),
  ('upi_id',                        '"yourupi@bank"'::jsonb),
  ('support_timings',               '"Mon-Sat, 9 AM - 6 PM"'::jsonb),
  ('delivery_areas',                '"Home delivery - please confirm your area with us"'::jsonb),
  ('company_name',                  '"Mahidhara Farms"'::jsonb),
  ('company_email',                 '"mahidharafoods@gmail.com"'::jsonb),
  ('company_website',               '"mahidharafarms.com"'::jsonb)
on conflict (key) do nothing;

-- ---------------------------------------------------------------------
-- Seed: categories, products, variants (9 products)
-- Prices/MRPs/SKUs match mahidharafarms.com (checked 20 Dec 2026),
-- except Biyyam/rice (not sold on the website yet; placeholder
-- packs/prices to confirm with the client). Money is paise.
-- ---------------------------------------------------------------------
insert into public.categories (slug, name, sort_order) values
  ('oils',       'Oils',       1),
  ('combos',     'Combos',     2),
  ('pallilu',    'Pallilu',    3),
  ('karampodi',  'Karampodi',  4),
  ('rice',       'Rice',       5)
on conflict (slug) do nothing;

insert into public.products
  (category_id, slug, name, local_name, description, image_asset,
   usage_info, storage_info, sort_order)
select c.id, v.slug, v.name, v.local_name, v.description, v.image_asset,
       v.usage_info, v.storage_info, v.sort_order
from (values
  ('oils', 'groundnut_oil', 'Groundnut Oil', 'Palli Nune - Cold Pressed',
   'Cold-pressed groundnut oil for everyday cooking - curries, dosa, tadka and frying. Made by Mahidhara Farmers Producer Company, directly from farmers to your home.',
   'assets/images/groundnut_oil.jpg',
   'Daily cooking, deep frying, dosa and tadka.',
   'Store in a cool, dry place away from direct sunlight. Keep the cap closed after use.', 1),
  ('oils', 'safflower_oil', 'Safflower Oil', 'Cold Pressed & Fine Filtered',
   'Cold-pressed and fine-filtered safflower oil. Safflowers are sourced from Zaheerabad and pressed by our farmer group.',
   'assets/images/safflower_oil.jpg',
   'Daily cooking and tempering.',
   'Store in a cool, dry place away from direct sunlight. Keep the cap closed after use.', 2),
  ('oils', 'sesame_oil', 'Sesame Oil', 'Nuvvula Nune - Cold Pressed',
   'Cold-pressed and fine-filtered sesame (gingelly) oil with a deep, nutty aroma. Sesame is sourced from Prakasham District.',
   'assets/images/sesame_oil.jpg',
   'Pickles, karampodi mixing, tempering and drizzling.',
   'Store in a cool, dry place away from direct sunlight. Keep the cap closed after use.', 3),
  ('oils', 'sunflower_oil', 'Sunflower Oil', 'Cold Pressed & Fine Filtered',
   'Cold-pressed and fine-filtered sunflower oil for light, everyday cooking. Sunflower is sourced from Zahirabad.',
   'assets/images/sunflower_oil.jpg',
   'Daily cooking, sauteing and tempering.',
   'Store in a cool, dry place away from direct sunlight. Keep the cap closed after use.', 4),
  ('combos', 'oils_combo', 'Oils Combo', 'Groundnut + Sunflower + Safflower',
   'Three cold-pressed oils together: Groundnut Oil 1 L, Sunflower Oil 1 L and Safflower Oil 1 L.',
   'assets/images/oils_combo.jpg',
   'Rotate oils for different dishes through the week.',
   'Store bottles in a cool, dry place away from direct sunlight. Keep caps closed after use.', 5),
  ('combos', 'oils_combo_2', 'Oils Combo 2', 'Groundnut + Sesame + Safflower',
   'Three cold-pressed oils together: Groundnut Oil 1 L, Sesame Oil 1 L and Safflower Oil 1 L.',
   'assets/images/oils_combo_2.jpg',
   'Sesame for pickles and podis, the others for daily cooking.',
   'Store bottles in a cool, dry place away from direct sunlight. Keep caps closed after use.', 6),
  ('pallilu', 'pallilu', 'Pallilu', 'Raw Peanuts',
   'Raw peanuts (pallilu) sourced from Nagarkurnool, for roasting, snacks, chutneys and cooking.',
   'assets/images/pallilu.jpg',
   'Roasted snacks, peanut chutney, sundal and cooking.',
   'Store in an airtight container in a cool, dry place.', 7),
  ('karampodi', 'karampodi', 'Karampodi', 'Chilli Powder',
   'Ground dried red chillies - spicy karampodi to mix with hot rice and a spoon of oil or ghee, or to sprinkle over idli and dosa.',
   'assets/images/karampodi.jpg',
   'Mix with hot rice and oil/ghee; sprinkle on idli and dosa.',
   'Store in an airtight container away from moisture. Always use a dry spoon.', 8),
  ('rice', 'biyyam_rice', 'Biyyam', 'Rice - price to confirm',
   'Rice (biyyam) for everyday meals. Pack sizes and prices to be confirmed with the company.',
   'assets/images/biyyam_rice.png',
   'Daily rice meals, pongal and rice-based dishes.',
   'Store in a dry, airtight container away from moisture and direct sunlight.', 9)
) as v(category_slug, slug, name, local_name, description, image_asset,
       usage_info, storage_info, sort_order)
join public.categories c on c.slug = v.category_slug
on conflict (slug) do nothing;

insert into public.product_variants
  (product_id, pack_label, pack_value, pack_unit, price_paise, mrp_paise,
   sku, sort_order)
select p.id, v.pack_label, v.pack_value, v.pack_unit, v.price_paise,
       v.mrp_paise, v.sku, v.sort_order
from (values
  ('groundnut_oil', '1 L',     1,  'l',  40000,  52000,  'GNUT-CPRESS-1L',    1),
  ('groundnut_oil', '5 L',     5,  'l',  195000, 253500, 'GNUT-CPRESS-5L',    2),
  ('safflower_oil', '1 L',     1,  'l',  53000,  68000,  'SAFF-CPRESS-1L',    1),
  ('safflower_oil', '5 L',     5,  'l',  260000, 335000, 'SAFF-CPRESS-5L',    2),
  ('sesame_oil',    '1 L',     1,  'l',  58000,  75000,  'SESM-CPRESS-1L',    1),
  ('sunflower_oil', '1 L',     1,  'l',  50000,  65000,  'SUNFLWR-CPRESS-1L', 1),
  ('oils_combo',    '3 × 1 L', 3,  'l',  143000, 186000, 'OIL-COMBO-1',       1),
  ('oils_combo_2',  '3 × 1 L', 3,  'l',  154000, 200200, 'OIL-COMBO-2',       1),
  ('pallilu',       '1 kg',    1,  'kg', 19000,  25000,  'PNUT-1KG',          1),
  ('karampodi',     '500 g',   500,'g',  22500,  29500,  'RCHILLI-PWDR-500GM',1),
  ('biyyam_rice',   '5 kg',    5,  'kg', 34000,  null,   'MF-BIY-5KG',        1),
  ('biyyam_rice',   '10 kg',   10, 'kg', 65000,  null,   'MF-BIY-10KG',       2),
  ('biyyam_rice',   '25 kg',   25, 'kg', 159900, null,   'MF-BIY-25KG',       3)
) as v(product_slug, pack_label, pack_value, pack_unit, price_paise,
       mrp_paise, sku, sort_order)
join public.products p on p.slug = v.product_slug
on conflict (sku) do nothing;

-- =====================================================================
-- Done. Next steps (see docs/SUPABASE_SETUP.md):
-- 1. Authentication -> Users -> Add user (company admin email+password)
-- 2. Insert that user into public.admin_users (SQL snippet in the doc)
-- 3. Project Settings -> API: copy Project URL + publishable/anon key
--    into lib/config/app_config.dart (NEVER the service_role key)
-- 4. Update whatsapp_number + upi_id in app_settings
-- =====================================================================
--
-- VERIFICATION (optional): copy the block below into a new SQL query
-- and Run — every table with its row count. Right after first setup
-- you should see: categories 5, products 9, product_variants 13,
-- app_settings 10, and 0 for the order/feedback tables.
--
--   select 'categories' as table_name, count(*) as rows from public.categories
--   union all select 'products', count(*) from public.products
--   union all select 'product_variants', count(*) from public.product_variants
--   union all select 'app_settings', count(*) from public.app_settings
--   union all select 'admin_users', count(*) from public.admin_users
--   union all select 'orders', count(*) from public.orders
--   union all select 'order_items', count(*) from public.order_items
--   union all select 'payments', count(*) from public.payments
--   union all select 'order_status_history', count(*) from public.order_status_history
--   union all select 'feedback', count(*) from public.feedback
--   union all select 'order_code_counters', count(*) from public.order_code_counters
--   order by table_name;
-- =====================================================================
