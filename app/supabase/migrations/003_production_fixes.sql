-- Mahidhara Farms migration 003 — Claude gap-review fixes (2026-12-30)
-- Run ONCE in Supabase SQL Editor after 002. Safe to re-run.
-- NEVER re-run 001 after this: it would undo 002/003 (see B5).

-- B1: true idempotency key (not the human order code)
alter table public.orders add column if not exists client_request_id uuid;
create unique index if not exists orders_client_request_id_key
  on public.orders (client_request_id) where client_request_id is not null;

-- B6: default role staff; staff cannot directly update orders
alter table public.admin_users alter column role set default 'staff';
drop policy if exists orders_staff_update on public.orders;
revoke delete on public.orders, public.order_items, public.payments,
  public.order_status_history from authenticated;

-- S7: settings privacy + operations number
alter table public.app_settings add column if not exists is_public boolean not null default false;
update public.app_settings set is_public = true
 where key in ('delivery_fee_paise','free_delivery_threshold_paise',
   'min_order_paise','whatsapp_number','upi_id','support_timings',
   'delivery_areas','company_name','company_email','company_website');
insert into public.app_settings (key, value, is_public)
values ('operations_whatsapp_number', '"91XXXXXXXXXX"'::jsonb, true)
on conflict (key) do nothing;
drop policy if exists settings_public_read on public.app_settings;
create policy settings_public_read on public.app_settings
  for select to anon, authenticated using (is_public);

-- S8: audit + refunds
create table if not exists public.audit_log (
  id uuid primary key default gen_random_uuid(),
  actor uuid, action text not null, entity text, entity_id text,
  before jsonb, after jsonb, at timestamptz not null default now());
alter table public.audit_log enable row level security;
drop policy if exists audit_admin_read on public.audit_log;
create policy audit_admin_read on public.audit_log
  for select to authenticated using (public.is_admin());
create table if not exists public.refunds (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references public.orders(id),
  amount_paise int not null check (amount_paise > 0),
  reference text, actor uuid, created_at timestamptz not null default now());
alter table public.refunds enable row level security;
drop policy if exists refunds_staff_read on public.refunds;
create policy refunds_staff_read on public.refunds
  for select to authenticated using (public.is_staff_or_admin());

-- B2/B4: server quotes honoured 30 minutes
create table if not exists public.order_quotes (
  id uuid primary key default gen_random_uuid(),
  order_code text not null unique,
  items jsonb not null, subtotal_paise int not null,
  delivery_fee_paise int not null, total_paise int not null,
  payment_method text not null check (payment_method in ('upi','cod')),
  expires_at timestamptz not null default now() + interval '30 minutes',
  used_at timestamptz, created_at timestamptz not null default now());
alter table public.order_quotes enable row level security;
-- no direct anon/authenticated access; RPCs only (security definer)

create or replace function public.quote_order(p_items jsonb, p_payment_method text)
returns table (quote_id uuid, order_code text, subtotal_paise int,
  delivery_fee_paise int, total_paise int, upi_id text,
  operations_whatsapp_number text, expires_at timestamptz)
language plpgsql security definer set search_path = public as $$
declare v_item jsonb; v_variant record; v_qty int; v_subtotal int := 0;
  v_fee int; v_free int; v_min int; v_delivery int; v_code text; v_seq int;
  v_day date := (now() at time zone 'Asia/Kolkata')::date; v_id uuid; v_exp timestamptz;
