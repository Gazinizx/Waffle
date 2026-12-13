# Wafflecım mağaza derlemesi

## Android — imzalı Google Play AAB

Test APK iş akışı mağaza imzası kullanmaz. Google Play'e gönderilecek dosya için Actions > Android Play Store bundle > Run workflow kullanılır.

### Bir defalık yükleme anahtarı oluşturma

Kendi güvenli bilgisayarında (proje deposunun dışında) çalıştır:

```bash
keytool -genkeypair -v -keystore wafflecim-upload.jks -keyalg RSA -keysize 2048 -validity 10000 -alias wafflecim
```

- Dosyayı ve parolaları güvenli bir yedekte sakla.
- Keystore dosyasını GitHub'a, sohbete veya uygulamanın içine yükleme.
- Anahtar kaybolursa Play App Signing anahtar kurtarma süreci gerekebilir.

### GitHub Actions secrets

GitHub deposu > Settings > Secrets and variables > Actions bölümünde şu repository secrets değerlerini tanımla:

- `WAFFLE_KEYSTORE_BASE64`: JKS dosyasının Base64 içeriği. macOS/Linux: `base64 -i wafflecim-upload.jks | tr -d '\\n'`; PowerShell: `[Convert]::ToBase64String([IO.File]::ReadAllBytes('wafflecim-upload.jks'))`
- `WAFFLE_KEYSTORE_PASSWORD`: keystore parolası.
- `WAFFLE_KEY_ALIAS`: oluştururken kullanılan alias (örnekte `wafflecim`).
- `WAFFLE_KEY_PASSWORD`: anahtar parolası.

Ardından Actions > Android Play Store bundle > Run workflow çalıştır. Başarılı olursa `wafflecim-play-store-aab` artifact'i oluşur. Bu AAB'yi Google Play Console'a sen yüklersin; iş akışı Play'e otomatik yayın yapmaz.

### Sürüm numarası

Her yeni Play yüklemesinden önce `pubspec.yaml` içindeki `version: 1.0.0+1` değerinin build number kısmını artır (ör. `1.0.0+2`). Aynı version code ikinci kez yüklenemez.

## SMS doğrulaması

Telefon/SMS doğrulaması şimdilik kapsam dışı bırakıldı. Mevcut Supabase e-posta/şifre giriş ve e-posta bağlantılı şifre kurtarma akışı korunuyor. SMS için Firebase Blaze veya harici SMS sağlayıcısı açılmadı.

## iOS

iOS Podfile eklendi. Pull request'te macOS runner üzerinde analiz, test ve imzasız iOS release derlemesi otomatik doğrulanır. Bu yalnızca derlenebilirliği kontrol eder; App Store'a yüklenebilir IPA için Apple Distribution sertifikası, provisioning profile ve App Store Connect yapılandırması gerekir. Bu gizli imzalama varlıkları hesap sahibinin Apple Developer hesabından oluşturulmalıdır. Bundle ID: `com.gazinizx.wafflecim`.

## Yayın öncesi manuel kabul testleri

- Gerçek Android cihazda temiz kurulum, kayıt, giriş, çıkış ve şifre sıfırlama bağlantısı.
- Müşteri: adres, teslimat bölgesi, sepet, kupon, sipariş ve sipariş takibi.
- İşletme: yeni sipariş bildirimi, kabul/red, hazırlama ve teslimat durumları.
- Müşteri/işletme/çalışan/ana yönetici yetkilerinin birbirinden ayrıldığını doğrula.
- FCM bildirimleri hem Android hem iOS gerçek cihazında test et.
- 58/80 mm yazıcıda tek fiş ve üç ayrı fiş çıktısını doğrula.
- KVKK, gizlilik politikası, kullanıcı/işletme sözleşmeleri ve mağaza veri beyanlarını tamamla.

Bu kontrol listesi kod derlemesinin yerine geçmez; gerçek cihaz ve hesap sahibi kabul testleri gereklidir.
