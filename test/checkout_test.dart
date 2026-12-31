import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:wafflecim/core/cart_controller.dart';
import 'package:wafflecim/features/checkout/checkout_page.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final orders = <Map<String, dynamic>>[];
  var failLoad = false;
  var minimum = 0;
  var productPrice = 95;
  var couponChecks = 0;
  late Completer<http.Response> orderResponse;

  http.Response json(http.Request request, Object data) => http.Response(
    jsonEncode(data),
    200,
    request: request,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
      url: 'https://checkout.example.invalid',
      publishableKey: 'test-only',
      debug: false,
      authOptions: const FlutterAuthClientOptions(
        localStorage: EmptyLocalStorage(),
        autoRefreshToken: false,
        detectSessionInUri: false,
      ),
      httpClient: MockClient((request) async {
        switch (request.url.pathSegments.last) {
          case 'token':
            return json(request, {
              'user': {'id': 'customer'},
              'access_token': 'test-only',
              'token_type': 'bearer',
              'refresh_token': 'test-only',
            });
          case 'businesses':
            if (failLoad) return http.Response('{}', 400);
            return json(request, {
              'name': 'Dondurma Evi',
              'delivery_enabled': true,
              'delivery_latitude': 38.71,
              'delivery_longitude': 35.48,
              'minimum_order': 50,
            });
          case 'products':
            return json(request, [
              {'id': 'product', 'price': productPrice, 'stock_quantity': 2},
            ]);
          case 'product_option_choices':
            return json(request, [
              {'id': 'option', 'extra_price': 5},
            ]);
          case 'customer_addresses':
            return json(request, [
              {
                'id': 'home',
                'label': 'Ev',
                'city': 'Kayseri',
                'district': 'Talas',
                'neighborhood': 'Yenidoğan',
                'address_line': 'Örnek Sokak 1',
                'latitude': 38.71,
                'longitude': 35.48,
                'recipient_name': 'Ada Test',
                'phone': '05000000000',
                'is_default': true,
              },
            ]);
          case 'delivery_zones':
            return json(request, [
              {
                'city': 'Kayseri',
                'district': 'Talas',
                'neighborhoods': ['Yenidoğan'],
                'radius_km': 5,
                'estimated_delivery_minutes': 30,
                'delivery_fee': 20,
                'minimum_order': minimum,
              },
            ]);
          case 'coupons':
            return json(request, [
              {'code': 'TATLI', 'discount_type': 'fixed', 'discount_value': 30},
            ]);
          case 'validate_customer_coupon':
            couponChecks++;
            return json(request, {'valid': true, 'discount': 30});
          case 'create_order_with_discounts':
            orders.add(jsonDecode(request.body) as Map<String, dynamic>);
            final response = await orderResponse.future;
            return http.Response(
              response.body,
              response.statusCode,
              request: request,
              headers: response.headers,
            );
          case 'send-order-notification':
            return http.Response('{}', 500);
          case 'orders':
            return json(request, {
              'order_number': 123,
              'coupon_code_snapshot': 'TATLI',
              'coupon_discount': 30,
              'total': 190,
            });
          default:
            throw StateError(request.url.path);
        }
      }),
    );
    await Supabase.instance.client.auth.signInWithPassword(
      email: 'sample@example.invalid',
      password: 'test-only',
    );
  });

  tearDownAll(() async => Supabase.instance.dispose());

  setUp(() {
    failLoad = false;
    minimum = 0;
    productPrice = 95;
    couponChecks = 0;
    orders.clear();
    CartController.items.value = [
      const CartLine(
        id: 'line',
        businessId: 'store',
        businessName: 'Dondurma Evi',
        productId: 'product',
        productName: 'Sütlü',
        unitPrice: 100,
        quantity: 2,
        selectedOptions: ['Külah'],
        selectedOptionIds: ['option'],
      ),
    ];
  });

  Future<void> open(WidgetTester tester) async {
    orderResponse = Completer();
    tester.view.physicalSize = const Size(320, 580);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: CheckoutPage()));
    await tester.pumpAndSettle();
  }

  testWidgets(
    'retry selects the saved address and submits exactly once after coupon review',
    (tester) async {
      failLoad = true;
      await open(tester);
      failLoad = false;
      await tester.tap(find.text('Yeniden dene'));
      await tester.pumpAndSettle();
      expect(find.text('Ada Test · 05000000000'), findsOneWidget);
      expect(find.text('Siparişi onayla · 220,00 ₺'), findsOneWidget);
      final coupon = find.textContaining('TATLI ·');
      await tester.drag(find.byType(ListView), const Offset(0, -320));
      await tester.pumpAndSettle();
      await tester.tap(coupon.hitTestable());
      await tester.pumpAndSettle();
      expect(couponChecks, 1);
      expect(orders, isEmpty);
      final confirm = find.text('Siparişi onayla · 190,00 ₺');
      await tester.tap(confirm);
      await tester.tap(confirm);
      await tester.pump();
      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(orders, hasLength(1));
      expect(orders.single['p_coupon_code'], 'TATLI');
      expect(orders.single['p_address_id'], 'home');
      expect(orders.single['p_customer_phone'], '05000000000');
      expect(orders.single['p_items'], [
        {
          'product_id': 'product',
          'quantity': 2,
          'option_ids': ['option'],
        },
      ]);
      orderResponse.complete(http.Response(jsonEncode('new-order'), 200));
      await tester.pumpAndSettle();
      expect(CartController.items.value, isEmpty);
      expect(find.text('Sipariş numaran: #123'), findsOneWidget);
      expect(find.text('Siparişimi takip et'), findsOneWidget);
    },
  );

  testWidgets('delivery fee does not count towards the zone minimum', (
    tester,
  ) async {
    minimum = 210;
    await open(tester);
    expect(find.textContaining('10,00 ₺ daha ekle'), findsOneWidget);
    expect(find.textContaining('Siparişi onayla'), findsNothing);
    expect(orders, isEmpty);
  });

  testWidgets('stale menu prices cannot be silently charged', (tester) async {
    productPrice = 150;
    await open(tester);
    await tester.tap(find.textContaining('Siparişi onayla'));
    await tester.pumpAndSettle();
    expect(find.textContaining('fiyatı değişti'), findsOneWidget);
    expect(orders, isEmpty);
    expect(CartController.items.value, hasLength(1));
  });

  testWidgets('uncertain response prompts order review without resubmission', (
    tester,
  ) async {
    await open(tester);
    await tester.tap(find.textContaining('Siparişi onayla'));
    await tester.pump();
    orderResponse.complete(http.Response('{}', 503));
    await tester.pumpAndSettle();
    expect(orders, hasLength(1));
    expect(
      find.textContaining('Sipariş sonucunu doğrulayamadık'),
      findsOneWidget,
    );
    expect(find.textContaining('Siparişi onayla'), findsNothing);
    expect(CartController.items.value, hasLength(1));
  });
}
