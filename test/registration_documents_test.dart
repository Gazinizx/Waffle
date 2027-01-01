import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:wafflecim/features/auth/auth_page.dart';
import 'package:wafflecim/features/auth/registration_documents.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final requests = <Map<String, dynamic>>[];
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
      url: 'https://signup.example.invalid',
      publishableKey: 'test',
      debug: false,
      authOptions: FlutterAuthClientOptions(
        pkceAsyncStorage: _TestStorage(),
        localStorage: const EmptyLocalStorage(),
        autoRefreshToken: false,
        detectSessionInUri: false,
      ),
      httpClient: MockClient((req) async {
        expect(req.url.pathSegments.last, 'signup');
        requests.add(jsonDecode(req.body)['data'] as Map<String, dynamic>);
        return http.Response(
          jsonEncode({'id': 'example', 'email': 'ada@example.com'}),
          200,
          request: req,
          headers: {'content-type': 'application/json'},
        );
      }),
    );
  });
  tearDownAll(() => Supabase.instance.dispose());
  for (final business in [false, true]) {
    testWidgets('read and accept all signup documents, business=$business', (
      tester,
    ) async {
      requests.clear();
      await tester.binding.setSurfaceSize(const Size(320, 560));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(const MaterialApp(home: AuthPage()));
      await tester.pumpAndSettle();
      Future<void> tap(Finder f) async {
        await tester.ensureVisible(f);
        await tester.pumpAndSettle();
        await tester.tap(f);
        await tester.pumpAndSettle();
      }

      await tap(find.text('Hesabın yok mu? Kayıt ol'));
      if (business) await tap(find.text('İşletme'));
      final fields = find.byType(TextFormField);
      for (final item in [
        'Ada Test',
        '05000000000',
        'ada@example.com',
        'testing1234',
      ].indexed) {
        await tester.enterText(fields.at(item.$1), item.$2);
      }
      final create = find.widgetWithText(FilledButton, 'Hesap oluştur');
      expect(tester.widget<FilledButton>(create).onPressed, isNull);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(requests, isEmpty);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await tap(find.text('KVKK Aydınlatma Metni'));
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull,
      );
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Okundu'), findsNothing);
      for (final doc in RegistrationDoc.requiredFor(
        business ? 'business' : 'customer',
      )) {
        expect(tester.widget<FilledButton>(create).onPressed, isNull);
        await tap(find.text(doc.title));
        final view = find.byKey(const Key('legal-scroll'));
        if (doc == RegistrationDoc.transfer) {
          expect(find.textContaining('Frankfurt'), findsOneWidget);
        }
        final scroll = tester.widget<SingleChildScrollView>(view).controller!;
        scroll.jumpTo(scroll.position.maxScrollExtent);
        await tester.pumpAndSettle();
        await tap(
          find.text(
            doc.contract
                ? 'Okudum ve kabul ediyorum'
                : 'Okudum, bilgilendirildim',
          ),
        );
      }
      expect(tester.widget<FilledButton>(create).onPressed, isNotNull);
      await tap(create);
      expect(
        requests,
        hasLength(1),
        reason: tester
            .widgetList<Text>(find.byType(Text))
            .map((t) => t.data)
            .join(" "),
      );
      expect(requests.single['registration_documents'], {
        'notice_read': true,
        'transfer_read': true,
        'terms_accepted': true,
        'version': '2027-01-01.1',
        if (business) 'business_accepted': true,
      });
      expect(
        requests.single['account_type'],
        business ? 'business' : 'customer',
      );
      expect(tester.takeException(), isNull);
    });
  }
}

class _TestStorage extends GotrueAsyncStorage {
  final data = <String, String>{};
  @override
  Future<String?> getItem({required String key}) async => data[key];
  @override
  Future<void> setItem({required String key, required String value}) async {
    data[key] = value;
  }

  @override
  Future<void> removeItem({required String key}) async {
    data.remove(key);
  }
}
