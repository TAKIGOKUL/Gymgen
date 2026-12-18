import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/catalog.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';

const _icons = {
  'Gym wear': Icons.checkroom_rounded,
  'Equipment': Icons.sports_gymnastics_rounded,
  'Weights': Icons.fitness_center_rounded,
  'Safety & support': Icons.health_and_safety_rounded,
  'Nutrition': Icons.restaurant_rounded,
  'Supplements': Icons.science_rounded,
  'Recovery & relief': Icons.self_improvement_rounded,
};

class ShopTab extends StatefulWidget {
  const ShopTab({super.key});
  @override
  State<ShopTab> createState() => _ShopTabState();
}

class _ShopTabState extends State<ShopTab> {
  static const _preview = 4;
  final _q = TextEditingController();

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final q = _q.text.trim().toLowerCase();
    final found = products.where((p) => '${p.name} ${p.brand} ${p.category}'.toLowerCase().contains(q)).toList();
    final bottom = MediaQuery.paddingOf(context).bottom;
    final n = context.select<AppState, int>((s) => s.cartCount);
    return ColoredBox(
      color: c.bg,
      child: Stack(
        children: [
          ListView(
            padding: EdgeInsets.only(bottom: 24 + (bottom < 100 ? 100 : bottom)),
            children: [
              _Hero(search: _q, onSearch: () => setState(() {})),
              if (q.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: S.edge),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [Head(found.isEmpty ? 'Nothing matches' : '${found.length} ${found.length == 1 ? 'result' : 'results'}'), _Grid(found)],
                  ),
                )
              else ...[
                const SizedBox(height: 8),
                const _Categories(),
                const SizedBox(height: S.section - 8),
                const _Deals(),
                for (final cat in categories) ..._section(cat),
              ],
            ],
          ),
          Positioned(
            right: S.edge,
            bottom: (bottom < 100 ? 100 : bottom) + 4,
            child: AnimatedScale(scale: n > 0 ? 1 : 0, duration: M.base, curve: Curves.easeOutBack, child: BagButton(n)),
          ),
        ],
      ),
    );
  }

  List<Widget> _section(String cat) {
    final all = products.where((p) => p.category == cat).toList();
    return [
      Padding(
        padding: pad,
        child: Head(cat, action: all.length > _preview ? 'See all' : null, onAction: () => push(context, CategoryPage(cat))),
      ),
      Carousel(width: 138, children: [for (final p in all.take(_preview)) _Tile(p)]),
    ];
  }
}

