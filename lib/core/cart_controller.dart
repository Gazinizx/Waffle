import 'package:material_ui/material_ui.dart';

class CartLine {
  const CartLine({
    required this.id,
    required this.businessId,
    required this.businessName,
    required this.productId,
    required this.productName,
    this.imageUrl,
    required this.unitPrice,
    required this.quantity,
    required this.selectedOptions,
    required this.selectedOptionIds,
  });

  final String id;
  final String businessId;
  final String businessName;
  final String productId;
  final String productName;
  final String? imageUrl;
  final double unitPrice;
  final int quantity;
  final List<String> selectedOptions;
  final List<String> selectedOptionIds;

  double get total => unitPrice * quantity;

  CartLine copyWith({int? quantity}) => CartLine(
        id: id,
        businessId: businessId,
        businessName: businessName,
        productId: productId,
        productName: productName,
        imageUrl: imageUrl,
        unitPrice: unitPrice,
        quantity: quantity ?? this.quantity,
        selectedOptions: selectedOptions,
        selectedOptionIds: selectedOptionIds,
      );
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

  static void changeQuantity(String id, int quantity) {
    if (quantity < 1) {
      remove(id);
      return;
    }
    if (quantity > 50) return;
    items.value = items.value
        .map((item) => item.id == id ? item.copyWith(quantity: quantity) : item)
        .toList();
  }

  static void clear() => items.value = [];
  static double get subtotal =>
      items.value.fold(0, (total, item) => total + item.total);
  static String? get businessId =>
      items.value.isEmpty ? null : items.value.first.businessId;
}
