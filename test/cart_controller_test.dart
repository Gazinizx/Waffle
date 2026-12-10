import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wafflecim/core/cart_controller.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('restores and persists cart contents and selected options', () async {
    final storedCart = [
      {
        'id': 'line-1',
        'business_id': 'business-1',
        'business_name': 'Waffle Evi',
        'product_id': 'product-1',
        'product_name': 'Çilekli Waffle',
        'image_url': 'https://example.com/waffle.jpg',
        'unit_price': 180.0,
        'quantity': 2,
        'selected_options': ['Bitter çikolata', 'Çilek'],
        'selected_option_ids': ['option-1', 'option-2'],
      }
    ];
    SharedPreferences.setMockInitialValues({
      'wafflecim_customer_cart_v1': jsonEncode(storedCart),
    });

    await CartController.initialize();

    expect(CartController.items.value, hasLength(1));
    expect(CartController.items.value.single.quantity, 2);
    expect(CartController.items.value.single.selectedOptions,
        ['Bitter çikolata', 'Çilek']);
    expect(CartController.subtotal, 360);
    expect(CartController.businessId, 'business-1');

    final added = CartController.add(const CartLine(
      id: 'line-2',
      businessId: 'business-1',
      businessName: 'Waffle Evi',
      productId: 'product-2',
      productName: 'Muzlu Waffle',
      unitPrice: 120,
      quantity: 1,
      selectedOptions: ['Sütlü çikolata'],
      selectedOptionIds: ['option-3'],
    ));
    expect(added, isTrue);
    CartController.changeQuantity('line-2', 3);
    await CartController.flushPendingWrites();

    final preferences = await SharedPreferences.getInstance();
    final persisted = jsonDecode(
        preferences.getString('wafflecim_customer_cart_v1')!) as List<dynamic>;
    expect(persisted, hasLength(2));
    expect(persisted[1]['quantity'], 3);
    expect(persisted[1]['selected_option_ids'], ['option-3']);

    expect(
      CartController.add(const CartLine(
        id: 'line-3',
        businessId: 'different-business',
        businessName: 'Başka İşletme',
        productId: 'product-3',
        productName: 'Krep',
        unitPrice: 90,
        quantity: 1,
        selectedOptions: [],
        selectedOptionIds: [],
      )),
      isFalse,
    );

    CartController.clear();
    await CartController.flushPendingWrites();
    expect(preferences.containsKey('wafflecim_customer_cart_v1'), isFalse);
  });
}
