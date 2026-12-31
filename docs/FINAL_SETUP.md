# Tatlı Krizim – son kurulum adımları

Uygulama kodu Supabase'e bağlanacak şekilde hazırlanmıştır. Aşağıdaki adımlar, yalnızca hesap sahibinin erişebildiği Firebase/Supabase ayarları gerektirir.

## Firebase Cloud Messaging

1. Mevcut Firebase projesinde Android paket adının `com.gazinizx.wafflecim` ile eşleştiğini kontrol et.
2. Android istemci bilgileri `android/app/google-services.json`, iOS istemci bilgileri `ios/Runner/GoogleService-Info.plist` dosyasındadır.
3. Android Google Services eklentisi Gradle yapılandırmasında etkin. Mevcut uygulama kayıtlarını koru.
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

Mevcut yönetici hesabıyla giriş yaparak başvuruların, kampanyaların ve destek taleplerinin açıldığını kontrol et.

## Son doğrulama

- Test APK'sını ve imzalı Play paketini ayrı ayrı kontrol et. Mevcut yükleme anahtarını kullan.
- Gerçek Android cihazda kayıt, giriş, şifre yenileme, fotoğraf yükleme, sipariş, puan, kupon ve bildirim akışlarını dene.
- Hesap silme talebinin destek paneline ulaştığını ve kimlik doğrulama sürecinin çalıştığını doğrula.
- iOS derlemesi için uygulama sahibinin ayrıca onayı gerekir.
