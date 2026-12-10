import 'package:material_ui/material_ui.dart';

import '../../core/backend.dart';
import '../../core/cart_controller.dart';
import '../auth/auth_page.dart';
import '../checkout/checkout_page.dart';

class CartPage extends StatelessWidget {
  const CartPage({super.key});

  Future<void> _continue(BuildContext context) async {
    if (Backend.client.auth.currentUser == null) {
      await Navigator.of(context).push<bool>(
        MaterialPageRoute(builder: (_) => const AuthPage()),
      );
      if (Backend.client.auth.currentUser == null) return;
    }
    if (CartController.items.value.isNotEmpty && context.mounted) {
      await Navigator.of(context).push<void>(
        MaterialPageRoute(builder: (_) => const CheckoutPage()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Sepetim')),
      body: ValueListenableBuilder<List<CartLine>>(
        valueListenable: CartController.items,
        builder: (context, items, _) {
          if (items.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.shopping_bag_outlined,
                        size: 58, color: Color(0xFFD58A3A)),
                    SizedBox(height: 14),
                    Text('Sepetin henüz boş',
                        style: TextStyle(
                            color: Color(0xFFF7F0E8),
                            fontSize: 20,
                            fontWeight: FontWeight.w900)),
                    SizedBox(height: 7),
                    Text(
                      'Keşfet bölümünden bir waffle seçerek başlayabilirsin.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Color(0xFFB8A99B)),
                    ),
                  ],
                ),
              ),
            );
          }
          return Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(18),
                  children: [
                    Card(
                      child: ListTile(
                        leading: const Icon(Icons.storefront_outlined,
                            color: Color(0xFFD58A3A)),
                        title: Text(items.first.businessName,
                            style: const TextStyle(
                                color: Color(0xFFF7F0E8),
                                fontWeight: FontWeight.w800)),
                        trailing: const TextButton(
                          onPressed: CartController.clear,
                          child: Text('Temizle'),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    ...items.map((item) => Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Card(
                            child: Padding(
                              padding: const EdgeInsets.all(13),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(11),
                                        child: SizedBox(
                                          width: 62,
                                          height: 62,
                                          child: item.imageUrl == null || item.imageUrl!.isEmpty
                                              ? const ColoredBox(
                                                  color: Color(0xFF21130B),
                                                  child: Icon(Icons.icecream_rounded,
                                                      color: Color(0xFFFF9818)),
                                                )
                                              : Image.network(
                                                  item.imageUrl!,
                                                  fit: BoxFit.cover,
                                                  errorBuilder: (_, __, ___) =>
                                                      const ColoredBox(
                                                    color: Color(0xFF21130B),
                                                    child: Icon(Icons.icecream_rounded,
                                                        color: Color(0xFFFF9818)),
                                                  ),
                                                ),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Text(item.productName,
                                            style: const TextStyle(
                                                color: Color(0xFFF7F0E8),
                                                fontWeight: FontWeight.w800)),
                                      ),
                                      IconButton(
                                        onPressed: () =>
                                            CartController.remove(item.id),
                                        icon: const Icon(Icons.delete_outline),
                                      ),
                                    ],
                                  ),
                                  if (item.selectedOptions.isNotEmpty)
                                    Text(item.selectedOptions.join(' · '),
                                        style: const TextStyle(
                                            color: Color(0xFFB8A99B),
                                            fontSize: 11)),
                                  const SizedBox(height: 8),
                                  Row(
                                    children: [
                                      IconButton(
                                        visualDensity: VisualDensity.compact,
                                        onPressed: () =>
                                            CartController.changeQuantity(
                                                item.id, item.quantity - 1),
                                        icon: const Icon(
                                            Icons.remove_circle_outline),
                                      ),
                                      Text(item.quantity.toString(),
                                          style: const TextStyle(
                                              fontWeight: FontWeight.w800)),
                                      IconButton(
                                        visualDensity: VisualDensity.compact,
                                        onPressed: item.quantity >= 50
                                            ? null
                                            : () => CartController.changeQuantity(
                                                item.id, item.quantity + 1),
                                        icon: const Icon(
                                            Icons.add_circle_outline),
                                      ),
                                      const Spacer(),
                                      Text('${item.total.toStringAsFixed(2)} ₺',
                                          style: const TextStyle(
                                              color: Color(0xFFF7F0E8),
                                              fontWeight: FontWeight.w900)),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        )),
                  ],
                ),
              ),
              SafeArea(
                top: false,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(18, 12, 18, 16),
                  decoration: const BoxDecoration(
                    color: const Color(0xFF100D0B),
                    border: Border(
                        top: BorderSide(color: Color(0xFF3B281B))),
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          const Text('Ara toplam',
                              style: TextStyle(color: Color(0xFFB8A99B))),
                          const Spacer(),
                          Text(
                            '${CartController.subtotal.toStringAsFixed(2)} ₺',
                            style: const TextStyle(
                                color: Color(0xFFF7F0E8),
                                fontSize: 20,
                                fontWeight: FontWeight.w900),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          onPressed: () => _continue(context),
                          child: const Padding(
                            padding: EdgeInsets.symmetric(vertical: 12),
                            child: Text('Siparişi tamamla'),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
