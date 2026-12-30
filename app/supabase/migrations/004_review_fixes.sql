-- Migration 004 — Claude re-review fixes. Run once after 003.
-- F6: payment guards + COD collect + refund RPCs
create or replace function public.ops_verify_payment(
  p_order_id uuid, p_verified boolean, p_reason text default null)
returns void language plpgsql security definer set search_path=public as $$
declare v_method text; v_pay text; v_status text;
  v_new text := case when p_verified then 'verified' else 'rejected' end;
begin
  if not public.is_staff_or_admin() then raise exception 'NOT_AUTHORISED'; end if;
  select payment_method,payment_status,order_status into v_method,v_pay,v_status
    from public.orders where id=p_order_id for update;
  if not found then raise exception 'ORDER_NOT_FOUND'; end if;
  if v_method <> 'upi' or v_status='cancelled' or v_pay not in ('pending_verification','rejected')
  then raise exception 'PAYMENT_NOT_VERIFIABLE'; end if;
  if not p_verified and coalesce(trim(p_reason),'')='' then raise exception 'REASON_REQUIRED'; end if;
  update public.payments set status=v_new where order_id=p_order_id;
  update public.orders set payment_status=v_new where id=p_order_id;
  insert into public.audit_log(actor,action,entity,entity_id,after)
  values(auth.uid(),'payment_'||v_new,'orders',p_order_id::text,jsonb_build_object('reason',p_reason));
end; $$;
create or replace function public.ops_collect_cod(p_order_id uuid)
returns void language plpgsql security definer set search_path=public as $$
begin
  if not public.is_staff_or_admin() then raise exception 'NOT_AUTHORISED'; end if;
  update public.orders set payment_status='collected'
   where id=p_order_id and payment_method='cod' and order_status='delivered';
  if not found then raise exception 'COD_NOT_COLLECTABLE'; end if;
  update public.payments set status='collected' where order_id=p_order_id;
  insert into public.audit_log(actor,action,entity,entity_id)
  values(auth.uid(),'cod_collected','orders',p_order_id::text);
end; $$;
create or replace function public.ops_record_refund(
  p_order_id uuid, p_amount_paise int, p_reference text default null)
returns void language plpgsql security definer set search_path=public as $$
begin
  if not public.is_admin() then raise exception 'NOT_AUTHORISED'; end if;
  insert into public.refunds(order_id,amount_paise,reference,actor)
  values(p_order_id,p_amount_paise,p_reference,auth.uid());
  insert into public.audit_log(actor,action,entity,entity_id,after)
  values(auth.uid(),'refund','orders',p_order_id::text,
    jsonb_build_object('amount_paise',p_amount_paise,'reference',p_reference));
end; $$;
-- D1: explicit anon revokes; releases not public
revoke all on function public.ops_set_order_status(uuid,text,text,text) from anon;
revoke all on function public.ops_verify_payment(uuid,boolean,text) from anon;
revoke all on function public.ops_collect_cod(uuid) from public, anon;
revoke all on function public.ops_record_refund(uuid,int,text) from public, anon;
grant execute on function public.ops_collect_cod(uuid) to authenticated;
grant execute on function public.ops_record_refund(uuid,int,text) to authenticated;
drop policy if exists releases_public_read on public.catalogue_releases;
-- F4: quote expiry strict for COD already; require method match in v2 via check
-- (full priced-lines quote redesign tracked in report; expiry cap:)
delete from public.order_quotes where expires_at < now() - interval '7 days' and used_at is null;
