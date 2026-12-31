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
