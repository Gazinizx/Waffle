# Tatlı Krizim İşletme Paneli

Bu klasördeki `index.html`, işletmelerin bilgisayarlarından kullanacağı tek dosyalık yönetim panelidir. Ayrı bir web sitesi veya hosting gerekmez.

## İşletme bilgisayarında açma

1. `index.html` dosyasını işletme sahibine gönder.
2. Bilgisayarda dosyaya çift tıklayıp Google Chrome veya Microsoft Edge ile aç.
3. İnternet bağlantısı açık olmalı; panel Supabase'e ve Supabase JS kütüphanesinin CDN adresine bağlanır.
4. Mobil uygulamada kullandığı işletme hesabının e-posta ve şifresiyle giriş yapar.
5. Birden fazla aktif işletmesi varsa üst bölümden işletmesini seçer.

Panel yerel `file://` adresinden açılacak şekilde hazırlanmıştır; web sunucusuna veya Cloudflare Pages'e yükleme adımı yoktur. Yazdırma penceresi açılmazsa tarayıcıda bu dosya için açılır pencerelere izin ver.

## Özellikler

- Genel bakış, günlük satış ve sipariş özeti.
- Siparişleri görüntüleme, detayları inceleme ve durum güncelleme.
- Ürün, stok, kategori, fotoğraf ve fiyat yönetimi.
- İşletme adı, iletişim bilgileri, açıklama, logo ve kapak görseli yönetimi; logo/kapak için JPG, PNG veya WebP dosya yükleme (5 MB sınırı).
- Kuponlar ve teslimat bölgeleri.
- Müşteri özeti, değerlendirmeler ve CSV satış raporu.
- Supabase Realtime ile sipariş güncellemeleri.
- Sipariş fişleri için iki yazdırma biçimi:
  - **Üç ayrı fiş:** mutfak/hazırlık, müşteri ve teslimat fişi ayrı sayfalar halinde.
  - **Tek fiş:** müşteri, mutfak, ürünler, adres, ödeme, not ve toplam tek fişte.
- Yazdırma, bilgisayara bağlı termal veya standart yazıcı üzerinden tarayıcının yazdırma penceresinden yapılır. Panel fiş basmadan önce 58 mm veya 80 mm genişlik seçtirir.

## Güvenlik

- Tarayıcıda yalnızca Supabase publishable anahtarı kullanılır. Service-role anahtarı veya Firebase servis hesabı dosyada bulunmaz.
- İşletme listesi oturum açan kullanıcının `owner_id` alanına göre filtrelenir.
- Canlı Supabase projesinde `businesses`, `orders`, `order_items`, `products`, `business_categories`, `coupons`, `delivery_zones` ve `business_reviews` tablolarında RLS etkin olduğu doğrulandı.
- Sipariş ve sipariş kalemleri işletme sahibinin kendi işletmesine ait siparişlerle sınırlandırılmıştır. Ürün, kategori, kupon ve teslimat bölgesi yazma politikaları da işletme sahipliği kontrolü yapar.
- Bu panel platform ana yönetici paneli değildir; personel yönetimi kapsam dışıdır.
- Oturum bilgisayarın tarayıcı profilinde saklanabilir. Ortak kullanılan bilgisayarlarda oturumu kapat ve tarayıcı profilini başkalarıyla paylaşma.

## Bilinen sınır

Panelin kaynak kodu yerel dosyadan açılmaya göre düzenlendi. Farklı işletme bilgisayarlarında Chrome/Edge ile gerçek giriş, masaüstü bildirim izni, sesli alarm ve 58/80 mm yazıcı testi yapılmadan dağıtımı tamamlanmış kabul etme. Sipariş alarmının çalması için kullanıcı paneldeyken “Bildirimleri aç” düğmesine bir kez basmalı; tarayıcı izin sorarsa onaylamalıdır. Supabase erişimi için internet şarttır.
