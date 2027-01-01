# Kayıt belgeleri 1.0.5+6

Uygulama kayıt ekranında paketle gelen `assets/legal/registration-v1.json` metinlerini gösterir. Kullanıcı her metnin sonuna gelince o belgeye ait düğme etkinleşir. Bilgilendirme beyanı ile sözleşme kabulü ayrı işlemlerdir. Müşteri için üç, işletme için dört beyan gerekir. Hesap türü, ad, telefon veya e-posta değişince beyanlar sıfırlanır. İşletme onayı ve satışa aracılık süreci bu kayıttan ayrıdır.

## Yayın öncesi kontrol

- Veri sorumlusunun kimliğini, başvuru kanallarını, hizmet sağlayıcıları, aktarılan veri kategorilerini, saklama sürelerini ve hukuki sebepleri fiilî süreçlerle karşılaştırın.
- Supabase ana veritabanı Frankfurt bölgesindedir. Alt işleyenler, yedekler, kimlik doğrulama e-postaları, Firebase ve harita trafiği için alıcı ve ülke envanterini doğrulayın. Her düzenli yurt dışı aktarımı için KVKK m.9 şartlarını değerlendirin ve belgeleyin. Bir okuma beyanı bu şartları sağlamaz. KVKK standart sözleşmesi kullanılıyorsa uygun sözleşme türünü, imzaları ve beş iş günü içinde Kuruma bildirimi kontrol edin.
- Yetkili hukuk incelemesinden sonra aynı içerikleri uygulamada ve web sayfasında yayımlayın. İçerik değişirse JSON, Dart ve sunucudaki sürümleri birlikte değiştirin. Önceki metinleri ilgili sürümle arşivleyin.
- Test ortamında yeni sürümü ve `supabase/migrations/20270101160425_registration_documents.sql` dosyasını birlikte deneyin. Tetikleyici her yeni auth.users kaydını kontrol eder. Eski istemciler, yönetici davetleri ve gerekli alanları sağlamayan diğer kayıt kanalları reddedilir. Mevcut hesaplarda oturum açma ve parola yenileme bu ekleme tetikleyicisini çalıştırmaz.
- Yeni istemci kullanıma sunulmadan canlıda zorunluluğu açmak eski sürümlerde yeni üyeliği engeller. Geçişi buna göre planlayın. Yalnızca istemcinin yüklenmesi sunucu korumasını etkinleştirmez.
- Sunucu, kabul edilen sürüm ve beyanları kullanıcı kimliği ve sunucu zamanı ile özel tabloda tutar. Kayıtlar hesap silindiğinde silinir. Doğrudan API istemcileri de doğru sürüm ve beyanları iletebilir. Metnin gerçekten okunması teknik olarak kanıtlanamaz.
- Doğrulama için `flutter test` ve `node test/sql/registration.mjs` kullanın. İkinci test yerel bellekte çalışır ve @electric-sql/pglite 0.6.4 gerektirir.
