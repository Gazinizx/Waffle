import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

  int get _totalKurus => (unitPrice * 100).round() * quantity;
  double get total => _totalKurus / 100;

  bool get _isValid =>
      id.isNotEmpty &&
      businessId.isNotEmpty &&
      productId.isNotEmpty &&
      unitPrice.isFinite &&
      unitPrice >= 0 &&
      quantity > 0 &&
      quantity <= 50;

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

  Map<String, dynamic> toJson() => {
    'id': id,
    'business_id': businessId,
    'business_name': businessName,
    'product_id': productId,
    'product_name': productName,
    'image_url': imageUrl,
    'unit_price': unitPrice,
    'quantity': quantity,
    'selected_options': selectedOptions,
    'selected_option_ids': selectedOptionIds,
  };

  factory CartLine.fromJson(Map<String, dynamic> json) => CartLine(
    id: json['id'] as String,
    businessId: json['business_id'] as String,
    businessName: json['business_name'] as String,
    productId: json['product_id'] as String,
    productName: json['product_name'] as String,
    imageUrl: json['image_url'] as String?,
    unitPrice: (json['unit_price'] as num).toDouble(),
    quantity: json['quantity'] as int,
    selectedOptions: (json['selected_options'] as List<dynamic>)
        .map((value) => value as String)
        .toList(),
    selectedOptionIds: (json['selected_option_ids'] as List<dynamic>)
        .map((value) => value as String)
        .toList(),
  );
}

abstract final class CartController {
  static const _storageKey = 'wafflecim_customer_cart_v1';

  static final ValueNotifier<List<CartLine>> items =
      ValueNotifier<List<CartLine>>([]);
  static SharedPreferences? _preferences;
  static Future<void> _writeQueue = Future<void>.value();

  /// Restores the customer's cart before the app displays its first screen.
  static Future<void> initialize() async {
    await _writeQueue;
    items.value = [];
    try {
      _preferences = await SharedPreferences.getInstance();
      final stored = _preferences!.get(_storageKey);
      if (stored == null) return;
      final decoded = jsonDecode(stored as String) as List<dynamic>;
      final restored = decoded
          .map((entry) => CartLine.fromJson(entry as Map<String, dynamic>))
          .toList();
      final ids = <String>{};
      if (restored.isNotEmpty &&
          restored.every(
            (item) =>
                item._isValid &&
                ids.add(item.id) &&
                item.businessId == restored.first.businessId,
          )) {
        items.value = restored;
        return;
      }
    } catch (_) {
      // An unreadable local cache must not prevent launching the app.
    }
    clear();
    await flushPendingWrites();
  }

  static void _persist() {
    final snapshot = items.value.isEmpty
        ? null
        : jsonEncode(items.value.map((item) => item.toJson()).toList());
    _writeQueue = _writeQueue
        .then((_) async {
          final preferences = _preferences ??=
              await SharedPreferences.getInstance();
          if (snapshot == null) {
            await preferences.remove(_storageKey);
          } else {
            await preferences.setString(_storageKey, snapshot);
          }
        })
        .catchError((Object error, StackTrace stackTrace) {
          debugPrint('Wafflecim cart could not be saved: $error');
        });
  }

  static Future<void> flushPendingWrites() => _writeQueue;

  static bool add(CartLine item) {
    if (!item._isValid ||
        items.value.any(
          (line) => line.id == item.id || line.businessId != item.businessId,
        )) {
      return false;
    }
    items.value = [...items.value, item];
    _persist();
    return true;
  }

  static void remove(String id) {
    items.value = items.value.where((item) => item.id != id).toList();
    _persist();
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
    _persist();
  }

  static void clear() {
    items.value = [];
    _persist();
  }

  static double get subtotal =>
      items.value.fold<int>(0, (total, item) => total + item._totalKurus) / 100;
  static String? get businessId =>
      items.value.isEmpty ? null : items.value.first.businessId;
}
