-- Mahidhara Farms FINAL migration (31 Dec 2026)
-- ONE file: Migration 007 pack sizes + Migration 008 COMPLETE
-- (payment screenshot, quote locking, manual phone orders).
-- Run ONCE in Supabase SQL Editor. Click "Run without RLS",
-- then if warning popup comes, click "Run query". Safe to re-run.

-- ===== Migration 007: pack sizes =====
-- Mahidhara Farms migration 007: confirmed pack sizes and descriptions
-- From Varun Anna's product images/text on 30 Dec 2026:
-- coriander powder is 200 g, wheat flour is 1 kg.
-- Run without RLS. Safe to re-run.

update public.product_variants
set pack_label = '200 g', pack_value = 200, pack_unit = 'g'
where sku = 'CORIANDER-PWDR-PACK';

update public.product_variants
set pack_label = '1 kg', pack_value = 1, pack_unit = 'kg'
where sku = 'WHEAT-FLOUR-PACK';

update public.products
set description = 'A traditional Indian sambar powder made of dry chilli, toor dal, chana dal, daniya, hing, rice, fenugreek, cumin, pepper, curry leaves, turmeric and salt.'
where slug = 'sambar_powder';

update public.products
set description = 'Coriander seeds procured from the Zahirabad area and processed in our traditional way. The dried seeds are roasted until brownish and ground into a fine powder.'
where slug = 'coriander_powder';

select slug, name from public.products order by sort_order;


-- Mahidhara Farms migration 008 COMPLETE (31 Dec 2026)
-- ONE file only: payment screenshot upload (F1) + quote price locking (M3)
-- + quote rate limit + catalogue audit + manual phone orders (Ops).
-- Run ONCE in Supabase SQL Editor, click "Run without RLS". Safe to re-run.
-- Do NOT run any separate 009 file; it is included here.

-- Mahidhara Farms migration 008 (31 Dec 2026, Claude v2.9.0 review)
-- F1 payment screenshot upload + M3 quote price locking + quote rate limit
-- + catalogue audit trigger (M2 stopgap). Run without RLS. Safe to re-run.

alter table public.payments add column if not exists proof_path text;
alter table public.orders add column if not exists needs_review boolean not null default false;

-- Private bucket for UPI payment screenshots. Never public.
insert into storage.buckets (id, name, public)
values ('payment-proofs', 'payment-proofs', false)
on conflict (id) do update set public = false;

-- Anon may INSERT only under a quote id that exists (issued by quote_order),
-- never read/update/delete. Staff/admin may read (signed URLs).
drop policy if exists payment_proofs_anon_insert on storage.objects;
create policy payment_proofs_anon_insert on storage.objects
  for insert to anon, authenticated
  with check (
    bucket_id = 'payment-proofs'
    and exists (
      select 1 from public.order_quotes q
      where q.id::text = (storage.foldername(name))[1]
        and q.used_at is null
        and q.expires_at > now() - interval '1 day'
    )
  );
drop policy if exists payment_proofs_staff_read on storage.objects;
create policy payment_proofs_staff_read on storage.objects
  for select to authenticated
  using (bucket_id = 'payment-proofs' and public.is_staff_or_admin());

-- quote_order: store PRICED lines, rate limit, stale cleanup.
create or replace function public.quote_order(p_items jsonb, p_payment_method text)
returns table (quote_id uuid, order_code text, subtotal_paise int,
  delivery_fee_paise int, total_paise int, upi_id text,
  operations_whatsapp_number text, expires_at timestamptz)
language plpgsql security definer set search_path = public as $$
declare v_item jsonb; v_variant record; v_qty int; v_subtotal int := 0;
  v_fee int; v_free int; v_min int; v_delivery int; v_code text; v_seq int;
  v_day date := (now() at time zone 'Asia/Kolkata')::date; v_id uuid; v_exp timestamptz;
  v_priced jsonb := '[]'::jsonb;
