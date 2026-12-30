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
  'Rice'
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
    storage: 'Store in a cool, dry place away from direct sunlight. '
        'Keep the cap closed after use.',
    image: 'assets/images/groundnut_oil.jpg',
    packs: [
      PackOption('1 L', 400, mrp: 520),
      PackOption('5 L', 1950, mrp: 2535),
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
    storage: 'Store in a cool, dry place away from direct sunlight. '
        'Keep the cap closed after use.',
    image: 'assets/images/safflower_oil.jpg',
    packs: [
      PackOption('1 L', 530, mrp: 680),
      PackOption('5 L', 2600, mrp: 3350),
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
    storage: 'Store in a cool, dry place away from direct sunlight. '
        'Keep the cap closed after use.',
    image: 'assets/images/sesame_oil.jpg',
    packs: [
      PackOption('1 L', 580, mrp: 750),
    ],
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
    storage: 'Store in a cool, dry place away from direct sunlight. '
        'Keep the cap closed after use.',
    image: 'assets/images/sunflower_oil.jpg',
    packs: [
      PackOption('1 L', 500, mrp: 650),
    ],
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
    storage: 'Store bottles in a cool, dry place away from direct '
        'sunlight. Keep caps closed after use.',
    image: 'assets/images/oils_combo.jpg',
    packs: [
      PackOption('3 × 1 L', 1430, mrp: 1860),
    ],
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
    storage: 'Store bottles in a cool, dry place away from direct '
        'sunlight. Keep caps closed after use.',
    image: 'assets/images/oils_combo_2.jpg',
    packs: [
      PackOption('3 × 1 L', 1540, mrp: 2002),
    ],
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
    packs: [
      PackOption('1 kg', 190, mrp: 250),
    ],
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
    storage: 'Store in an airtight container away from moisture. '
        'Always use a dry spoon.',
    image: 'assets/images/karampodi.jpg',
    packs: [
      PackOption('500 g', 225, mrp: 295),
    ],
  ),
  Product(
    id: 'biyyam_rice',
    name: 'Biyyam',
    localName: 'Rice · price to confirm',
    category: 'Rice',
    pricePending: true,
    description:
        'Rice (biyyam) for everyday meals. Rinse before cooking and '
        'adjust water to the softness your family likes. '
        '(Pack sizes and prices to be confirmed with the company.)',
    usage: 'Daily rice meals, pongal and rice-based dishes.',
    storage: 'Store in a dry, airtight container away from moisture '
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

