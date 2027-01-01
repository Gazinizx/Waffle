import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:wafflecim/features/loyalty/merchant_stamps.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final calls = <(String, Map<String, dynamic>)>[];
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
      url: 'https://stamps.example.invalid',
      publishableKey: 'test-only',
      debug: false,
      authOptions: const FlutterAuthClientOptions(
        localStorage: EmptyLocalStorage(),
        autoRefreshToken: false,
        detectSessionInUri: false,
      ),
      httpClient: MockClient((request) async {
        final rpc = request.url.pathSegments.last;
        final params = jsonDecode(request.body) as Map<String, dynamic>;
        calls.add((rpc, params));
        final result = <String, dynamic>{
          'enabled': false,
          'reward': 'Bir top dondurma',
          'goal': 6,
          'minimum': 100,
          'progress': 3,
          'earned': false,
          'action': params['p_code'] == '00001111' ? 'stamp' : 'redeem',
        };
        if (rpc == 'save_stamp_program') {
          result['enabled'] = params['p_enabled'];
          result['reward'] = params['p_reward'];
          result['minimum'] = params['p_minimum'];
          result['goal'] = params['p_goal'];
        }
        return http.Response(
          jsonEncode(result),
          200,
          request: request,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );
  });
  tearDownAll(() => Supabase.instance.dispose());

  Future<void> open(WidgetTester tester, Widget page) async {
    calls.clear();
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(home: page));
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  testWidgets('owner saves custom reward, target and minimum for this store', (
    tester,
  ) async {
    await open(
      tester,
      const MerchantStampsPage(
        businessId: 'store',
        businessName: 'Bir tatlıcı',
      ),
    );
    await tap(tester, find.byType(Switch));
    await tap(tester, find.byTooltip('Damga sayısını artır'));
    await tester.enterText(find.byType(TextFormField).first, 'Küçük waffle');
    await tester.enterText(find.byType(TextFormField).last, '25,75');
    await tap(tester, find.text('Kaydet'));
    expect(calls.last, ('save_stamp_program', calls.last.$2));
    expect(calls.last.$2, {
      'p_business_id': 'store',
      'p_enabled': true,
      'p_goal': 7,
      'p_minimum': 25.75,
      'p_reward': 'Küçük waffle',
    });
    expect(tester.takeException(), isNull);
  });

  for (final redeem in [false, true]) {
    testWidgets('cashier checks and confirms ${redeem ? 'reward' : 'stamp'}', (
      tester,
    ) async {
      await open(
        tester,
        const StampCashierPage(
          businessId: 'store',
          businessName: 'Bir tatlıcı',
        ),
      );
      final code = redeem ? '00002222' : '00001111';
      await tester.enterText(find.byType(TextFormField), code);
      await tap(tester, find.text('Kodu kontrol et'));
      expect(calls.single.$1, 'inspect_stamp_code');
      if (!redeem) {
        await tester.enterText(find.byType(TextFormField), '99');
        await tap(tester, find.text('Damga ver'));
        expect(calls.length, 1);
        await tester.enterText(find.byType(TextFormField), '100,50');
      }
      await tap(tester, find.text(redeem ? 'Ödülü teslim ettim' : 'Damga ver'));
      expect(calls.length, 2);
      expect(calls.last.$1, 'use_stamp_code');
      expect(calls.last.$2, {
        'p_business_id': 'store',
        'p_code': code,
        'p_amount': redeem ? 0 : 100.50,
      });
      expect(find.text('Yeni işlem'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