begin
  if p_payment_method not in ('upi','cod') then raise exception 'INVALID_PAYMENT_METHOD'; end if;
  if p_items is null or jsonb_typeof(p_items) <> 'array'
     or jsonb_array_length(p_items) = 0 or jsonb_array_length(p_items) > 50
  then raise exception 'CART_EMPTY'; end if;
  -- Abuse guard: blanket cap + purge stale unused quotes.
  delete from public.order_quotes
   where used_at is null and created_at < now() - interval '1 day';
  if (select count(*) from public.order_quotes
       where created_at > now() - interval '1 minute') >= 60
  then raise exception 'RATE_LIMITED'; end if;
  for v_item in select * from jsonb_array_elements(p_items) loop
    begin v_qty := coalesce((v_item ->> 'quantity')::int, 0);
    exception when others then raise exception 'INVALID_QUANTITY'; end;
    if v_qty < 1 or v_qty > 99 then raise exception 'INVALID_QUANTITY'; end if;
    select pv.id as variant_id, pv.pack_label, pv.price_paise,
           p.id as product_id, p.name as product_name, p.slug
      into v_variant
      from public.product_variants pv
      join public.products p on p.id = pv.product_id
      join public.categories c on c.id = p.category_id
     where pv.is_active and p.is_active and c.is_active
       and p.slug = v_item ->> 'product_slug'
       and pv.pack_label = v_item ->> 'pack_label' limit 1;
    if not found then raise exception 'ITEM_UNAVAILABLE'; end if;
    v_subtotal := v_subtotal + v_variant.price_paise * v_qty;
    v_priced := v_priced || jsonb_build_object(
      'product_slug', v_variant.slug,
      'product_id', v_variant.product_id,
      'variant_id', v_variant.variant_id,
      'product_name', v_variant.product_name,
      'pack_label', v_variant.pack_label,
      'unit_price_paise', v_variant.price_paise,
      'quantity', v_qty);
  end loop;
  select coalesce((value #>> '{}')::int,4900) into v_fee from public.app_settings where key='delivery_fee_paise';
  select coalesce((value #>> '{}')::int,99900) into v_free from public.app_settings where key='free_delivery_threshold_paise';
  select coalesce((value #>> '{}')::int,0) into v_min from public.app_settings where key='min_order_paise';
  v_fee:=coalesce(v_fee,4900); v_free:=coalesce(v_free,99900); v_min:=coalesce(v_min,0);
  if v_subtotal < v_min then raise exception 'MINIMUM_NOT_REACHED'; end if;
  v_delivery := case when v_subtotal >= v_free then 0 else v_fee end;
  insert into public.order_code_counters (day,last_seq) values (v_day,1)
    on conflict (day) do update set last_seq = public.order_code_counters.last_seq + 1
    returning last_seq into v_seq;
  v_code := 'MF-' || to_char(v_day,'YYYYMMDD') || '-' || lpad(v_seq::text,4,'0')
            || '-' || upper(substr(md5(random()::text),1,4));
  insert into public.order_quotes (order_code,items,subtotal_paise,delivery_fee_paise,total_paise,payment_method)
  values (v_code,v_priced,v_subtotal,v_delivery,v_subtotal+v_delivery,p_payment_method)
  returning id, order_quotes.expires_at into v_id, v_exp;
  return query select v_id, v_code, v_subtotal, v_delivery, v_subtotal+v_delivery,
    (select value #>> '{}' from public.app_settings where key='upi_id'),
    (select value #>> '{}' from public.app_settings where key='operations_whatsapp_number'),
    v_exp;
end; $$;

-- place_order_v2: proof path, method match, expiry, priced lines only.
drop function if exists public.place_order_v2(uuid,text,text,text,text,text,text,text,text,jsonb,uuid);
create or replace function public.place_order_v2(
  p_request_id uuid, p_customer_name text, p_customer_phone text,
  p_address_line text, p_landmark text, p_pincode text,
  p_delivery_note text, p_payment_method text, p_utr text default null,
  p_items jsonb default null, p_quote_id uuid default null,
  p_payment_proof_path text default null)
returns table (order_code text, subtotal_paise int, delivery_fee_paise int,
  total_paise int, payment_status text, order_status text, created_at timestamptz)
language plpgsql security definer set search_path = public as $$
declare q record; v_existing record; v_needs_review boolean := false;
begin
  if p_request_id is null then raise exception 'REQUEST_ID_REQUIRED'; end if;
  select o.order_code,o.subtotal_paise,o.delivery_fee_paise,o.total_paise,
         o.payment_status,o.order_status,o.created_at into v_existing
    from public.orders o where o.client_request_id = p_request_id;
  if found then return query select v_existing.order_code,v_existing.subtotal_paise,
    v_existing.delivery_fee_paise,v_existing.total_paise,v_existing.payment_status,
    v_existing.order_status,v_existing.created_at; return; end if;
  if char_length(coalesce(p_customer_name,'')) > 100
     or char_length(coalesce(p_address_line,'')) > 500
     or char_length(coalesce(p_delivery_note,'')) > 500
  then raise exception 'FIELD_TOO_LONG'; end if;
  if p_quote_id is not null then
    select * into q from public.order_quotes where id = p_quote_id;
    if not found then raise exception 'QUOTE_NOT_FOUND'; end if;
    if q.used_at is not null then raise exception 'QUOTE_ALREADY_USED'; end if;
    if q.payment_method <> p_payment_method then
      raise exception 'PAYMENT_METHOD_MISMATCH'; end if;
    if q.expires_at < now() then
      if p_payment_method = 'cod' then raise exception 'QUOTE_EXPIRED'; end if;
      -- Paid UPI past expiry: accept only with proof/UTR, flag review.
      if coalesce(trim(p_utr),'') = ''
         and coalesce(trim(p_payment_proof_path),'') = ''
      then raise exception 'QUOTE_EXPIRED'; end if;
      v_needs_review := true;
    end if;
    p_items := q.items;
  else
    select * into q from public.quote_order(p_items, p_payment_method)
      as t(quote_id,order_code,subtotal_paise,delivery_fee_paise,total_paise,upi_id,ops,expires_at);
    p_quote_id := q.quote_id;
    select * into q from public.order_quotes where id = p_quote_id;
  end if;
  declare v_order_id uuid; v_created timestamptz; v_pay text; v_item jsonb;
  begin
    if p_customer_name is null or char_length(trim(p_customer_name)) < 2 then raise exception 'INVALID_NAME'; end if;
    if p_customer_phone is null or p_customer_phone !~ '^[6-9][0-9]{9}$' then raise exception 'INVALID_PHONE'; end if;
    if p_address_line is null or char_length(trim(p_address_line)) < 10 then raise exception 'INVALID_ADDRESS'; end if;
    if p_pincode is null or p_pincode !~ '^[1-9][0-9]{5}$' then raise exception 'INVALID_PINCODE'; end if;
    if (select count(*) from public.orders o where o.customer_phone=p_customer_phone
          and o.created_at > now() - interval '1 hour') >= 5
    then raise exception 'RATE_LIMITED'; end if;
    p_utr := nullif(upper(trim(coalesce(p_utr,''))),'');
    if p_utr is not null and p_utr !~ '^[A-Z0-9]{8,24}$' then raise exception 'INVALID_UTR'; end if;
    v_pay := case when p_payment_method='upi' then 'pending_verification' else 'cod_pending' end;
    insert into public.orders (order_code,client_request_id,customer_name,customer_phone,
      address_line,landmark,pincode,delivery_note,subtotal_paise,delivery_fee_paise,
      total_paise,payment_method,payment_status,order_status,source,needs_review)
    values (q.order_code,p_request_id,trim(p_customer_name),p_customer_phone,
      trim(p_address_line),nullif(trim(coalesce(p_landmark,'')),''),
      p_pincode,nullif(trim(coalesce(p_delivery_note,'')),''),
      q.subtotal_paise,q.delivery_fee_paise,q.total_paise,
      p_payment_method,v_pay,'placed','app',v_needs_review)
    on conflict (client_request_id) where client_request_id is not null do nothing
    returning orders.id, orders.created_at into v_order_id, v_created;
    if v_order_id is null then
      return query select o.order_code,o.subtotal_paise,o.delivery_fee_paise,o.total_paise,
        o.payment_status,o.order_status,o.created_at from public.orders o
        where o.client_request_id = p_request_id; return;
    end if;
    -- Insert from PRICED lines stored at quote time. Never re-price.
    for v_item in select * from jsonb_array_elements(q.items) loop
      if (v_item ->> 'unit_price_paise') is null then
        raise exception 'ITEM_UNAVAILABLE'; end if;
      insert into public.order_items (order_id,product_id,variant_id,product_name_snapshot,
        pack_label_snapshot,unit_price_paise,quantity,line_total_paise)
      values (v_order_id,
        nullif(v_item->>'product_id','')::uuid,
        nullif(v_item->>'variant_id','')::uuid,
        v_item->>'product_name',
        v_item->>'pack_label',
        (v_item->>'unit_price_paise')::int,
        (v_item->>'quantity')::int,
        (v_item->>'unit_price_paise')::int * (v_item->>'quantity')::int);
    end loop;
    insert into public.payments (order_id,method,amount_paise,status,utr,proof_path)
    values (v_order_id,p_payment_method,q.total_paise,v_pay,
      case when p_payment_method='upi' then p_utr else null end,
      case when p_payment_method='upi'
           then nullif(trim(coalesce(p_payment_proof_path,'')),'') else null end);
    insert into public.order_status_history (order_id,old_status,new_status,note)
    values (v_order_id,null,'placed',
      case when v_needs_review then 'Order placed from app (quote expired, needs review)'
           else 'Order placed from app' end);
    update public.order_quotes set used_at=now() where id=q.id;
    return query select q.order_code,q.subtotal_paise,q.delivery_fee_paise,q.total_paise,
      v_pay,'placed'::text,v_created;
  exception when unique_violation then
    if sqlerrm like '%utr%' or sqlerrm like '%payments%' then raise exception 'UTR_ALREADY_USED'; end if;
    raise;
  end;
end; $$;

revoke all on function public.quote_order(jsonb,text) from public;
revoke all on function public.place_order_v2(uuid,text,text,text,text,text,text,text,text,jsonb,uuid,text) from public;
grant execute on function public.quote_order(jsonb,text) to anon, authenticated;
grant execute on function public.place_order_v2(uuid,text,text,text,text,text,text,text,text,jsonb,uuid,text) to anon, authenticated;

-- M2 stopgap: audit every catalogue/settings change.
create or replace function public.audit_catalogue_change()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  insert into public.audit_log(actor,action,entity,entity_id,before,after)
  values (auth.uid(), lower(tg_op), tg_table_name,
          coalesce((to_jsonb(new)->>'id'), (to_jsonb(old)->>'id'),
                   (to_jsonb(new)->>'key'), (to_jsonb(old)->>'key')),
          case when tg_op in ('UPDATE','DELETE') then to_jsonb(old) end,
          case when tg_op in ('INSERT','UPDATE') then to_jsonb(new) end);
  return coalesce(new, old);
end; $$;
drop trigger if exists audit_products on public.products;
create trigger audit_products after insert or update or delete on public.products
  for each row execute function public.audit_catalogue_change();
drop trigger if exists audit_variants on public.product_variants;
create trigger audit_variants after insert or update or delete on public.product_variants
  for each row execute function public.audit_catalogue_change();
drop trigger if exists audit_settings on public.app_settings;
create trigger audit_settings after insert or update or delete on public.app_settings
  for each row execute function public.audit_catalogue_change();


-- ===== Manual phone orders (included) =====
create or replace function public.ops_create_manual_order(
  p_customer_name text, p_customer_phone text, p_address_line text,
  p_landmark text, p_pincode text, p_note text,
  p_payment_choice text, p_items jsonb)
returns table (order_code text, total_paise int, order_status text,
  payment_status text)
language plpgsql security definer set search_path = public as $$
declare
  v_item jsonb; v_variant record; v_qty int; v_subtotal int := 0;
  v_code text; v_seq int; v_order_id uuid;
  v_day date := (now() at time zone 'Asia/Kolkata')::date;
  v_method text; v_pay text; v_status text;
begin
  if not public.is_staff_or_admin() then raise exception 'NOT_AUTHORISED'; end if;
  if p_payment_choice not in ('upi_paid','cod','cash_collected')
    then raise exception 'INVALID_PAYMENT'; end if;
  if p_customer_name is null or char_length(trim(p_customer_name)) < 2
    then raise exception 'INVALID_NAME'; end if;
  if p_customer_phone is null or p_customer_phone !~ '^[6-9][0-9]{9}$'
    then raise exception 'INVALID_PHONE'; end if;
  if p_address_line is null or char_length(trim(p_address_line)) < 10
    then raise exception 'INVALID_ADDRESS'; end if;
  if p_pincode is null or p_pincode !~ '^[1-9][0-9]{5}$'
    then raise exception 'INVALID_PINCODE'; end if;
  if p_items is null or jsonb_typeof(p_items) <> 'array'
     or jsonb_array_length(p_items) = 0
    then raise exception 'CART_EMPTY'; end if;

  -- Price every line from the database. Staff never types a price.
  for v_item in select * from jsonb_array_elements(p_items) loop
    begin v_qty := coalesce((v_item ->> 'quantity')::int, 0);
    exception when others then raise exception 'INVALID_QUANTITY'; end;
    if v_qty < 1 or v_qty > 99 then raise exception 'INVALID_QUANTITY'; end if;
    select pv.price_paise into v_variant
      from public.product_variants pv
      join public.products p on p.id = pv.product_id
     where pv.is_active and p.is_active
       and p.slug <> 'biyyam_rice'
       and p.slug = v_item ->> 'product_slug'
       and pv.pack_label = v_item ->> 'pack_label' limit 1;
    if not found then raise exception 'ITEM_UNAVAILABLE'; end if;
    v_subtotal := v_subtotal + v_variant.price_paise * v_qty;
  end loop;

  v_method := case when p_payment_choice = 'upi_paid' then 'upi' else 'cod' end;
  v_pay := case p_payment_choice
             when 'upi_paid' then 'verified'
             when 'cash_collected' then 'collected'
             else 'cod_pending' end;
  v_status := case when p_payment_choice = 'cod' then 'placed' else 'confirmed' end;

  insert into public.order_code_counters (day,last_seq) values (v_day,1)
    on conflict (day) do update set last_seq = public.order_code_counters.last_seq + 1
    returning last_seq into v_seq;
  v_code := 'MF-' || to_char(v_day,'YYYYMMDD') || '-' || lpad(v_seq::text,4,'0')
            || '-' || upper(substr(md5(random()::text),1,4));

  insert into public.orders (order_code,customer_name,customer_phone,
    address_line,landmark,pincode,delivery_note,subtotal_paise,
    delivery_fee_paise,total_paise,payment_method,payment_status,
    order_status,source)
  values (v_code,trim(p_customer_name),p_customer_phone,
    trim(p_address_line),nullif(trim(coalesce(p_landmark,'')),''),
    p_pincode,nullif(trim(coalesce(p_note,'')),''),
    v_subtotal,0,v_subtotal,v_method,v_pay,v_status,'manual_phone')
  returning id into v_order_id;

  for v_item in select * from jsonb_array_elements(p_items) loop
    select pv.id as variant_id, pv.pack_label, pv.price_paise,
           p.id as product_id, p.name as product_name
      into v_variant
      from public.product_variants pv
      join public.products p on p.id = pv.product_id
     where p.slug = v_item ->> 'product_slug'
       and pv.pack_label = v_item ->> 'pack_label' limit 1;
    insert into public.order_items (order_id,product_id,variant_id,
      product_name_snapshot,pack_label_snapshot,unit_price_paise,
      quantity,line_total_paise)
    values (v_order_id,v_variant.product_id,v_variant.variant_id,
      v_variant.product_name,v_variant.pack_label,v_variant.price_paise,
      (v_item->>'quantity')::int,
      v_variant.price_paise * (v_item->>'quantity')::int);
  end loop;

  insert into public.payments (order_id,method,amount_paise,status,note,verified_by,verified_at)
  values (v_order_id,v_method,v_subtotal,v_pay,
    'Manual phone order. Payment: ' || p_payment_choice ||
      case when coalesce(trim(p_note),'') <> '' then '. ' || trim(p_note) else '' end,
    case when v_pay in ('verified','collected') then auth.uid() end,
    case when v_pay in ('verified','collected') then now() end);

  insert into public.order_status_history (order_id,old_status,new_status,changed_by,note)
  values (v_order_id,null,v_status,auth.uid(),
    'Manual phone order added by operations. Payment: ' || p_payment_choice);

  insert into public.audit_log(actor,action,entity,entity_id,after)
  values (auth.uid(),'manual_order_created','orders',v_order_id::text,
    jsonb_build_object('order_code',v_code,'payment_choice',p_payment_choice,
      'total_paise',v_subtotal,'customer_phone',p_customer_phone));

  return query select v_code, v_subtotal, v_status, v_pay;
end; $$;

revoke all on function public.ops_create_manual_order(text,text,text,text,text,text,text,jsonb) from public;
grant execute on function public.ops_create_manual_order(text,text,text,text,text,text,text,jsonb) to authenticated;

select 'migration 009 ok' as result;
