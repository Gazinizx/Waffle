import 'package:flutter_test/flutter_test.dart';
import 'package:wafflecim/main.dart';

void main() {
  testWidgets('customer navigation exposes the five primary sections',
      (tester) async {
    await tester.pumpWidget(const TatliKrizimApp());

    expect(find.text('Tatlı Krizim'), findsOneWidget);
    expect(find.text('Bugün kendini tatlıyla şımart.'), findsOneWidget);
    expect(find.text('Canın ne çekti?'), findsOneWidget);
    expect(find.text('Ana Sayfa'), findsOneWidget);
    expect(find.text('Ara'), findsOneWidget);
    expect(find.text('Sepetim'), findsOneWidget);
    expect(find.text('Siparişler'), findsOneWidget);
    expect(find.text('Profil'), findsOneWidget);

    await tester.tap(find.text('Ara').last);
    await tester.pumpAndSettle();

    expect(find.text('Ara'), findsNWidgets(2));
    expect(find.text('Tatlı, ürün veya işletme ara'), findsOneWidget);
    expect(find.text('Popüler aramalar'), findsOneWidget);
  });
}
