import 'package:flutter_test/flutter_test.dart';
import 'package:wafflecim/main.dart';

void main() {
  testWidgets('customer navigation exposes the five primary sections',
      (tester) async {
    await tester.pumpWidget(const WafflecimApp());

    expect(find.text('Wafflecım'), findsOneWidget);
    expect(find.text('Bugün kendini tatlıyla şımart.'), findsOneWidget);
    expect(find.text('Mutluluk\nbir waffle uzağında.'), findsOneWidget);
    expect(find.text('Ana Sayfa'), findsOneWidget);
    expect(find.text('Ara'), findsOneWidget);
    expect(find.text('Sepetim'), findsOneWidget);
    expect(find.text('Siparişler'), findsOneWidget);
    expect(find.text('Profil'), findsOneWidget);

    await tester.tap(find.text('Ara').last);
    await tester.pumpAndSettle();

    expect(find.text('Keşfet'), findsOneWidget);
    expect(find.text('Waffle, çikolata veya işletme ara'), findsOneWidget);
    expect(find.text('Popüler aramalar'), findsNothing);
  });
}
