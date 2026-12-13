# Tatlı Krizim Google Play hazırlığı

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

## Yayın öncesi manuel kabul testleri

- Gerçek Android cihazda temiz kurulum, kayıt, giriş, çıkış ve şifre sıfırlama bağlantısı.
- Müşteri: adres, teslimat bölgesi, sepet, kupon, sipariş ve sipariş takibi.
- İşletme: yeni sipariş bildirimi, kabul/red, hazırlama ve teslimat durumları.
- Müşteri/işletme/çalışan/ana yönetici yetkilerinin birbirinden ayrıldığını doğrula.
- FCM bildirimlerini gerçek Android cihazda test et.
- 58/80 mm yazıcıda tek fiş ve üç ayrı fiş çıktısını doğrula.
- KVKK, gizlilik politikası, kullanıcı/işletme sözleşmeleri ve Play Store veri beyanlarını tamamla.

Bu kontrol listesi kod derlemesinin yerine geçmez; gerçek cihaz ve hesap sahibi kabul testleri gereklidir.


## Android ve iOS izin denetimi — Tatlı Krizim

İzinler yalnızca ilgili özellik kullanıcı tarafından başlatıldığında istenir. Uygulama arka planda konum toplamaz.

| Amaç | Android | iOS | Beyan / kullanım |
|---|---|---|---|
| İnternet ve harita/sipariş servisleri | `INTERNET` | Ayrı kullanıcı izni yok | Ağ üzerinden servis bağlantısı |
| Ağ durumunu kontrol etme | `ACCESS_NETWORK_STATE` | Ayrı kullanıcı izni yok | Bağlantı durumunu kontrol etme |
| Teslimat konumu | `ACCESS_COARSE_LOCATION`, `ACCESS_FINE_LOCATION` | `NSLocationWhenInUseUsageDescription` | Yalnızca kullanıcı haritada “Konumum” seçeneğine dokunduğunda; elle harita seçimi alternatifi var |
| Sipariş bildirimleri | `POST_NOTIFICATIONS` (Android 13+) | Firebase bildirim izni istemi | Sipariş durum güncellemeleri; kullanıcı reddederse uygulama çalışmaya devam eder |
| Fotoğraf seçimi | Sistem fotoğraf seçici | `NSPhotoLibraryUsageDescription` | Profil/ürün/işletme görseli seçimi; kamera ve mikrofon izni talep edilmez |

### Bilinçli olarak eklenmeyen izinler
- Arka plan konumu ve sürekli konum takibi yok.
- Kamera, mikrofon, rehber, SMS ve telefon arama izni yok.
- Mevcut bağımlılıklarda Bluetooth/USB yazıcı entegrasyonu bulunmadığından Bluetooth ve USB izinleri kaldırıldı. Yazıcı bağlantısı gerçekten uygulamaya eklendiğinde, kullanılan yönteme göre ayrı izin denetimi yapılmalı; şu an mağaza beyanında Bluetooth yazdırma özelliği varmış gibi gösterilmemeli.

### Google Play Console beyanı için notlar
- Data safety yanıtları yalnızca manifest izinlerinden çıkarılmamalı; Supabase tabloları, Firebase Messaging, görsel yükleme depolaması ve üçüncü taraf servislerin veri akışları birlikte incelenmeli.
- Konum, profil fotoğrafı, ad/soyad, telefon, e-posta, sipariş ve cihaz bildirim belirteci veri akışları ayrıca doğrulanmalı.
- Gizlilik politikası, uygulama içi hesap silme akışı ve mağaza beyanları gerçek uygulama davranışıyla aynı olmalı.
