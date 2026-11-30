import 'package:flutter_test/flutter_test.dart';
import 'package:wafflecim/main.dart';

void main() {
  testWidgets('customer app opens on the discover tab', (tester) async {
    await tester.pumpWidget(const WafflecimApp());

    expect(find.text('Wafflecım'), findsOneWidget);
    expect(find.text('Ne yemek istersin?'), findsOneWidget);
    expect(find.text('Siparişlerim'), findsOneWidget);

    await tester.tap(find.text('Wafflecım Club'));
    await tester.pumpAndSettle();

    expect(find.text('Wafflecım Club'), findsOneWidget);
    expect(find.textContaining('Favori işletmelerinden puan kazan'), findsOneWidget);
  });
}
