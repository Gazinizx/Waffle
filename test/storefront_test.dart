import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wafflecim/core/cart_controller.dart';
import 'package:wafflecim/core/money.dart';
import 'package:wafflecim/features/business/business_application_page.dart';
import 'package:wafflecim/main.dart';

void main() {
  Future<void> open(WidgetTester tester, Widget page) async {
    await tester.binding.setSurfaceSize(const Size(320, 568));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(page);
    await tester.pumpAndSettle();
  }

  test('lira includes the full amount with Turkish separators', () {
    expect(formatLira(1234.5), '1.234,50 ₺');
    expect(formatLira(0), '0,00 ₺');
  });

  testWidgets('small screen categories can be selected and cleared', (
    tester,
  ) async {
    await open(tester, const TatliKrizimApp());
    await tester.ensureVisible(find.text('Brownie'));
    await tester.tap(find.text('Brownie'));
    await tester.pumpAndSettle();
    final clear = find.byTooltip('Kategori filtresini kaldır');
    await tester.ensureVisible(clear);
    await tester.tap(clear);
    await tester.pumpAndSettle();
    expect(clear, findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('cart totals, cancellation and return to discovery on 320px', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    addTearDown(() => CartController.items.value = []);
    CartController.items.value = const [
      CartLine(
        id: 'line',
        businessId: 'shop',
        businessName: 'Örnek Pastanesi',
        productId: 'dessert',
        productName: 'Çilekli özel çikolatalı waffle',
        unitPrice: 165.50,
        quantity: 1,
        selectedOptions: ['Muz', 'Çilek'],
        selectedOptionIds: ['fruit1', 'fruit2'],
      ),
    ];
    await open(tester, const TatliKrizimApp());
    await tester.tap(find.text('Sepetim'));
    await tester.pumpAndSettle();
    final more = find.byTooltip('Adedi artır');
    await tester.ensureVisible(more);
    await tester.tap(more);
    await tester.pumpAndSettle();
    expect(find.text('331,00 ₺'), findsNWidgets(2));
    await tester.tap(find.byTooltip('Sepeti boşalt'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Vazgeç'));
    await tester.pumpAndSettle();
    expect(CartController.items.value.single.quantity, 2);
    await tester.tap(find.byTooltip('Sepeti boşalt'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Boşalt'));
    await tester.pumpAndSettle();
    expect(CartController.items.value, isEmpty);
    final explore = find.text('Tatlıları keşfet');
    await tester.ensureVisible(explore);
    await tester.tap(explore);
    await tester.pumpAndSettle();
    expect(find.text('Canın ne çekti?'), findsOneWidget);
  });

  testWidgets('business application uses original brand and validates phone', (
    tester,
  ) async {
    await open(tester, const MaterialApp(home: BusinessApplicationPage()));
    expect(find.text('Tatlı Krizim’e katıl'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).at(1), 'abcdefghijk');
    final form = tester.state<FormState>(find.byType(Form));
    expect(form.validate(), isFalse);
    await tester.pumpAndSettle();
    expect(find.text('Geçerli bir telefon numarası gir.'), findsOneWidget);
  });
}
