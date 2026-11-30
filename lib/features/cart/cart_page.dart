import 'package:material_ui/material_ui.dart';

import '../../core/cart_controller.dart';

class CartPage extends StatelessWidget {
  const CartPage({super.key});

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
                            color: Color(0xFF4A2B20),
                            fontSize: 20,
                            fontWeight: FontWeight.w900)),
                    SizedBox(height: 7),
                    Text(
                      'Keşfet bölümünden bir waffle seçerek başlayabilirsin.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Color(0xFF8D7667)),
                    ),
                  ],
                ),
              ),
            );
          }
          return ListView(
            padding: const EdgeInsets.all(18),
            children: [
              Card(
                child: ListTile(
                  leading: const Icon(Icons.storefront_outlined,
                      color: Color(0xFFD58A3A)),
                  title: Text(items.first.businessName,
                      style: const TextStyle(
                          color: Color(0xFF4A2B20),
                          fontWeight: FontWeight.w800)),
                  trailing: const TextButton(
                    onPressed: CartController.clear,
                    child: const Text('Temizle'),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              ...items.map((item) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Card(
                      child: ListTile(
                        title: Text(item.productName,
                            style: const TextStyle(
                                color: Color(0xFF4A2B20),
                                fontWeight: FontWeight.w800)),
                        subtitle: item.selectedOptions.isEmpty
                            ? null
                            : Text(item.selectedOptions.join(' · ')),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text('${item.unitPrice.toStringAsFixed(2)} ₺',
                                style: const TextStyle(
                                    color: Color(0xFF80502F),
                                    fontWeight: FontWeight.w800)),
                            IconButton(
                              onPressed: () => CartController.remove(item.id),
                              icon: const Icon(Icons.delete_outline),
                            ),
                          ],
                        ),
                      ),
                    ),
                  )),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      const Text('Ara toplam',
                          style: TextStyle(color: Color(0xFF8D7667))),
                      const Spacer(),
                      Text(
                        '${CartController.subtotal.toStringAsFixed(2)} ₺',
                        style: const TextStyle(
                            color: Color(0xFF4A2B20),
                            fontSize: 20,
                            fontWeight: FontWeight.w900),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Teslimat bilgileri ve sipariş onayı bir sonraki aşamada eklenecek.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Color(0xFF8D7667), fontSize: 12),
              ),
            ],
          );
        },
      ),
    );
  }
}
