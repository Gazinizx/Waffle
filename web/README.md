# Wafflecım İşletme Web Paneli

Bu klasör, Wafflecım mobil uygulamasıyla aynı Supabase projesini kullanan tarayıcı tabanlı işletme panelini içerir.

## İçerik

- `index.html`: responsive web paneli; masaüstü ve mobil tarayıcı düzeni.
- E-posta/şifre ile Supabase Auth girişi.
- Oturum açan kullanıcının yalnızca `businesses.owner_id = auth.uid()` olan ve `status = active` işletmelerini gösterir.
- Birden fazla işletme varsa panel içinden işletme değiştirme.
- Genel bakış, sipariş takibi ve durum güncelleme, ürün/stok/fotoğraf yönetimi, kategoriler, kuponlar, teslimat bölgeleri, değerlendirmeler, satış dökümü ve işletme ayarları.
- Siparişlerde Supabase Realtime güncellemeleri.

## Yerel önizleme

```sh
cd web
python -m http.server 8080
```

Ardından `http://localhost:8080` adresini aç.

## Yayına alma

Bu klasör statik web uygulamasıdır; derleme adımı gerektirmez. Cloudflare Pages gibi statik site barındırma hizmetinde:
- Root directory: `web`
- Build command: boş
- Build output directory: `.`

Kendi alan adın kullanıldığında Supabase Dashboard > Authentication > URL Configuration bölümüne web panelinin gerçek URL'si de eklenmelidir. Bu depo değişikliği tek başına bir alan adı veya canlı yayın oluşturmaz.

## Güvenlik

- Tarayıcıda yalnızca Supabase publishable/anon anahtarı bulunur; service-role anahtarı veya Firebase servis hesabı kullanılmaz.
- İşletme seçimi istemci tarafında `owner_id` ile sınırlandırılır; asıl yetki kontrolü Supabase RLS politikaları tarafından yapılmalıdır.
- Sipariş/ürün/kupon/bölge yazma işlemleri mevcut mobil panelin kullandığı tabloları ve alanları kullanır.
- Canlı kullanımdan önce işletme tablolarının RLS politikaları, Auth redirect URL'si ve gerçek sipariş durum geçişleri Supabase projesinde doğrulanmalıdır.
- Bu panel ana yönetici paneli değildir. Çalışan/personel yönetimi mevcut ürün kararında kapsam dışıdır.
