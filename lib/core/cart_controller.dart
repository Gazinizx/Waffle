import 'package:material_ui/material_ui.dart';

class CartLine {
  const CartLine({
    required this.id,
    required this.businessId,
    required this.businessName,
    required this.productId,
    required this.productName,
    required this.unitPrice,
    required this.selectedOptions,
  });

  final String id;
  final String businessId;
  final String businessName;
  final String productId;
  final String productName;
  final double unitPrice;
  final List<String> selectedOptions;
}

abstract final class CartController {
  static final ValueNotifier<List<CartLine>> items =
      ValueNotifier<List<CartLine>>([]);

  static bool add(CartLine item) {
    if (items.value.isNotEmpty &&
        items.value.first.businessId != item.businessId) {
      return false;
    }
    items.value = [...items.value, item];
    return true;
  }

  static void remove(String id) {
    items.value = items.value.where((item) => item.id != id).toList();
  }

  static void clear() => items.value = [];

  static double get subtotal =>
      items.value.fold(0, (total, item) => total + item.unitPrice);
}
