# Tatlı Krizim – son kurulum adımları

Uygulama kodu Supabase'e bağlanacak şekilde hazırlanmıştır. Aşağıdaki adımlar, yalnızca hesap sahibinin erişebildiği Firebase/Supabase ayarları gerektirir.

## Firebase Cloud Messaging

1. Firebase Console'da Tatlı Krizim için Android uygulaması oluştur:
   - Android package ID: `com.gazinizx.wafflecim`
   - `google-services.json` dosyasını indir ve `android/app/google-services.json` konumuna koy.
2. Aynı Firebase projesine iOS uygulaması ekle:
   - Bundle ID: `com.gazinizx.wafflecim`
   - `GoogleService-Info.plist` dosyasını indir ve Xcode'da `ios/Runner` hedefinin içine ekle.
3. Android Google Services Gradle plugin'i ve iOS Firebase yapılandırması, bu dosyalar geldikten sonra projeye eklenmelidir. Dosyalar olmadan bu yapılandırmayı açmak Android derlemesini bozabilir.
4. Google Cloud Console'da Firebase Cloud Messaging API v1 etkin olmalı.
5. Firebase projesinde FCM gönderimi için bir servis hesabı oluştur. Servis hesabına yalnızca Firebase Cloud Messaging gönderim yetkisi ver.
6. Servis hesabı JSON'unun tamamını Supabase Dashboard > Edge Functions > Secrets bölümünde şu adla sakla:
   - Secret name: `FIREBASE_SERVICE_ACCOUNT`
   - Secret value: servis hesabı JSON içeriği
7. Servis hesabı JSON dosyasını GitHub'a veya uygulamanın içine koyma.

Push kayıt kodu ve `send-order-notification` Edge Function'ı hazır ve dağıtılmıştır. Firebase dosyaları ve secret olmadan bildirim gönderimi etkinleşmez; uygulama bu durumda çalışmaya devam eder.

## Supabase Auth

Supabase Dashboard > Authentication > URL Configuration > Redirect URLs listesine şu adresi ekle:

`com.gazinizx.wafflecim://auth-callback`

Bu adres şifre yenileme bağlantısının uygulamaya dönmesi için kullanılır.

## Ana yönetici hesabı

Önce uygulamadan ana yönetici olarak kullanılacak e-posta adresiyle normal kayıt oluşturulmalıdır. Kayıt tamamlandıktan sonra kullanıcı kimliği `platform_admins` tablosuna güvenli şekilde eklenebilir. Hesap oluşturulmadan yönetici yetkisi verilemez.

## Son doğrulama

Firebase dosyaları ve secret eklendikten, redirect adresi tanımlandıktan ve yönetici hesabı açıldıktan sonra:
- Android release APK derlenir.
- Gerçek cihazda kayıt/giriş, şifre yenileme, fotoğraf yükleme, sipariş, puan/kupon ve bildirim testleri yapılır.
- iOS yalnızca kod tarafında hazır tutulur; ayrıca izin verilmeden iOS derlemesi başlatılmaz.
