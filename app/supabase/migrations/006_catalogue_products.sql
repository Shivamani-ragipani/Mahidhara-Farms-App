-- Mahidhara Farms migration 006 FIXED: catalogue products
-- Run this whole file once. Safe to re-run.

insert into public.categories (slug, name, sort_order) values
  ('powders', 'Powders', 5),
  ('flours', 'Flours', 6),
  ('grains', 'Grains', 7)
on conflict (slug) do nothing;

update public.categories set sort_order = 8 where slug = 'rice';

insert into public.products (category_id, slug, name, local_name, description, image_asset, usage_info, storage_info, sort_order)
select id, 'turmeric_powder', 'Turmeric Powder', 'Pasupu Podi', 'High quality turmeric sourced from Warangal and made into powder. All the curcumin is intact.', 'assets/images/turmeric_powder.jpg', 'Daily curries, dal and sambar.', 'Store in an airtight container away from moisture. Always use a dry spoon.', 10
from public.categories where slug = 'powders'
on conflict (slug) do nothing;
insert into public.product_variants (product_id, pack_label, pack_value, pack_unit, price_paise, mrp_paise, sku, sort_order)
select id, '200 g', 200, 'g', 7000, 9000, 'TURMERIC-PWDR-200GM', 1
from public.products where slug = 'turmeric_powder'
on conflict (sku) do nothing;

insert into public.products (category_id, slug, name, local_name, description, image_asset, usage_info, storage_info, sort_order)
select id, 'sambar_powder', 'Sambar Powder', 'Traditional sambar powder', 'A traditional Indian sambar powder made of dry chilli, toor dal, chana dal, daniya, hing and rice.', 'assets/images/sambar_powder.jpg', 'Add to sambar while cooking.', 'Store in an airtight container away from moisture. Always use a dry spoon.', 11
from public.categories where slug = 'powders'
on conflict (slug) do nothing;
insert into public.product_variants (product_id, pack_label, pack_value, pack_unit, price_paise, mrp_paise, sku, sort_order)
select id, '150 g', 150, 'g', 8500, 11000, 'SAMBAR-PWDR-150GM', 1
from public.products where slug = 'sambar_powder'
on conflict (sku) do nothing;

insert into public.products (category_id, slug, name, local_name, description, image_asset, usage_info, storage_info, sort_order)
select id, 'coriander_powder', 'Coriander Powder', 'Daniyala Podi', 'Coriander seeds procured from the Zahirabad area and processed in our traditional way.', 'assets/images/coriander_powder.jpg', 'Curries, dal and vegetable dishes.', 'Store in an airtight container away from moisture. Always use a dry spoon.', 12
from public.categories where slug = 'powders'
on conflict (slug) do nothing;
insert into public.product_variants (product_id, pack_label, pack_value, pack_unit, price_paise, mrp_paise, sku, sort_order)
select id, '1 pack', 1, 'kg', 6000, 8000, 'CORIANDER-PWDR-PACK', 1
from public.products where slug = 'coriander_powder'
on conflict (sku) do nothing;

insert into public.products (category_id, slug, name, local_name, description, image_asset, usage_info, storage_info, sort_order)
select id, 'bath_powder', 'Bath Powder', 'Sunni Pindi', 'Sunni pindi bath powder. 8 ingredients are mixed and powdered.', 'assets/images/bath_powder.jpg', 'Mix with water and use for bathing.', 'Store in a dry, airtight container.', 13
from public.categories where slug = 'powders'
on conflict (slug) do nothing;
insert into public.product_variants (product_id, pack_label, pack_value, pack_unit, price_paise, mrp_paise, sku, sort_order)
select id, '200 g', 200, 'g', 4000, 6000, 'BATH-PWDR-200GM', 1
from public.products where slug = 'bath_powder'
on conflict (sku) do nothing;

insert into public.products (category_id, slug, name, local_name, description, image_asset, usage_info, storage_info, sort_order)
select id, 'pink_salt', 'Himalayan Pink Salt', 'Rock salt', 'Sourced from the Himalayas. Quality Himalayan rock salt.', 'assets/images/pink_salt.jpg', 'Daily cooking, as per taste.', 'Store in a dry, airtight container.', 14
from public.categories where slug = 'powders'
on conflict (slug) do nothing;
insert into public.product_variants (product_id, pack_label, pack_value, pack_unit, price_paise, mrp_paise, sku, sort_order)
select id, '1 kg', 1, 'kg', 8000, 10000, 'PINK-SALT-1KG', 1
from public.products where slug = 'pink_salt'
on conflict (sku) do nothing;

