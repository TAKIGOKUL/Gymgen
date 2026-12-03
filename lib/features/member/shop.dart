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
  String _q = '', _cat = 'All', _brand = 'All brands';

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final q = _q.trim().toLowerCase();
    final found = products.where((p) =>
        (_cat == 'All' || p.category == _cat) &&
        (_brand == 'All brands' || p.brand == _brand) &&
        '${p.name} ${p.brand} ${p.category}'.toLowerCase().contains(q)).toList();
    final brands = {for (final p in products) p.brand}.toList()..sort();
    return TabPage(
      title: 'Shop',
      over: 'Hand-picked by GymGen',
      actions: [
        RoundIcon(Icons.receipt_long_outlined, tip: 'My orders', onTap: () => push(context, const OrdersPage())),
        RoundIcon(Icons.shopping_bag_outlined, tip: 'Bag', badge: s.cartCount, onTap: () => push(context, const CartPage())),
      ],
      below: ChoiceRow(options: [for (final x in ['All', ...categories]) (x, x)], value: _cat, onChanged: (v) => setState(() => _cat = v)),
      children: [
        Padding(
          padding: pad,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 10),
              Row(children: [
                Expanded(child: TextField(onChanged: (v) => setState(() => _q = v), decoration: InputDecoration(hintText: 'Search the shop', prefixIcon: Icon(Icons.search_rounded, color: c.muted)))),
                const SizedBox(width: 8),
                PopupMenuButton<String>(
                  tooltip: 'Filter by brand',
                  color: c.card,
                  onSelected: (v) => setState(() => _brand = v),
                  itemBuilder: (_) => [for (final b in ['All brands', ...brands]) PopupMenuItem(value: b, child: Text(b, style: T.title(c.ink, size: 14)))],
                  child: Container(
                    width: 50, height: 50,
                    decoration: BoxDecoration(color: _brand == 'All brands' ? c.surface : c.ink, borderRadius: BorderRadius.circular(14)),
                    child: Icon(Icons.tune_rounded, color: _brand == 'All brands' ? c.ink : c.bg),
                  ),
                ),
              ]),
              if (_brand != 'All brands')
                Padding(padding: const EdgeInsets.only(top: 10), child: Choice('$_brand  ×', on: true, onTap: () => setState(() => _brand = 'All brands'))),
              const SizedBox(height: 12),
              Text('Sample products for the demo. Nothing here is on sale yet.', style: T.body(c.muted, size: 13)),
              const SizedBox(height: 12),
              if (found.isEmpty) const Empty('Nothing matches', 'Try another word, section or brand.'),
              LayoutBuilder(
                builder: (_, box) => Wrap(
                  spacing: 12,
                  runSpacing: 18,
                  children: [for (final p in found) SizedBox(width: (box.maxWidth - 12) / 2, child: _Tile(p))],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class ProductArt extends StatelessWidget {
  final Product p;
  final double height;
  const ProductArt(this.p, {super.key, this.height = 140});
  @override
  Widget build(BuildContext context) => Container(
    height: height,
    width: double.infinity,
    decoration: BoxDecoration(color: context.c.surface, borderRadius: BorderRadius.circular(18)),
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
      borderRadius: BorderRadius.circular(18),
      onTap: () => push(context, ProductPage(p)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        ProductArt(p),
        const SizedBox(height: 8),
        Text(p.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: T.title(c.ink)),
        Text(p.brand, style: T.body(c.muted, size: 13)),
        const SizedBox(height: 2),
        Text('₹${money(p.price)}', style: T.title(c.ink, size: 16)),
      ]),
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
      footer: n == 0
          ? AppButton('Add to bag, ₹${money(p.price)}', icon: Icons.shopping_bag_outlined, expand: true, onTap: () => s.addToCart(p.id))
          : Row(children: [
              Stepper2(n, onChange: (d) => s.addToCart(p.id, d)),
              const SizedBox(width: 12),
              Expanded(child: AppButton('Open bag', kind: Btn.dark, expand: true, onTap: () => push(context, const CartPage()))),
            ]),
      children: [
        const SizedBox(height: 8),
        ProductArt(p, height: 230),
        const SizedBox(height: 18),
        Text(p.name, style: T.h1(c.ink)),
        Text('${p.brand}, ₹${money(p.price)}', style: T.title(c.muted)),
        const SizedBox(height: 20),
        Panel(
          color: c.goodBg,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Why we picked this', style: T.title(c.good, size: 17)),
            const SizedBox(height: 3),
            Text(p.why, style: T.body(c.good, size: 15)),
          ]),
        ),
        const SizedBox(height: 8),
        Line(title: 'Good for', sub: p.suits),
        Line(title: 'Take care', sub: p.avoid),
        if (p.category == 'Supplements' || p.category == 'Nutrition') const Line(title: 'Expiry and batch', sub: 'Shown here for each batch once real stock is added'),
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
      decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(14)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        IconButton(tooltip: 'One less', onPressed: () => onChange(-1), icon: Icon(Icons.remove_rounded, color: c.ink)),
        Text('$n', style: T.title(c.ink)),
        IconButton(tooltip: 'One more', onPressed: n >= 20 ? null : () => onChange(1), icon: Icon(Icons.add_rounded, color: c.ink)),
      ]),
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
          : AppButton('Place demo order, ₹${money(s.cartTotal)}', expand: true, icon: Icons.arrow_forward_rounded, onTap: () {
              s.checkout();
              Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const OrdersPage()));
            }),
      children: [
        if (s.cart.isEmpty) const Empty('Your bag is empty', 'Products you add will wait here.'),
        for (final e in s.cart.entries)
          Line(title: s.product(e.key).name, sub: '₹${money(s.product(e.key).price * e.value)}', trail: Stepper2(e.value, onChange: (d) => s.addToCart(e.key, d))),
        if (s.cart.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text('This is a demo. No payment is taken and nothing is shipped.', style: T.body(c.muted)),
        ],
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
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [Expanded(child: Text(dateText(o.at), style: T.title(c.ink, size: 17))), Text('₹${money(o.total)}', style: T.title(c.ink, size: 17))]),
                const SizedBox(height: 4),
                Text(o.items.entries.map((e) => '${e.value} × ${s.product(e.key).name}').join(', '), style: T.body(c.muted)),
                const SizedBox(height: 14),
                Row(children: [
                  for (var i = 0; i < 4; i++)
                    Expanded(child: Container(height: 6, margin: EdgeInsets.only(right: i == 3 ? 0 : 4), decoration: BoxDecoration(color: i <= s.orderStep(o) ? c.good : c.surface, borderRadius: BorderRadius.circular(3)))),
                ]),
                const SizedBox(height: 8),
                Row(children: [
                  Expanded(child: Text(o.returnAsked ? 'Return requested' : _steps[s.orderStep(o)], style: T.title(o.returnAsked ? c.accent : c.good))),
                  if (!o.returnAsked) AppButton('Return', small: true, kind: Btn.outline, onTap: () => s.askReturn(o)),
                ]),
              ]),
            ),
          ),
      ],
    );
  }
}
