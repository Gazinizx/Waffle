import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wafflecim/features/auth/auth_page.dart';
import 'package:wafflecim/features/auth/password_recovery_page.dart';
import 'package:wafflecim/features/more/more_page.dart';
import 'package:wafflecim/features/more/privacy_page.dart';
import 'package:wafflecim/features/profile/profile_home_page.dart';

void main() {
  Future<void> narrowScreen(WidgetTester tester, Widget home) async {
    await tester.binding.setSurfaceSize(const Size(320, 480));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(home: home));
    await tester.pumpAndSettle();
  }

  Future<void> tapText(WidgetTester tester, String text) async {
    final target = find.text(text).last;
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  testWidgets(
    'registration rejects a malformed address and non-numeric phone',
    (tester) async {
      await narrowScreen(tester, const AuthPage());
      await tapText(tester, 'Hesabın yok mu? Kayıt ol');
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(1), 'abcdefghijk');
      await tester.enterText(fields.at(2), 'invalid@@mail.com');
      final register = find.widgetWithText(FilledButton, 'Hesap oluştur');
      await tester.ensureVisible(register);
      await tester.pumpAndSettle();
      expect(tester.widget<FilledButton>(register).onPressed, isNull);
      await tester.showKeyboard(fields.last);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(find.text('Geçerli bir e-posta gir'), findsOneWidget);
      expect(find.text('Geçerli bir telefon gir'), findsOneWidget);
      expect(find.text('Şifre en az 8 karakter olmalı'), findsOneWidget);
      await tapText(tester, 'Zaten hesabın var mı? Giriş yap');
      expect(find.text('Şifre en az 8 karakter olmalı'), findsNothing);
      await tapText(tester, 'Şifremi unuttum');
      expect(find.text('Önce kayıtlı e-posta adresini gir.'), findsOneWidget);
    },
  );

  testWidgets(
    'guest can review privacy and deletion instructions without signing in',
    (tester) async {
      await narrowScreen(
        tester,
        Scaffold(body: ProfileHomePage(onOrdersTap: () {})),
      );
      await tapText(tester, 'Giriş yap / Kayıt ol');
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tapText(tester, 'Gizlilik ve hesap silme');
      expect(find.text('Hesap silme talebi'), findsOneWidget);
      expect(find.text('gazitasdemir46@gmail.com'), findsOneWidget);
      expect(find.text('Talep gönder'), findsNothing);
    },
  );

  testWidgets(
    'deletion requires confirmation and distinguishes a request from deletion',
    (tester) async {
      var calls = 0;
      await narrowScreen(
        tester,
        PrivacyPage(
          requestDeletion: () async {
            calls++;
            if (calls == 1) throw StateError('offline');
          },
        ),
      );
      await tapText(tester, 'Silme talebi oluştur');
      await tapText(tester, 'Vazgeç');
      expect(calls, 0);
      await tapText(tester, 'Silme talebi oluştur');
      await tapText(tester, 'Talep gönder');
      expect(calls, 1);
      expect(find.textContaining('doğrulayamadık'), findsOneWidget);
      await tapText(tester, 'Silme talebi oluştur');
      await tapText(tester, 'Talep gönder');
      expect(calls, 2);
      expect(find.textContaining('Hesabın henüz silinmedi.'), findsOneWidget);
      expect(find.text('Silme talebi oluştur'), findsNothing);
    },
  );

  testWidgets('recovery rejects mismatched passwords locally', (tester) async {
    await narrowScreen(tester, const PasswordRecoveryPage());
    await tester.enterText(find.byType(TextField).first, 'secret123');
    await tester.enterText(find.byType(TextField).last, 'password123');
    await tapText(tester, 'Şifremi güncelle');
    expect(
      find.text('Şifreler eşleşmeli ve en az 8 karakter olmalı.'),
      findsOneWidget,
    );
  });

  testWidgets('empty campaign list still offers help', (tester) async {
    await narrowScreen(tester, const MorePage());
    expect(find.text('Şu anda aktif kampanya yok'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Gizlilik ve hesap silme'), 200);
    await tapText(tester, 'Gizlilik ve hesap silme');
    expect(find.text('Hesap silme talebi'), findsOneWidget);
  });
}