insert into public.products (category_id, slug, name, local_name, description, image_asset, usage_info, storage_info, sort_order)
select id, 'wheat_flour', 'Wheat Flour', 'Godhuma Pindi', 'High quality wheat flour.', 'assets/images/wheat_flour.jpg', 'Chapati, roti and puri.', 'Store in a dry, airtight container.', 15
from public.categories where slug = 'flours'
on conflict (slug) do nothing;
insert into public.product_variants (product_id, pack_label, pack_value, pack_unit, price_paise, mrp_paise, sku, sort_order)
select id, '1 pack', 1, 'kg', 7000, 8500, 'WHEAT-FLOUR-PACK', 1
from public.products where slug = 'wheat_flour'
on conflict (sku) do nothing;

insert into public.products (category_id, slug, name, local_name, description, image_asset, usage_info, storage_info, sort_order)
select id, 'multigrain_flour', 'Multigrain Flour', 'Mixed grain flour', 'Combination of yellow jowar, white jowar, bajra, ragulu, wheat and soya bean grains.', 'assets/images/multigrain_flour.jpg', 'Chapati, roti and dosa batter mixing.', 'Store in a dry, airtight container.', 16
from public.categories where slug = 'flours'
on conflict (slug) do nothing;
insert into public.product_variants (product_id, pack_label, pack_value, pack_unit, price_paise, mrp_paise, sku, sort_order)
select id, '1 kg', 1, 'kg', 9500, 13000, 'MULTIGRAIN-FLOUR-1KG', 1
from public.products where slug = 'multigrain_flour'
on conflict (sku) do nothing;

insert into public.products (category_id, slug, name, local_name, description, image_asset, usage_info, storage_info, sort_order)
select id, 'ragi_powder', 'Ragi Powder', 'Ragi Pindi', 'High quality ragi seeds flour.', 'assets/images/ragi_powder.jpg', 'Ragi sangati, java and dosa.', 'Store in a dry, airtight container.', 17
from public.categories where slug = 'flours'
on conflict (slug) do nothing;
insert into public.product_variants (product_id, pack_label, pack_value, pack_unit, price_paise, mrp_paise, sku, sort_order)
select id, '500 g', 500, 'g', 4500, 6000, 'RAGI-PWDR-500GM', 1
from public.products where slug = 'ragi_powder'
on conflict (sku) do nothing;

insert into public.products (category_id, slug, name, local_name, description, image_asset, usage_info, storage_info, sort_order)
select id, 'sesame_seeds', 'Sesame Seeds', 'Nuvvulu', 'Sesame seeds procured directly from farmers of Jagitial district.', 'assets/images/sesame_seeds.jpg', 'Sweets, podis, tempering and cooking.', 'Store in a dry, airtight container.', 18
from public.categories where slug = 'grains'
on conflict (slug) do nothing;
insert into public.product_variants (product_id, pack_label, pack_value, pack_unit, price_paise, mrp_paise, sku, sort_order)
select id, '500 g', 500, 'g', 15000, 19500, 'SESAME-SEEDS-500GM', 1
from public.products where slug = 'sesame_seeds'
on conflict (sku) do nothing;

insert into public.products (category_id, slug, name, local_name, description, image_asset, usage_info, storage_info, sort_order)
select id, 'green_grams', 'Green Grams', 'Pesalu', 'Green grams sourced from farmers of Zaheerabad.', 'assets/images/green_grams.jpg', 'Dal, pesarattu and sprouts.', 'Store in a dry, airtight container.', 19
from public.categories where slug = 'grains'
on conflict (slug) do nothing;
insert into public.product_variants (product_id, pack_label, pack_value, pack_unit, price_paise, mrp_paise, sku, sort_order)
select id, '1 kg', 1, 'kg', 16000, 20000, 'GREEN-GRAMS-1KG', 1
from public.products where slug = 'green_grams'
on conflict (sku) do nothing;

-- Check: should show 19 products
select count(*) as total_products from public.products;
