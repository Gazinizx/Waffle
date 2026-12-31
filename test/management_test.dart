import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:wafflecim/features/admin/business_admin_page.dart';
import 'package:wafflecim/features/business/business_reviews_page.dart';
import 'package:wafflecim/features/business/business_dashboard_page.dart';
import 'package:wafflecim/features/business/business_categories_management_page.dart';
import 'package:wafflecim/features/business/product_options_management_page.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final paths = <String>[];

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
      url: 'https://management.example.invalid',
      publishableKey: 'test-only',
      debug: false,
      authOptions: const FlutterAuthClientOptions(
        localStorage: EmptyLocalStorage(),
        autoRefreshToken: false,
        detectSessionInUri: false,
      ),
      httpClient: MockClient((request) async {
        final table = request.url.pathSegments.last;
        paths.add(table);
        const review = {
          'rating': 5,
          'comment': 'Çok güzel.',
          'created_at': '2026-12-04T08:00:00Z',
        };
        const business = {
          'name': 'İşletme',
          'district': 'Talas',
          'status': 'active',
          'id': 'store',
        };
        final Object data = switch (table) {
          'business_applications' => [
            {'business_name': 'Çilekli Pastane', 'status': 'pending'},
          ],
          'business_public_reviews' => [review],
          'businesses' =>
            request.url.queryParameters.containsKey('id')
                ? business
                : [business],
          'products' => [
            {
              'id': 'abc',
              'name': 'Çilekli Fındıklı Tatlı',
              'price': 145.50,
              'is_available': true,
            },
          ],
          'orders' => [
            {
              'id': '1',
              'order_number': 1,
              'status': 'completed',
              'total': 110.5,
              'fulfillment_type': 'delivery',
              'created_at': '2026-12-04T08:00:00Z',
              'order_items': [],
            },
            {
              'id': '2',
              'order_number': 2,
              'status': 'pending',
              'total': 120.0,
              'fulfillment_type': 'delivery',
              'created_at': '2026-12-04T09:00:00Z',
              'order_items': [],
            },
          ],
          _ => [],
        };
        return http.Response(
          jsonEncode(data),
          200,
          request: request,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );
  });
  tearDownAll(() => Supabase.instance.dispose());

  Future<void> open(WidgetTester tester, Widget page) async {
    paths.clear();
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(home: page));
    await tester.pumpAndSettle();
  }

  testWidgets('customer reviews request only the public view', (tester) async {
    await open(tester, const BusinessReviewsPage(businessId: 'store'));
    expect(paths, ['business_public_reviews']);
    await tester.drag(find.byType(ListView), const Offset(0, -500));
    await tester.pumpAndSettle();
    expect(find.text('Çok güzel.'), findsOneWidget);
    expect(find.textContaining('Sipariş #'), findsNothing);
  });

  testWidgets('admin can see application and privacy action', (tester) async {
    await open(tester, const BusinessAdminPage());
    expect(find.text('Çilekli Pastane'), findsOneWidget);
    expect(find.byTooltip('Gizlilik ve hesap silme'), findsOneWidget);
    expect(find.text('Onayla'), findsOneWidget);
  });

  testWidgets('owner sees sales and can filter pending orders', (tester) async {
    await open(
      tester,
      const BusinessDashboardPage(businessId: 'store', businessName: 'İşletme'),
    );
    expect(find.text('110,50 ₺'), findsWidgets);
    await tester.tap(find.text('Siparişler'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Beklemede (1)'));
    await tester.pumpAndSettle();
    expect(find.text('110,50 ₺'), findsNothing);
    expect(find.text('120,00 ₺'), findsOneWidget);
    await tester.tap(find.text('Ürünler'));
    await tester.pumpAndSettle();
    expect(find.text('145,50 ₺'), findsOneWidget);
    await tester.tap(find.text('Ayarlar').last);
    await tester.pumpAndSettle();
    expect(find.text('Gizlilik ve hesap silme'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });

  for (final scenario in [
    (
      const BusinessCategoriesManagementPage(businessId: 'store'),
      'Yeni bölüm oluştur',
      'Yeni vitrin bölümü',
    ),
    (
      const ProductOptionsManagementPage(
        businessId: 'store',
        productId: 'abc',
        productName: 'Waffle',
      ),
      'İlk grubu oluştur',
      'Seçenek grubu ekle',
    ),
    (const BusinessAdminPage(), 'Yeni kampanya', 'Yeni kampanya'),
  ]) {
    testWidgets('compact keyboard, cancel and reopen ${scenario.$2}', (
      tester,
    ) async {
      await open(tester, scenario.$1);
      addTearDown(tester.view.resetViewInsets);
      for (var i = 0; i < 2; i++) {
        final trigger = find.text(scenario.$2).last;
        for (
          var step = 0;
          step < 10 && find.text(scenario.$2).evaluate().isEmpty;
          step++
        ) {
          await tester.drag(find.byType(ListView).first, const Offset(0, -350));
          await tester.pumpAndSettle();
        }
        await tester.ensureVisible(trigger);
        await tester.pumpAndSettle();
        await tester.tap(trigger);
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.text(scenario.$3),
          ),
          findsOneWidget,
        );
        final field = find.byType(TextFormField).first;
        await tester.enterText(field, 'Çilekli');
        tester.view.viewInsets = FakeViewPadding(
          bottom: 220 * tester.view.devicePixelRatio,
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final cancel = find.text('Vazgeç');
        await tester.ensureVisible(cancel);
        await tester.pumpAndSettle();
        await tester.tap(cancel);
        tester.view.resetViewInsets();
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsNothing);
        expect(tester.takeException(), isNull);
      }
    });
  }
}