begin
  if p_payment_method not in ('upi','cod') then raise exception 'INVALID_PAYMENT_METHOD'; end if;
  if p_items is null or jsonb_typeof(p_items) <> 'array'
     or jsonb_array_length(p_items) = 0 or jsonb_array_length(p_items) > 50
  then raise exception 'CART_EMPTY'; end if;
  for v_item in select * from jsonb_array_elements(p_items) loop
    begin v_qty := coalesce((v_item ->> 'quantity')::int, 0);
    exception when others then raise exception 'INVALID_QUANTITY'; end;
    if v_qty < 1 or v_qty > 99 then raise exception 'INVALID_QUANTITY'; end if;
    select pv.price_paise into v_variant
      from public.product_variants pv
      join public.products p on p.id = pv.product_id
      join public.categories c on c.id = p.category_id
     where pv.is_active and p.is_active and c.is_active
       and p.slug = v_item ->> 'product_slug'
       and pv.pack_label = v_item ->> 'pack_label' limit 1;
    if not found then raise exception 'ITEM_UNAVAILABLE'; end if;
    v_subtotal := v_subtotal + v_variant.price_paise * v_qty;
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
  values (v_code,p_items,v_subtotal,v_delivery,v_subtotal+v_delivery,p_payment_method)
  returning id, order_quotes.expires_at into v_id, v_exp;
  return query select v_id, v_code, v_subtotal, v_delivery, v_subtotal+v_delivery,
    (select value #>> '{}' from public.app_settings where key='upi_id'),
    (select value #>> '{}' from public.app_settings where key='operations_whatsapp_number'),
    v_exp;
end; $$;

-- place_order_v2: request-id idempotency, optional UTR, quote support,
-- IST codes, length limits, stable error codes.
create or replace function public.place_order_v2(
  p_request_id uuid, p_customer_name text, p_customer_phone text,
  p_address_line text, p_landmark text, p_pincode text,
  p_delivery_note text, p_payment_method text, p_utr text default null,
  p_items jsonb default null, p_quote_id uuid default null)
returns table (order_code text, subtotal_paise int, delivery_fee_paise int,
  total_paise int, payment_status text, order_status text, created_at timestamptz)
language plpgsql security definer set search_path = public as $$
declare q record; v_existing record;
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
  -- Delegate pricing/validation to quote when supplied; else fresh quote.
  if p_quote_id is not null then
    select * into q from public.order_quotes where id = p_quote_id;
    if not found then raise exception 'QUOTE_NOT_FOUND'; end if;
    if q.used_at is not null then raise exception 'QUOTE_ALREADY_USED'; end if;
    if q.expires_at < now() and p_payment_method = 'cod' then
      raise exception 'QUOTE_EXPIRED'; end if; -- paid UPI: accept as needs review via pending_verification
    p_items := q.items;
  else
    select * into q from public.quote_order(p_items, p_payment_method)
      as t(quote_id,order_code,subtotal_paise,delivery_fee_paise,total_paise,upi_id,ops,expires_at);
    p_quote_id := q.quote_id;
    select * into q from public.order_quotes where id = p_quote_id;
  end if;
  -- Reuse v1 insert path by temporarily... (direct insert below)
  declare v_order_id uuid; v_created timestamptz; v_pay text; v_item jsonb; v_variant record;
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
      total_paise,payment_method,payment_status,order_status,source)
    values (q.order_code,p_request_id,trim(p_customer_name),p_customer_phone,
      trim(p_address_line),nullif(trim(coalesce(p_landmark,'')),''),
      p_pincode,nullif(trim(coalesce(p_delivery_note,'')),''),
      q.subtotal_paise,q.delivery_fee_paise,q.total_paise,
      p_payment_method,v_pay,'placed','app')
    on conflict (client_request_id) where client_request_id is not null do nothing
    returning orders.id, orders.created_at into v_order_id, v_created;
    if v_order_id is null then
      return query select o.order_code,o.subtotal_paise,o.delivery_fee_paise,o.total_paise,
        o.payment_status,o.order_status,o.created_at from public.orders o
        where o.client_request_id = p_request_id; return;
    end if;
    for v_item in select * from jsonb_array_elements(q.items) loop
      select pv.id as variant_id,pv.pack_label,pv.price_paise,p.id as product_id,p.name as product_name
        into v_variant from public.product_variants pv
        join public.products p on p.id=pv.product_id
       where p.slug=v_item->>'product_slug' and pv.pack_label=v_item->>'pack_label' limit 1;
      insert into public.order_items (order_id,product_id,variant_id,product_name_snapshot,
        pack_label_snapshot,unit_price_paise,quantity,line_total_paise)
      values (v_order_id,v_variant.product_id,v_variant.variant_id,v_variant.product_name,
        v_variant.pack_label,v_variant.price_paise,(v_item->>'quantity')::int,
        v_variant.price_paise*(v_item->>'quantity')::int);
    end loop;
    insert into public.payments (order_id,method,amount_paise,status,utr)
    values (v_order_id,p_payment_method,q.total_paise,v_pay,
      case when p_payment_method='upi' then p_utr else null end);
    insert into public.order_status_history (order_id,old_status,new_status,note)
    values (v_order_id,null,'placed','Order placed from app');
    update public.order_quotes set used_at=now() where id=q.id;
    return query select q.order_code,q.subtotal_paise,q.delivery_fee_paise,q.total_paise,
      v_pay,'placed'::text,v_created;
  exception when unique_violation then
    if sqlerrm like '%utr%' or sqlerrm like '%payments%' then raise exception 'UTR_ALREADY_USED'; end if;
    raise;
  end;
end; $$;

-- Ops RPCs (B6/B7): staff act only through these
create or replace function public.ops_set_order_status(
  p_order_id uuid, p_expected text, p_new text, p_note text default null)
returns void language plpgsql security definer set search_path=public as $$
declare v_cur text; v_pay text; v_method text;
begin
  if not public.is_staff_or_admin() then raise exception 'NOT_AUTHORISED'; end if;
  select order_status,payment_status,payment_method into v_cur,v_pay,v_method
    from public.orders where id=p_order_id for update;
  if not found then raise exception 'ORDER_NOT_FOUND'; end if;
  if v_cur <> p_expected then raise exception 'STALE_STATUS'; end if;
  if p_new='confirmed' and v_method='upi' and v_pay<>'verified'
  then raise exception 'PAYMENT_NOT_VERIFIED'; end if;
  if not ((v_cur='placed' and p_new in ('confirmed','cancelled')) or
          (v_cur='confirmed' and p_new in ('packing','cancelled')) or
          (v_cur='packing' and p_new in ('out_for_delivery','cancelled')) or
          (v_cur='out_for_delivery' and p_new in ('delivered','cancelled')))
  then raise exception 'INVALID_TRANSITION'; end if;
  update public.orders set order_status=p_new where id=p_order_id;
  insert into public.order_status_history(order_id,old_status,new_status,note)
  values(p_order_id,v_cur,p_new,p_note);
  insert into public.audit_log(actor,action,entity,entity_id,before,after)
  values(auth.uid(),'order_status','orders',p_order_id::text,
    jsonb_build_object('status',v_cur),jsonb_build_object('status',p_new,'note',p_note));
end; $$;

create or replace function public.ops_verify_payment(
  p_order_id uuid, p_verified boolean, p_reason text default null)
returns void language plpgsql security definer set search_path=public as $$
declare v_status text := case when p_verified then 'verified' else 'rejected' end;
begin
  if not public.is_staff_or_admin() then raise exception 'NOT_AUTHORISED'; end if;
  if not p_verified and coalesce(trim(p_reason),'')='' then raise exception 'REASON_REQUIRED'; end if;
  update public.payments set status=v_status where order_id=p_order_id;
  update public.orders set payment_status=v_status where id=p_order_id;
  if not found then raise exception 'ORDER_NOT_FOUND'; end if;
  insert into public.audit_log(actor,action,entity,entity_id,after)
  values(auth.uid(),'payment_'||v_status,'orders',p_order_id::text,
    jsonb_build_object('reason',p_reason));
end; $$;

-- Publish model (3.1): draft/releases + published catalogue RPC
create table if not exists public.catalogue_releases (
  version bigint generated always as identity primary key,
  payload jsonb not null, published_at timestamptz not null default now(),
  published_by uuid, note text);
alter table public.catalogue_releases enable row level security;
drop policy if exists releases_public_read on public.catalogue_releases;
create policy releases_public_read on public.catalogue_releases
  for select to anon, authenticated using (true);

create or replace function public.get_published_catalogue()
returns jsonb language sql stable security definer set search_path=public as $$
  select jsonb_build_object(
    'version', coalesce((select max(version) from public.catalogue_releases),0),
    'categories',(select coalesce(jsonb_agg(to_jsonb(c) order by c.sort_order),'[]') from public.categories c where c.is_active),
    'products',(select coalesce(jsonb_agg(to_jsonb(p)),'[]') from public.products p where p.is_active),
    'variants',(select coalesce(jsonb_agg(to_jsonb(v)),'[]') from public.product_variants v where v.is_active),
    'settings',(select coalesce(jsonb_object_agg(s.key,s.value),'{}') from public.app_settings s where s.is_public));
$$;

revoke all on function public.quote_order(jsonb,text) from public;
revoke all on function public.place_order_v2(uuid,text,text,text,text,text,text,text,text,jsonb,uuid) from public;
revoke all on function public.ops_set_order_status(uuid,text,text,text) from public;
revoke all on function public.ops_verify_payment(uuid,boolean,text) from public;
revoke all on function public.get_published_catalogue() from public;
grant execute on function public.quote_order(jsonb,text) to anon, authenticated;
grant execute on function public.place_order_v2(uuid,text,text,text,text,text,text,text,text,jsonb,uuid) to anon, authenticated;
grant execute on function public.ops_set_order_status(uuid,text,text,text) to authenticated;
grant execute on function public.ops_verify_payment(uuid,boolean,text) to authenticated;
grant execute on function public.get_published_catalogue() to anon, authenticated;
