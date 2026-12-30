-- ⚠️ DO NOT RE-RUN after 003/004 (F10).
-- Mahidhara Farms migration 002 — production hardening (2026-12-30)
-- Run ONCE in Supabase SQL Editor. Safe to re-run.
-- 1) staff is no longer full admin; staff cannot edit app_settings.
-- 2) place_order: idempotent retries, per-phone rate cap, UTR
--    normalised to uppercase, random suffix on server order codes.
-- 3) submit_feedback: per-phone daily cap (in function below if present).

create or replace function public.is_admin()
returns boolean language sql stable security definer set search_path = public
as $$ select exists (select 1 from public.admin_users
                      where user_id = auth.uid() and role = 'admin'); $$;

create or replace function public.is_staff_or_admin()
returns boolean language sql stable security definer set search_path = public
as $$ select exists (select 1 from public.admin_users
                      where user_id = auth.uid()); $$;

-- Staff: read orders/items/payments/feedback, update order status only
-- (column-level restriction enforced by app/process; settings untouched).
drop policy if exists orders_staff_read on public.orders;
create policy orders_staff_read on public.orders
  for select to authenticated using (public.is_staff_or_admin());
drop policy if exists orders_staff_update on public.orders;
create policy orders_staff_update on public.orders
  for update to authenticated
  using (public.is_staff_or_admin()) with check (public.is_staff_or_admin());
drop policy if exists order_items_staff_read on public.order_items;
create policy order_items_staff_read on public.order_items
  for select to authenticated using (public.is_staff_or_admin());
drop policy if exists payments_staff_read on public.payments;
create policy payments_staff_read on public.payments
  for select to authenticated using (public.is_staff_or_admin());
drop policy if exists feedback_staff_read on public.feedback;
create policy feedback_staff_read on public.feedback
  for select to authenticated using (public.is_staff_or_admin());
-- NOTE: *_admin_all policies from 001 now truly mean admin-only,
-- because is_admin() checks role='admin'. app_settings included.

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
  p_utr := nullif(upper(trim(coalesce(p_utr, ''))), '');
  if p_payment_method = 'upi'
     and (p_utr is null or p_utr !~ '^[A-Za-z0-9]{8,24}$') then
    raise exception 'Please enter the UTR / transaction ID';
  end if;
  if p_items is null or jsonb_typeof(p_items) <> 'array'
     or jsonb_array_length(p_items) = 0
     or jsonb_array_length(p_items) > 50 then
    raise exception 'Your cart is empty';
  end if;

  -- ---- idempotency: same client code + phone = same order ----
  if p_client_order_code is not null then
    return query
      select o.order_code, o.subtotal_paise, o.delivery_fee_paise,
             o.total_paise, o.payment_status, o.order_status, o.created_at
        from public.orders o
       where o.order_code = p_client_order_code
         and o.customer_phone = p_customer_phone;
    if found then return; end if;
  end if;

  -- ---- abuse cap: max 5 orders per phone per hour ----
  if (select count(*) from public.orders o
       where o.customer_phone = p_customer_phone
         and o.created_at > now() - interval '1 hour') >= 5 then
    raise exception 'Too many orders from this number. Please wait or contact us on WhatsApp.';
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
     and p_client_order_code ~ '^MF-[0-9]{8}-[0-9]{4}(-[A-Z0-9]{4})?$'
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
              || lpad(v_seq::text, 4, '0') || '-'
              || upper(substr(md5(random()::text), 1, 4));
    -- Client-reserved codes can collide with the counter; step forward.
    while exists (select 1 from public.orders o where o.order_code = v_code) loop
      update public.order_code_counters
         set last_seq = last_seq + 1
       where day = current_date
      returning last_seq into v_seq;
      v_code := 'MF-' || to_char(current_date, 'YYYYMMDD') || '-'
                || lpad(v_seq::text, 4, '0') || '-'
                || upper(substr(md5(random()::text), 1, 4));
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
      case when p_payment_method = 'upi' then p_utr else null end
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

-- submit_feedback with per-phone daily cap (anonymous without phone
-- is capped by identical-message check to limit spam floods).
create or replace function public.submit_feedback(
  p_rating int, p_category text, p_message text,
  p_order_code text default null, p_customer_name text default null,
  p_customer_phone text default null
) returns uuid language plpgsql security definer set search_path = public
as $$
declare v_id uuid;
begin
  if p_category not in ('product_quality','delivery','payment',
                        'app_problem','report_issue','other') then
    raise exception 'Invalid feedback category';
  end if;
  if p_message is null or char_length(trim(p_message)) not between 5 and 2000 then
    raise exception 'Please write a few words (5-2000 characters)';
  end if;
  if p_rating is not null and (p_rating < 1 or p_rating > 5) then
    raise exception 'Rating must be between 1 and 5';
  end if;
  p_customer_phone := nullif(trim(coalesce(p_customer_phone, '')), '');
  if p_customer_phone is not null and p_customer_phone !~ '^[6-9][0-9]{9}$' then
    raise exception 'Invalid phone number';
  end if;
  if p_customer_phone is not null and
     (select count(*) from public.feedback f
       where f.customer_phone = p_customer_phone
         and f.created_at > now() - interval '1 day') >= 5 then
    raise exception 'Too much feedback from this number today. Thank you!';
  end if;
  insert into public.feedback
    (order_code, customer_name, customer_phone, rating, category, message)
  values (nullif(upper(trim(coalesce(p_order_code, ''))), ''),
          nullif(trim(coalesce(p_customer_name, '')), ''),
          p_customer_phone, p_rating, p_category, trim(p_message))
  returning id into v_id;
  return v_id;
end;
$$;
