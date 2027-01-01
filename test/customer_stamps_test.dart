import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:wafflecim/features/loyalty/customer_stamps.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final issued = <Map<String, dynamic>>[];
  bool paused = false;
  var status = 'pending';
  var reads = 0;
  String? requestedShop;
  var empty = false;
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
      url: 'https://cards.example.invalid',
      publishableKey: 'test-only',
      debug: false,
      authOptions: const FlutterAuthClientOptions(
        localStorage: EmptyLocalStorage(),
        autoRefreshToken: false,
        detectSessionInUri: false,
      ),
      httpClient: MockClient((request) async {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        Object data;
        switch (request.url.pathSegments.last) {
          case 'issue_stamp_code':
            issued.add(body);
            data = {
              'code': '00123456',
              'expires_at': DateTime.now()
                  .toUtc()
                  .add(const Duration(minutes: 5))
                  .toIso8601String(),
            };
          case 'stamp_code_status':
            data = status;
          case 'my_stamp_cards':
            requestedShop = body['p_business_id'];
            reads++;
            data = empty
                ? []
                : [
                    {
                      'business_id': 'shop',
                      'name': 'Çilek Pastanesi',
                      'reward': 'Bir porsiyon çikolatalı waffle',
                      'minimum': 100,
                      'goal': 6,
                      'progress': 3,
                      'enabled': !paused,
                      'rewards': [
                        {'id': 'reward', 'reward': 'Bir top dondurma'},
                      ],
                    },
                  ];
          default:
            throw StateError('unexpected RPC');
        }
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
  setUp(() {
    issued.clear();
    reads = 0;
    paused = false;
    empty = false;
    status = 'pending';
  });
  Future<void> open(WidgetTester tester, {String? businessId}) async {
    await tester.binding.setSurfaceSize(const Size(320, 568));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(home: CustomerStampsPage(businessId: businessId)),
    );
    await tester.pumpAndSettle();
  }

  Future<void> press(WidgetTester tester, String label) async {
    final target = find.text(label);
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  testWidgets(
    'collects in store with a single shop-specific code, then refreshes',
    (tester) async {
      await open(tester);
      expect(requestedShop, isNull);
      expect(find.text('Çilek Pastanesi'), findsOneWidget);
      expect(find.text('3 / 6'), findsOneWidget);
      await press(tester, 'Damga kodu göster');
      expect(issued, [
        {'p_business_id': 'shop', 'p_reward_id': null},
      ]);
      expect(find.text('0012 3456'), findsOneWidget);
      status = 'used';
      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();
      expect(find.text('0012 3456'), findsNothing);
      expect(reads, greaterThan(1));
      expect(issued, hasLength(1));
    },
  );
  testWidgets(
    'a paused card still redeems the specific old reward and hides expired codes',
    (tester) async {
      paused = true;
      await open(tester, businessId: 'shop');
      expect(requestedShop, 'shop');
      expect(find.text('Damga kodu göster'), findsNothing);
      await press(tester, 'Ödülü kullan');
      expect(issued, [
        {'p_business_id': 'shop', 'p_reward_id': 'reward'},
      ]);
      expect(find.text('0012 3456'), findsOneWidget);
      status = 'expired';
      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();
      expect(find.text('0012 3456'), findsNothing);
      expect(find.text('Yeni kod al'), findsOneWidget);
      await press(tester, 'Kapat');
      expect(issued, hasLength(1));
    },
  );
  testWidgets('a non-participating business does not advertise a card', (
    tester,
  ) async {
    empty = true;
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: StampShortcut(businessId: 'shop')),
      ),
    );
    await tester.pumpAndSettle();
    expect(requestedShop, 'shop');
    expect(find.byType(InkWell), findsNothing);
  });
}
