-- Mahidhara Farms migration 005 — withdraw order + customer support
-- (2026-12-30). Run ONCE in Supabase SQL Editor after 004.
-- Safe to re-run. NEVER re-run 001/002 after this.
--
-- 1) customer_withdraw_order: customer cancels their own order with
--    order code + phone, only while placed/confirmed.
-- 2) Two customer-support persons in app_settings (names + numbers),
--    copied from the existing WhatsApp / operations numbers so the
--    app shows real numbers immediately. Edit them anytime in
--    Table Editor -> app_settings. No number is hard-coded here.
-- 3) Delivery fee = 0 (FREE) on the server too.

-- 3) Free delivery on the server
update public.app_settings set value = '0'::jsonb
 where key = 'delivery_fee_paise';

-- 2) Support persons (public settings, shown in the Support tab)
insert into public.app_settings (key, value, is_public)
select 'support_1_name', '"Customer Support"'::jsonb, true
on conflict (key) do nothing;
insert into public.app_settings (key, value, is_public)
select 'support_1_number', value, true
  from public.app_settings where key = 'whatsapp_number'
on conflict (key) do nothing;
insert into public.app_settings (key, value, is_public)
select 'support_2_name', '"Operations Support"'::jsonb, true
on conflict (key) do nothing;
insert into public.app_settings (key, value, is_public)
select 'support_2_number', value, true
  from public.app_settings where key = 'operations_whatsapp_number'
on conflict (key) do nothing;
update public.app_settings set is_public = true
 where key in ('support_1_name','support_1_number',
               'support_2_name','support_2_number','support_timings');

-- 1) Withdraw (cancel) own order: code + phone, placed/confirmed only
create or replace function public.customer_withdraw_order(
  p_order_code text,
  p_phone text
)
returns table (order_code text, order_status text, payment_status text)
language plpgsql security definer set search_path = public as $$
declare
  v_id uuid;
  v_cur text;
  v_pay text;
  v_method text;
begin
  select o.id, o.order_status, o.payment_status, o.payment_method
    into v_id, v_cur, v_pay, v_method
    from public.orders o
   where o.order_code = upper(trim(p_order_code))
     and o.customer_phone = trim(p_phone)
   for update;
  if not found then raise exception 'ORDER_NOT_FOUND'; end if;

  if v_cur = 'cancelled' then
    return query select upper(trim(p_order_code)), v_cur, v_pay;
    return;
  end if;
  if v_cur not in ('placed', 'confirmed') then
    raise exception 'CANNOT_WITHDRAW';
  end if;

  update public.orders set order_status = 'cancelled' where id = v_id;
  insert into public.order_status_history (order_id, old_status, new_status, note)
  values (v_id, v_cur, 'cancelled',
          case when v_method = 'upi' and v_pay = 'verified'
               then 'Withdrawn by customer — REFUND NEEDED (UPI verified)'
               else 'Withdrawn by customer' end);
  insert into public.audit_log (actor, action, entity, entity_id, before, after)
  values (null, 'customer_withdraw', 'orders', v_id::text,
          jsonb_build_object('status', v_cur),
          jsonb_build_object('status', 'cancelled'));

  return query select upper(trim(p_order_code)), 'cancelled'::text, v_pay;
end; $$;

revoke all on function public.customer_withdraw_order(text, text) from public;
grant execute on function public.customer_withdraw_order(text, text)
  to anon, authenticated;

-- 4) Four-step flow only: New -> Confirmed -> Packing -> Delivered.
--    'Out for delivery' is removed as a step. Orders already in that
--    old state can still be moved to Delivered or Cancelled.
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
          (v_cur='packing' and p_new in ('delivered','cancelled')) or
          (v_cur='out_for_delivery' and p_new in ('delivered','cancelled')))
  then raise exception 'INVALID_TRANSITION'; end if;
  update public.orders set order_status=p_new where id=p_order_id;
  insert into public.order_status_history(order_id,old_status,new_status,note)
  values(p_order_id,v_cur,p_new,p_note);
  insert into public.audit_log(actor,action,entity,entity_id,before,after)
  values(auth.uid(),'order_status','orders',p_order_id::text,
    jsonb_build_object('status',v_cur),jsonb_build_object('status',p_new,'note',p_note));
end; $$;
revoke all on function public.ops_set_order_status(uuid,text,text,text) from public;
revoke all on function public.ops_set_order_status(uuid,text,text,text) from anon;
grant execute on function public.ops_set_order_status(uuid,text,text,text) to authenticated;
