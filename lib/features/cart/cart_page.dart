import 'package:material_ui/material_ui.dart';

import '../../core/dessert_art.dart';

import '../../core/presentation.dart';

import '../../core/backend.dart';
import '../../core/cart_controller.dart';
import '../../core/money.dart';
import '../../core/user_access.dart';
import '../auth/auth_page.dart';
import '../checkout/checkout_page.dart';

class CartPage extends StatefulWidget {
  const CartPage({this.onExplore, super.key});
  final VoidCallback? onExplore;

  @override
  State<CartPage> createState() => _CartPageState();
}

class _CartPageState extends State<CartPage> {
  bool _busy = false;

  Future<void> _continue() async {
    if (_busy || !Backend.isInitialized) return;
    setState(() => _busy = true);
    final navigator = Navigator.of(context);
    try {
      if (Backend.client.auth.currentUser == null) {
        final loggedIn = await navigator.push<bool>(
          MaterialPageRoute(builder: (_) => const AuthPage()),
        );
        if (loggedIn != true || Backend.client.auth.currentUser == null) return;
        // Signing in rebuilds the tab while the root navigator stays mounted.
        final access = await UserAccess.resolve();
        if (access.role != AppRole.customer ||
            !navigator.mounted ||
            navigator.canPop() && !mounted) {
          return;
        }
      }
      if (navigator.mounted &&
          Backend.client.auth.currentUser != null &&
          CartController.items.value.isNotEmpty) {
        await navigator.push<void>(
          MaterialPageRoute(builder: (_) => const CheckoutPage()),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Sipariş ekranı açılamadı. Tekrar dene.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _clear() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        scrollable: true,
        title: const DialogHeading(
          Icons.delete_sweep_outlined,
          Text('Sepet boşaltılsın mı?'),
          caution: true,
        ),
        content: const Text('Sepetindeki tüm ürünler kaldırılacak.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Boşalt'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) CartController.clear();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<List<CartLine>>(
    valueListenable: CartController.items,
    builder: (context, items, _) => Scaffold(
      appBar: AppBar(
        title: const Text('Sepetim'),
        actions: [
          if (items.isNotEmpty)
            IconButton(
              tooltip: 'Sepeti boşalt',
              icon: const Icon(Icons.delete_sweep_outlined),
              onPressed: _busy ? null : _clear,
            ),
        ],
      ),
      body: items.isEmpty
          ? Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(26),
                child: Column(
                  children: [
                    const CircleAvatar(
                      radius: 44,
                      backgroundColor: Color(0xFFFFE4EB),
                      child: Icon(
                        Icons.shopping_bag_outlined,
                        size: 42,
                        color: Color(0xFFB62651),
                      ),
                    ),
                    const SizedBox(height: 18),
                    const Text(
                      'Sepetin henüz boş',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Beğendiğin tatlıları sepetine eklediğinde burada görebilirsin.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 20),
                    FilledButton.icon(
                      onPressed:
                          widget.onExplore ?? () => Navigator.maybePop(context),
                      icon: const Icon(Icons.storefront_outlined),
                      label: const Text('Tatlıları keşfet'),
                    ),
                  ],
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 18),
              children: [
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.storefront_rounded),
                  title: Text(
                    items.first.businessName,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  subtitle: Text(
                    '${items.fold<int>(0, (n, item) => n + item.quantity)} ürün',
                  ),
                ),
                for (final item in items) _CartItem(item: item),
                const SizedBox(height: 6),
                const Text(
                  'Teslimat ücreti ve indirimler bir sonraki adımda hesaplanır.',
                  style: TextStyle(color: Color(0xFF765160), fontSize: 13),
                ),
              ],
            ),
      bottomNavigationBar: items.isEmpty
          ? null
          : SafeArea(
              top: false,
              child: ColoredBox(
                color: Colors.white,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 10,
                        children: [
                          const Text('Ara toplam'),
                          Text(
                            formatLira(CartController.subtotal),
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      FilledButton.icon(
                        onPressed: _busy ? null : _continue,
                        label: const Text('Teslimata geç'),
                        icon: const Icon(Icons.arrow_forward_rounded),
                        iconAlignment: IconAlignment.end,
                      ),
                    ],
                  ),
                ),
              ),
            ),
    ),
  );
}

class _CartItem extends StatelessWidget {
  const _CartItem({required this.item});
  final CartLine item;

  @override
  Widget build(BuildContext context) {
    final fallback = DessertArt(item.productName);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: SizedBox.square(
                    dimension: 60,
                    child: item.imageUrl?.isNotEmpty == true
                        ? Image.network(
                            item.imageUrl!,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => fallback,
                          )
                        : fallback,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.productName,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                        ),
                      ),
                      if (item.selectedOptions.isNotEmpty)
                        Text(
                          item.selectedOptions.join(' · '),
                          style: const TextStyle(
                            color: Color(0xFF765160),
                            fontSize: 13,
                          ),
                        ),
                      Text(
                        '${formatLira(item.unitPrice)} / adet',
                        style: const TextStyle(fontSize: 13),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Ürünü kaldır',
                  onPressed: () => CartController.remove(item.id),
                  icon: const Icon(Icons.delete_outline_rounded),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF0F3),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'Adedi azalt',
                        onPressed: item.quantity <= 1
                            ? null
                            : () => CartController.changeQuantity(
                                item.id,
                                item.quantity - 1,
                              ),
                        icon: const Icon(Icons.remove_rounded),
                      ),
                      Text(
                        '${item.quantity}',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      IconButton(
                        tooltip: 'Adedi artır',
                        onPressed: item.quantity >= 50
                            ? null
                            : () => CartController.changeQuantity(
                                item.id,
                                item.quantity + 1,
                              ),
                        icon: const Icon(Icons.add_rounded),
                      ),
                    ],
                  ),
                ),
                Text(
                  formatLira(item.total),
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
