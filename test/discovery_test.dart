import 'package:wafflecim/features/discover/nearby_businesses_section.dart';
import 'package:wafflecim/features/discover/discovery_catalog.dart';
import 'package:wafflecim/features/discover/promotions.dart';
import 'package:wafflecim/data/models/business.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wafflecim/core/delivery_availability.dart';
import 'package:wafflecim/features/discover/search_page.dart';

void main() {
  testWidgets('search suggestions still scroll with keyboard and large text', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 568);
    tester.view.viewInsets = const FakeViewPadding(bottom: 260);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(1.5)),
          child: child!,
        ),
        home: const SearchPage(),
      ),
    );
    await tester.tap(find.byType(TextField));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.enterText(find.byType(TextField), 'Waffle');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.text('Teslimat adresini seç'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.byTooltip('Aramayı temizle'));
    await tester.pumpAndSettle();
    expect(find.text('Popüler aramalar'), findsOneWidget);
  });

  testWidgets('editing a previous search clears outdated results', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: SearchPage(initialQuery: 'Ekler')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Teslimat adresini seç'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Dondurma');
    DeliveryAvailability.notifyAddressChanged();
    await tester.pumpAndSettle();
    expect(find.text('Popüler aramalar'), findsOneWidget);
    expect(find.text('Teslimat adresini seç'), findsNothing);
  });

  const shop = Business(
    id: '1',
    name: 'ÇİKOLATA DÜNYASI',
    city: 'İstanbul',
    district: 'Kadıköy',
    pickupEnabled: false,
    deliveryEnabled: true,
    estimatedPrepMinutes: 30,
    ratingCount: 12345,
    averageRating: 4.7,
  );

  test('search accepts Turkish dotted and dotless i', () {
    expect(matchesBusiness(shop, 'çikolata'), isTrue);
    expect(matchesBusiness(shop, '  istanbul  '), isTrue);
    expect(matchesBusiness(shop, 'KADIKÖY'), isTrue);
    expect(matchesBusiness(shop, 'Waffle'), isFalse);
  });

  test('promotion window includes its start and excludes its end', () {
    final now = DateTime.utc(2026, 12, 1);
    final stamp = now.toIso8601String();
    expect(isPromotionActive({'starts_at': stamp}, now), isTrue);
    expect(isPromotionActive({'ends_at': stamp}, now), isFalse);
    expect(
      isPromotionActive({'starts_at': '2026-12-02T00:00:00Z'}, now),
      isFalse,
    );
    expect(isPromotionActive({}, now), isTrue);
  });

  testWidgets(
    'large type preserves business rating and full price on a small screen',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 640);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: const Scaffold(
            body: SingleChildScrollView(
              padding: EdgeInsets.all(18),
              child: Column(
                children: [
                  DiscoveryBusinessCard(business: shop),
                  SizedBox(
                    height: 360,
                    child: FeaturedProductCard(
                      product: {
                        'id': '9',
                        'name': 'Çilekli waffle ve dondurma',
                        'price': 205.75,
                      },
                      business: shop,
                    ),
                  ),
                ],
              ),
            ),
          ),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(1.7)),
            child: child!,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('4,7 (12345)'), findsOneWidget);
      expect(find.text('205,75 ₺'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