/// Round lime bag at the bottom right, shown only while the bag has something.
class BagButton extends StatelessWidget {
  final int count;
  const BagButton(this.count, {super.key});
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: 'Bag, $count ${count == 1 ? 'item' : 'items'}',
    excludeSemantics: true,
    child: GestureDetector(
      onTap: () => push(context, const CartPage()),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              gradient: limeGradient,
              shape: BoxShape.circle,
              boxShadow: [BoxShadow(color: shade(0.25), blurRadius: 18, offset: const Offset(0, 6))],
            ),
            child: const Icon(Icons.shopping_bag_outlined, color: onLime, size: 26),
          ),
          Positioned(
            right: -2,
            top: -2,
            child: Container(
              constraints: const BoxConstraints(minWidth: 22),
              height: 22,
              padding: const EdgeInsets.symmetric(horizontal: 6),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: night,
                borderRadius: BorderRadius.circular(R.full),
                border: Border.all(color: Colors.white, width: 2),
              ),
              child: Text('$count', style: T.label(Colors.white, size: 11)),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Green header with a wave pattern: orders, wishlist and search.
class _Hero extends StatelessWidget {
  final TextEditingController search;
  final VoidCallback onSearch;
  const _Hero({required this.search, required this.onSearch});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final top = MediaQuery.paddingOf(context).top;
    Widget glass({required Widget child, required String tip, required VoidCallback onTap, int badge = 0}) => Tooltip(
      message: tip,
      child: Semantics(
        button: true,
        label: tip,
        excludeSemantics: true,
        child: Badge(
          isLabelVisible: badge > 0,
          label: Text('$badge'),
          backgroundColor: ember,
          textColor: Colors.white,
          child: Material(
            color: Colors.white.withValues(alpha: 0.16),
            shape: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(R.l),
              side: BorderSide(color: Colors.white.withValues(alpha: 0.28)),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(R.l),
              onTap: onTap,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                child: Center(child: child),
              ),
            ),
          ),
        ),
      ),
    );
    return ClipPath(
      clipper: const _WaveEdge(),
      child: Container(
        decoration: const BoxDecoration(gradient: fieldGradient),
        child: CustomPaint(
          painter: const _WavePattern(),
          child: Padding(
            padding: EdgeInsets.fromLTRB(S.edge, top + 12, S.edge, 44),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Fixed(child: Text('Shop', style: T.h1(cream, size: 34))),
                    ),
                    glass(
                      tip: 'Wishlist',
                      badge: s.wish.length,
                      onTap: () => push(context, const WishlistPage()),
                      child: const Icon(Icons.favorite_border_rounded, color: cream, size: 24),
                    ),
                    const SizedBox(width: 8),
                    glass(
                      tip: 'Orders',
                      onTap: () => push(context, const OrdersPage()),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.inventory_2_outlined, color: cream, size: 25),
                            const SizedBox(width: 6),
                            Fixed(child: Text('Orders', style: T.title(cream, size: 15))),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 28),
                Container(
                  decoration: sq(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(R.l),
                    border: Border.all(color: lime, width: 2),
                    boxShadow: [BoxShadow(color: shade(0.2), blurRadius: 18, offset: const Offset(0, 6))],
                  ),
                  child: TextField(
                    controller: search,
                    onChanged: (_) => onSearch(),
                    style: T.body(Palette.light.ink, size: 16),
                    decoration: InputDecoration(
                      hintText: 'Search gym wear, weights, protein',
                      hintStyle: T.body(Palette.light.muted, size: 15),
                      prefixIcon: Icon(Icons.search_rounded, color: Palette.light.ink),
                      suffixIcon: search.text.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Clear search',
                              onPressed: () {
                                search.clear();
                                onSearch();
                              },
                              icon: Icon(Icons.close_rounded, color: Palette.light.ink),
                            ),
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      filled: false,
                      contentPadding: const EdgeInsets.symmetric(vertical: 16),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Soft wave lines across the header.
class _WavePattern extends CustomPainter {
  const _WavePattern();
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..color = Colors.white.withValues(alpha: 0.10);
    for (var k = 0; k < 9; k++) {
      final y0 = size.height * (0.12 + k * 0.1);
      final path = Path()..moveTo(0, y0);
      for (double x = 0; x <= size.width; x += 6) {
        path.lineTo(x, y0 + 10 * math.sin(x / size.width * 2 * math.pi * 1.5 + k * 0.7));
      }
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(_WavePattern old) => false;
}

/// Scalloped bottom edge, like a shopfront awning.
class _WaveEdge extends CustomClipper<Path> {
  const _WaveEdge();
  @override
  Path getClip(Size size) {
    const depth = 10.0, step = 28.0;
    final path = Path()..lineTo(0, size.height - depth);
    for (double x = 0; x < size.width; x += step) {
      path.quadraticBezierTo(x + step / 2, size.height + depth * 0.6, x + step, size.height - depth);
    }
    return path
      ..lineTo(size.width, 0)
      ..close();
  }

  @override
  bool shouldReclip(_WaveEdge old) => false;
}

/// Round category buttons, four to a row.
class _Categories extends StatelessWidget {
  const _Categories();
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: S.edge - 4),
      child: LayoutBuilder(
        builder: (_, box) => Wrap(
          runSpacing: 14,
          children: [
            for (final cat in categories)
              SizedBox(
                width: box.maxWidth / 4,
                child: Semantics(
                  button: true,
                  label: cat,
                  excludeSemantics: true,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(R.l),
                    onTap: () => push(context, CategoryPage(cat)),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Column(
                        children: [
                          Container(
                            width: 64,
                            height: 64,
                            decoration: BoxDecoration(color: c.goodBg, shape: BoxShape.circle),
                            child: Icon(_icons[cat], color: c.good, size: 30),
                          ),
                          const SizedBox(height: 6),
                          Text(_short[cat] ?? cat, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.body(c.ink, size: 12)),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            SizedBox(
              width: box.maxWidth / 4,
              child: Semantics(
                button: true,
                label: 'Deals',
                excludeSemantics: true,
                child: InkWell(
                  borderRadius: BorderRadius.circular(R.l),
                  onTap: () => push(context, const CategoryPage(dealsName)),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Column(
                      children: [
                        Container(
                          width: 64,
                          height: 64,
                          decoration: const BoxDecoration(gradient: limeGradient, shape: BoxShape.circle),
                          child: const Icon(Icons.local_offer_rounded, color: onLime, size: 28),
                        ),
                        const SizedBox(height: 6),
                        Text('Deals', style: T.body(c.ink, size: 12)),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

const _short = {'Safety & support': 'Support', 'Recovery & relief': 'Recovery'};
const dealsName = 'Super deals';

/// Discounted picks in their own band.
class _Deals extends StatelessWidget {
  const _Deals();
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final items = [for (final id in deals.keys) products.firstWhere((p) => p.id == id)];
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: S.edge),
      padding: const EdgeInsets.fromLTRB(16, 16, 0, 16),
      decoration: sq(gradient: fieldGradient, borderRadius: BorderRadius.circular(R.xl)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Row(
              children: [
                Expanded(child: Text('Super deals', style: T.h2(cream, size: 20))),
                TextButton(
                  onPressed: () => push(context, const CategoryPage(dealsName)),
                  child: Text('See all', style: T.title(lime, size: 14)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 150,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final p in items)
                  Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(R.l),
                      onTap: () => push(context, ProductPage(p)),
                      child: Container(
                        width: 128,
                        padding: const EdgeInsets.all(10),
                        decoration: sq(color: c.card, borderRadius: BorderRadius.circular(R.l)),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(gradient: limeGradient, borderRadius: BorderRadius.circular(R.full)),
                              child: Text('${offOf(p)}% off', style: T.label(onLime, size: 11)),
                            ),
                            Expanded(
                              child: Center(child: Icon(_icons[p.category], size: 40, color: c.good)),
                            ),
                            Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.title(c.ink, size: 13)),
                            Wrap(
                              spacing: 6,
                              children: [
                                Text('₹${money(p.price)}', style: T.title(c.ink, size: 14)),
                                Text('₹${money(deals[p.id]!)}', style: T.body(c.muted, size: 12).copyWith(decoration: TextDecoration.lineThrough)),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

int offOf(Product p) => deals[p.id] == null ? 0 : (100 - p.price * 100 / deals[p.id]!).round();

/// Every product in one category, or every deal.
class CategoryPage extends StatelessWidget {
  final String name;
  const CategoryPage(this.name, {super.key});
  @override
  Widget build(BuildContext context) {
    final items = name == dealsName
        ? [for (final id in deals.keys) products.firstWhere((p) => p.id == id)]
        : products.where((p) => p.category == name).toList();
    return SubPage(title: name, children: [const SizedBox(height: 8), _Grid(items)]);
  }
}

/// Products you saved for later.
class WishlistPage extends StatelessWidget {
  const WishlistPage({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final items = products.where((p) => s.wish.contains(p.id)).toList();
    return SubPage(
      title: 'Wishlist',
      children: [
        const SizedBox(height: 8),
        if (items.isEmpty) const Empty('Nothing saved yet', 'Tap the heart on a product to keep it here.') else _Grid(items),
      ],
    );
  }
}

/// Heart that saves a product.
class WishHeart extends StatelessWidget {
  final Product p;
  final double size;
  const WishHeart(this.p, {super.key, this.size = 22});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final on = s.wish.contains(p.id);
    return IconButton(
      tooltip: on ? 'Remove from wishlist' : 'Save to wishlist',
      onPressed: () {
        buzz();
        s.toggleWish(p.id);
      },
      icon: AnimatedSwitcher(
        duration: M.quick,
        transitionBuilder: (w, a) => ScaleTransition(scale: a, child: w),
        child: on
            ? Icon(Icons.favorite_rounded, key: const ValueKey(1), color: heart, size: size)
            : Icon(Icons.favorite_border_rounded, key: const ValueKey(0), color: context.c.ink, size: size),
      ),
    );
  }
}

class _Grid extends StatelessWidget {
  final List<Product> items;
  const _Grid(this.items);
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (_, box) => Wrap(
      spacing: 12,
      runSpacing: 18,
      children: [for (final p in items) SizedBox(width: (box.maxWidth - 12) / 2, child: _Tile(p))],
    ),
  );
}

class ProductArt extends StatelessWidget {
  final Product p;
  final double height;
  const ProductArt(this.p, {super.key, this.height = 140});
  @override
  Widget build(BuildContext context) => Container(
    height: height,
    width: double.infinity,
    decoration: sq(color: context.c.surface, borderRadius: BorderRadius.circular(R.l)),
    child: Icon(_icons[p.category], size: height * 0.42, color: context.c.ink.withValues(alpha: 0.75)),
  );
}

class _Tile extends StatelessWidget {
  final Product p;
  const _Tile(this.p);
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return InkWell(
      borderRadius: BorderRadius.circular(R.l),
      onTap: () => push(context, ProductPage(p)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Stack(
            children: [
              ProductArt(p),
              Positioned(top: 2, right: 2, child: WishHeart(p, size: 20)),
              if (deals[p.id] != null)
                Positioned(
                  left: 8,
                  top: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(gradient: limeGradient, borderRadius: BorderRadius.circular(R.full)),
                    child: Text('${offOf(p)}% off', style: T.label(onLime, size: 11)),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(p.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: T.title(c.ink)),
          Text(p.brand, style: T.body(c.muted, size: 13)),
          const SizedBox(height: 2),
          Text('₹${money(p.price)}', style: T.title(c.ink, size: 16)),
        ],
      ),
    );
  }
}

class ProductPage extends StatelessWidget {
  final Product p;
  const ProductPage(this.p, {super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final n = s.cart[p.id] ?? 0;
    return SubPage(
      title: p.category,
      actions: [WishHeart(p)],
      footer: n == 0
          ? Row(
              children: [
                Expanded(
                  child: AppButton(
                    'Reserve at Front Desk',
                    icon: Icons.storefront_rounded,
                    expand: true,
                    onTap: () {
                      s.addToCart(p.id);
                      s.say('${p.name} reserved for front desk pickup');
                    },
                  ),
                ),
              ],
            )
          : Row(
              children: [
                Stepper2(n, onChange: (d) => s.addToCart(p.id, d)),
                const SizedBox(width: 12),
                Expanded(
                  child: AppButton('Open bag', kind: Btn.dark, expand: true, onTap: () => push(context, const CartPage())),
                ),
              ],
            ),
      children: [
        const SizedBox(height: 8),
        ProductArt(p, height: 230),
        const SizedBox(height: 18),
        Row(
          children: [
            Tag('In stock · Front desk', bg: c.goodBg, fg: c.good),
            const SizedBox(width: 8),
            Tag('Member price'),
          ],
        ),
        const SizedBox(height: 8),
        Text(p.name, style: T.h1(c.ink)),
        Row(
          children: [
            Text('${p.brand}, ₹${money(p.price)}', style: T.title(c.muted)),
            if (deals[p.id] != null) ...[
              const SizedBox(width: 8),
              Text('₹${money(deals[p.id]!)}', style: T.body(c.muted, size: 13).copyWith(decoration: TextDecoration.lineThrough)),
              const SizedBox(width: 8),
              Tag('${offOf(p)}% off'),
            ],
          ],
        ),
        const SizedBox(height: 20),
        Panel(
          color: c.goodBg,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Why we picked this', style: T.title(c.good, size: 17)),
              const SizedBox(height: 3),
              Text(p.why, style: T.body(c.good, size: 15)),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Line(title: 'Good for', sub: p.suits),
        Line(title: 'Take care', sub: p.avoid),
        if (p.category == 'Supplements' || p.category == 'Nutrition')
          const Line(
            title: 'Checked before it goes on sale',
            sub: 'FSSAI licence, seal, batch, expiry and an authorised seller. Not done yet for this sample.',
          ),
        if (p.category == 'Recovery & relief') const Line(title: 'If pain lasts', sub: 'See a doctor before buying anything for it.'),
        const Line(title: 'Returns', sub: 'Unopened items within 7 days. Sample policy.', last: true),
      ],
    );
  }
}

class Stepper2 extends StatelessWidget {
  final int n;
  final ValueChanged<int> onChange;
  const Stepper2(this.n, {super.key, required this.onChange});
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      decoration: sq(color: c.surface, borderRadius: BorderRadius.circular(R.m)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: 'One less',
            onPressed: () => onChange(-1),
            icon: Icon(Icons.remove_rounded, color: c.ink),
          ),
          Text('$n', style: T.title(c.ink)),
          IconButton(
            tooltip: 'One more',
            onPressed: n >= 20 ? null : () => onChange(1),
            icon: Icon(Icons.add_rounded, color: c.ink),
          ),
        ],
      ),
    );
  }
}

class CartPage extends StatelessWidget {
  const CartPage({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    return SubPage(
      title: 'Your bag',
      footer: s.cart.isEmpty
          ? null
          : AppButton(
              'Place order, ₹${money(s.cartTotal)}',
              expand: true,
              icon: Icons.arrow_forward_rounded,
              onTap: () {
                s.checkout();
                Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const OrdersPage()));
              },
            ),
      children: [
        if (s.cart.isEmpty) const Empty('Your bag is empty', 'Products you add will wait here.'),
        for (final e in s.cart.entries)
          Line(
            title: s.product(e.key).name,
            sub: '₹${money(s.product(e.key).price * e.value)}',
            trail: Stepper2(e.value, onChange: (d) => s.addToCart(e.key, d)),
          ),
        if (s.cart.isNotEmpty) ...[const SizedBox(height: 16), Text('This is a demo. No payment is taken and nothing is shipped.', style: T.body(c.muted))],
      ],
    );
  }
}

class OrdersPage extends StatelessWidget {
  const OrdersPage({super.key});
  static const _steps = ['Ordered', 'Packed', 'On the way', 'Delivered'];
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    return SubPage(
      title: 'My orders',
      children: [
        if (s.myOrders.isEmpty) const Empty('No orders yet', 'Your orders and their delivery status appear here.'),
        for (final o in s.myOrders)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text(dateText(o.at), style: T.title(c.ink, size: 17))),
                      Text('₹${money(o.total)}', style: T.title(c.ink, size: 17)),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(o.items.entries.map((e) => '${e.value} × ${s.product(e.key).name}').join(', '), style: T.body(c.muted)),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      for (var i = 0; i < 4; i++)
                        Expanded(
                          child: Container(
                            height: 6,
                            margin: EdgeInsets.only(right: i == 3 ? 0 : 4),
                            decoration: BoxDecoration(color: i <= s.orderStep(o) ? c.good : c.surface, borderRadius: BorderRadius.circular(3)),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(child: Text(o.returnAsked ? 'Return requested' : _steps[s.orderStep(o)], style: T.title(o.returnAsked ? c.warm : c.good))),
                      if (!o.returnAsked) AppButton('Return', small: true, kind: Btn.outline, onTap: () => s.askReturn(o)),
                    ],
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
