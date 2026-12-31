import '../models/models.dart';

/// ============================================================
/// THE CATALOGUE — edit products, pack sizes and prices HERE.
/// Prices/MRPs/SKUs match mahidharafarms.com (checked 20 Dec 2026),
/// except Biyyam/rice which is not sold on the website yet — its
/// packs/prices are placeholders to confirm with the client.
/// ============================================================

const List<String> kCategories = [
  'All',
  'Oils',
  'Combos',
  'Pallilu',
  'Karampodi',
  'Powders',
  'Flours',
  'Grains',
  'Rice',
];

const List<Product> kCatalog = [
  Product(
    id: 'groundnut_oil',
    name: 'Groundnut Oil',
    localName: 'Palli Nune · Cold Pressed',
    category: 'Oils',
    sku: 'GNUT-CPRESS',
    description:
        'Cold-pressed groundnut oil for everyday cooking — curries, dosa, '
        'tadka and frying. Made by Mahidhara Farmers Producer Company, '
        'directly from farmers to your home.',
    usage: 'Daily cooking, deep frying, dosa and tadka.',
    storage:
        'Store in a cool, dry place away from direct sunlight. '
        'Keep the cap closed after use.',
    image: 'assets/images/groundnut_oil.jpg',
    packs: [
      PackOption(
        '1 L',
        400,
        mrp: 520,
        image: 'assets/images/groundnut_oil.jpg',
      ),
      PackOption(
        '5 L',
        1950,
        mrp: 2535,
        image: 'assets/images/groundnut_5l.jpg',
      ),
    ],
  ),
  Product(
    id: 'safflower_oil',
    name: 'Safflower Oil',
    localName: 'Cold Pressed & Fine Filtered',
    category: 'Oils',
    sku: 'SAFF-CPRESS',
    description:
        'Cold-pressed and fine-filtered safflower oil. Safflowers are '
        'sourced from Zaheerabad and pressed by our farmer group.',
    usage: 'Daily cooking and tempering.',
    storage:
        'Store in a cool, dry place away from direct sunlight. '
        'Keep the cap closed after use.',
    image: 'assets/images/safflower_oil.jpg',
    packs: [
      PackOption('1 L', 530, mrp: 680, image: 'assets/images/safflower_1l.jpg'),
      PackOption(
        '5 L',
        2600,
        mrp: 3350,
        image: 'assets/images/safflower_5l.jpg',
      ),
    ],
  ),
  Product(
    id: 'sesame_oil',
    name: 'Sesame Oil',
    localName: 'Nuvvula Nune · Cold Pressed',
    category: 'Oils',
    sku: 'SESM-CPRESS',
    description:
        'Cold-pressed and fine-filtered sesame (gingelly) oil with a '
        'deep, nutty aroma. Sesame is sourced from Prakasham District. '
        'A little goes a long way in pickles, podis and tempering.',
    usage: 'Pickles, karampodi mixing, tempering and drizzling.',
    storage:
        'Store in a cool, dry place away from direct sunlight. '
        'Keep the cap closed after use.',
    image: 'assets/images/sesame_oil.jpg',
    packs: [PackOption('1 L', 580, mrp: 750)],
  ),
  Product(
    id: 'sunflower_oil',
    name: 'Sunflower Oil',
    localName: 'Cold Pressed & Fine Filtered',
    category: 'Oils',
    sku: 'SUNFLWR-CPRESS',
    description:
        'Cold-pressed and fine-filtered sunflower oil for light, everyday '
        'cooking. Sunflower is sourced from Zahirabad.',
    usage: 'Daily cooking, sautéing and tempering.',
    storage:
        'Store in a cool, dry place away from direct sunlight. '
        'Keep the cap closed after use.',
    image: 'assets/images/sunflower_oil.jpg',
    packs: [PackOption('1 L', 500, mrp: 650)],
  ),
  Product(
    id: 'oils_combo',
    name: 'Oils Combo',
    localName: 'Groundnut + Sunflower + Safflower',
    category: 'Combos',
    sku: 'OIL-COMBO-1',
    description:
        'Three cold-pressed oils together: Groundnut Oil 1 L, Sunflower '
        'Oil 1 L and Safflower Oil 1 L. A good family starter pack.',
    usage: 'Rotate oils for different dishes through the week.',
    storage:
        'Store bottles in a cool, dry place away from direct '
        'sunlight. Keep caps closed after use.',
    image: 'assets/images/oils_combo.jpg',
    packs: [PackOption('3 × 1 L', 1430, mrp: 1860)],
  ),
  Product(
    id: 'oils_combo_2',
    name: 'Oils Combo 2',
    localName: 'Groundnut + Sesame + Safflower',
    category: 'Combos',
    sku: 'OIL-COMBO-2',
    description:
        'Three cold-pressed oils together: Groundnut Oil 1 L, Sesame '
        'Oil 1 L and Safflower Oil 1 L.',
    usage: 'Sesame for pickles and podis, the others for daily cooking.',
    storage:
        'Store bottles in a cool, dry place away from direct '
        'sunlight. Keep caps closed after use.',
    image: 'assets/images/oils_combo_2.jpg',
    packs: [PackOption('3 × 1 L', 1540, mrp: 2002)],
  ),
  Product(
    id: 'pallilu',
    name: 'Pallilu',
    localName: 'Raw Peanuts',
    category: 'Pallilu',
    sku: 'PNUT',
    description:
        'Raw peanuts (pallilu) sourced from Nagarkurnool, for roasting, '
        'snacks, chutneys and cooking. Sort and rinse before use, as '
        'with any farm produce.',
    usage: 'Roasted snacks, peanut chutney, sundal and cooking.',
    storage: 'Store in an airtight container in a cool, dry place.',
    image: 'assets/images/pallilu.jpg',
    packs: [PackOption('1 kg', 190, mrp: 250)],
  ),
  Product(
    id: 'karampodi',
    name: 'Karampodi',
    localName: 'Chilli Powder',
    category: 'Karampodi',
    sku: 'RCHILLI-PWDR',
    description:
        'Ground dried red chillies — spicy karampodi to mix with hot '
        'rice and a spoon of oil or ghee, or to sprinkle over idli and '
        'dosa. Adjust quantity to your spice level.',
    usage: 'Mix with hot rice and oil/ghee; sprinkle on idli and dosa.',
    storage:
        'Store in an airtight container away from moisture. '
        'Always use a dry spoon.',
    image: 'assets/images/karampodi.jpg',
    packs: [PackOption('500 g', 225, mrp: 295)],
  ),
  // ---- Added from the Mahidhara Farms WhatsApp catalogue (30 Dec 2026).
  // Prices/MRPs/pack sizes confirmed from Varun Anna's images and text:
  // coriander powder 200 g, wheat flour 1 kg. Real pack photos are used.
  Product(
    id: 'turmeric_powder',
    name: 'Turmeric Powder',
    localName: 'Pasupu Podi',
    category: 'Powders',
    sku: 'TURMERIC-PWDR',
    description:
        'High quality turmeric sourced from Warangal and made into powder. '
        'All the curcumin is intact.',
    usage: 'Daily curries, dal and sambar.',
    storage:
        'Store in an airtight container away from moisture. '
        'Always use a dry spoon.',
    image: 'assets/images/turmeric_powder.jpg',
    packs: [PackOption('200 g', 70, mrp: 90)],
  ),
  Product(
    id: 'sambar_powder',
    name: 'Sambar Powder',
    localName: 'Traditional sambar powder',
    category: 'Powders',
    sku: 'SAMBAR-PWDR',
    description:
        'A traditional Indian sambar powder made of dry chilli, toor dal, '
        'chana dal, daniya, hing, rice, fenugreek, cumin, pepper, '
        'curry leaves, turmeric and salt.',
    usage: 'Add to sambar while cooking.',
    storage:
        'Store in an airtight container away from moisture. '
        'Always use a dry spoon.',
    image: 'assets/images/sambar_powder.jpg',
    packs: [PackOption('150 g', 85, mrp: 110)],
  ),
  Product(
    id: 'coriander_powder',
    name: 'Coriander Powder',
    localName: 'Daniyala Podi',
    category: 'Powders',
    sku: 'CORIANDER-PWDR',
    description:
        'Coriander seeds procured from the Zahirabad area and processed '
        'in our traditional way. The dried seeds are roasted until '
        'brownish and ground into a fine powder.',
    usage: 'Curries, dal and vegetable dishes.',
    storage:
        'Store in an airtight container away from moisture. '
        'Always use a dry spoon.',
    image: 'assets/images/coriander_powder.jpg',
    packs: [PackOption('200 g', 60, mrp: 80)],
  ),
  Product(
    id: 'bath_powder',
    name: 'Bath Powder',
    localName: 'Sunni Pindi',
    category: 'Powders',
    sku: 'BATH-PWDR',
    description:
        'Sunni pindi bath powder. 8 ingredients are mixed and powdered.',
    usage: 'Mix with water and use for bathing.',
    storage: 'Store in a dry, airtight container.',
    image: 'assets/images/bath_powder.jpg',
    packs: [PackOption('200 g', 40, mrp: 60)],
  ),
  Product(
    id: 'pink_salt',
    name: 'Himalayan Pink Salt',
    localName: 'Rock salt',
    category: 'Powders',
    sku: 'PINK-SALT',
    description: 'Sourced from the Himalayas. Quality Himalayan rock salt.',
    usage: 'Daily cooking, as per taste.',
    storage: 'Store in a dry, airtight container.',
    image: 'assets/images/pink_salt.jpg',
    packs: [PackOption('1 kg', 80, mrp: 100)],
  ),
  Product(
    id: 'wheat_flour',
    name: 'Wheat Flour',
    localName: 'Godhuma Pindi',
    category: 'Flours',
    sku: 'WHEAT-FLOUR',
    description: 'High quality wheat flour.',
    usage: 'Chapati, roti and puri.',
    storage: 'Store in a dry, airtight container.',
    image: 'assets/images/wheat_flour.jpg',
    packs: [PackOption('1 kg', 70, mrp: 85)],
  ),
  Product(
    id: 'multigrain_flour',
    name: 'Multigrain Flour',
    localName: 'Mixed grain flour',
    category: 'Flours',
    sku: 'MULTIGRAIN-FLOUR',
    description:
        'Combination of yellow jowar, white jowar, bajra, ragulu, wheat '
        'and soya bean grains.',
    usage: 'Chapati, roti and dosa batter mixing.',
    storage: 'Store in a dry, airtight container.',
    image: 'assets/images/multigrain_flour.jpg',
    packs: [PackOption('1 kg', 95, mrp: 130)],
  ),
  Product(
    id: 'ragi_powder',
    name: 'Ragi Powder',
    localName: 'Ragi Pindi',
    category: 'Flours',
    sku: 'RAGI-PWDR',
    description: 'High quality ragi seeds flour.',
    usage: 'Ragi sangati, java and dosa.',
    storage: 'Store in a dry, airtight container.',
    image: 'assets/images/ragi_powder.jpg',
    packs: [PackOption('500 g', 45, mrp: 60)],
  ),
  Product(
    id: 'sesame_seeds',
    name: 'Sesame Seeds',
    localName: 'Nuvvulu',
    category: 'Grains',
    sku: 'SESAME-SEEDS',
    description:
        'Sesame seeds procured directly from farmers of Jagitial district.',
    usage: 'Sweets, podis, tempering and cooking.',
    storage: 'Store in a dry, airtight container.',
    image: 'assets/images/sesame_seeds.jpg',
    packs: [PackOption('500 g', 150, mrp: 195)],
  ),
  Product(
    id: 'green_grams',
    name: 'Green Grams',
    localName: 'Pesalu',
    category: 'Grains',
    sku: 'GREEN-GRAMS',
    description: 'Green grams sourced from farmers of Zaheerabad.',
    usage: 'Dal, pesarattu and sprouts.',
    storage: 'Store in a dry, airtight container.',
    image: 'assets/images/green_grams.jpg',
    packs: [PackOption('1 kg', 160, mrp: 200)],
  ),
  Product(
    id: 'biyyam_rice',
    name: 'Biyyam',
    localName: 'Rice · price to confirm',
    category: 'Rice',
    pricePending: true,
    available: false,
    description:
        'Rice (biyyam) for everyday meals. Rinse before cooking and '
        'adjust water to the softness your family likes. '
        '(Pack sizes and prices to be confirmed with the company.)',
    usage: 'Daily rice meals, pongal and rice-based dishes.',
    storage:
        'Store in a dry, airtight container away from moisture '
        'and direct sunlight.',
    image: 'assets/images/biyyam_rice.png',
    packs: [
      PackOption('5 kg', 340),
      PackOption('10 kg', 650),
      PackOption('25 kg', 1599),
    ],
  ),
];

Product? productById(String id) {
  for (final p in kCatalog) {
    if (p.id == id) return p;
  }
  return null;
}
