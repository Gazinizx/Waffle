import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/presentation.dart';
import '../auth/registration_documents.dart';

import '../../core/backend.dart';

const supportEmail = 'gazitasdemir46@gmail.com';
const _subject = 'Tatlı Krizim Hesap Silme Talebi';

Future<void> openPrivacyPage(BuildContext context) {
  final user = Backend.isInitialized ? Backend.client.auth.currentUser : null;
  return Navigator.of(context).push<void>(
    MaterialPageRoute(
      builder: (_) => PrivacyPage(
        requestDeletion: user == null
            ? null
            : () async {
                if (Backend.client.auth.currentUser?.id != user.id) {
                  throw StateError('Oturum değişti.');
                }
                await Backend.client.from('support_tickets').insert({
                  'user_id': user.id,
                  'subject': _subject,
                  'message':
                      'Hesabımın ve ilişkili kişisel verilerimin silinmesini talep ediyorum. Hesap kimliği: ${user.id}',
                  'status': 'open',
                });
              },
      ),
    ),
  );
}

class PrivacyPage extends StatefulWidget {
  const PrivacyPage({this.requestDeletion, super.key});

  final Future<void> Function()? requestDeletion;

  @override
  State<PrivacyPage> createState() => _PrivacyPageState();
}

class _PrivacyPageState extends State<PrivacyPage> {
  bool _sending = false;
  bool _sent = false;
  bool _failed = false;

  Future<void> _copyEmail() async {
    try {
      await Clipboard.setData(const ClipboardData(text: supportEmail));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('E-posta adresi kopyalandı.')),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('E-posta adresini seçerek kopyalayabilirsin.'),
          ),
        );
      }
    }
  }

  Future<void> _confirmDeletion() async {
    final send = widget.requestDeletion;
    if (send == null || _sending || _sent) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: const DialogHeading(
          Icons.person_remove_outlined,
          Text('Silme talebi gönderilsin mi?'),
          caution: true,
        ),
        content: const Text(
          'Destek ekibine hesap kimliğinle birlikte bir talep göndereceğiz. '
          'Hesabın hemen silinmez. Kimliğin doğrulandıktan sonra silinen bilgiler geri alınamaz.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Talep gönder'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    setState(() {
      _sending = true;
      _failed = false;
    });
    try {
      await send();
      if (mounted) setState(() => _sent = true);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Gizlilik ve hesap silme')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const _Section(
                            'Hesap silme talebi',
                            'Talebin en geç 30 gün içinde işleme alınır. Kimliğin doğrulandıktan sonra hesabın, profilin ve kullanım bilgilerin silinir veya anonimleştirilir. Yasal zorunluluklar ve uyuşmazlıklar için gerekli kayıtlar sınırlı süreyle saklanabilir.',
                          ),
                          if (_sent)
                            Semantics(
                              liveRegion: true,
                              child: const Text(
                                'Talebin destek ekibine iletildi. Hesabın henüz silinmedi.',
                              ),
                            )
                          else if (widget.requestDeletion != null) ...[
                            OutlinedButton.icon(
                              onPressed: _sending ? null : _confirmDeletion,
                              icon: const Icon(Icons.person_remove_outlined),
                              label: Text(
                                _sending
                                    ? 'Gönderiliyor…'
                                    : 'Silme talebi oluştur',
                              ),
                            ),
                            if (_failed)
                              Semantics(
                                liveRegion: true,
                                child: Text(
                                  'Talebin gönderildiğini doğrulayamadık. Bağlantını kontrol et veya e-posta ile bize ulaş.',
                                  style: TextStyle(
                                    color: Theme.of(context).colorScheme.error,
                                  ),
                                ),
                              ),
                          ],
                          const Divider(height: 30),
                          const Text(
                            'E-posta ile başvuru',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            '“$_subject” konusuyla kayıtlı e-posta adresini veya telefon numaranı ilet. Şifreni paylaşma.',
                          ),
                          const SizedBox(height: 8),
                          SelectableText(
                            supportEmail,
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.primary,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          TextButton.icon(
                            onPressed: _copyEmail,
                            icon: const Icon(Icons.copy_outlined, size: 18),
                            label: const Text('Adresi kopyala'),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  const _Section(
                    'Gizlilik politikası',
                    'Veri sorumlusu Gazi Taşdemir’e yukarıdaki e-posta adresinden ulaşabilirsin.',
                  ),
                  for (final doc in RegistrationDoc.values)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: () => doc.open(context),
                        icon: Icon(doc.icon),
                        label: Text(doc.title),
                      ),
                    ),
                  const _Section(
                    'Hesap ve sipariş bilgileri',
                    'Ad, telefon, e-posta, profil bilgileri, sipariş içeriği, tutarı, zamanı, durumu ve adresin hesap yönetimi, siparişin işletmeye iletilmesi, teslimat ve iletişim için işlenir. Kapıda nakit ödeme alınır. Kart bilgisi istenmez.',
                  ),
                  const _Section(
                    'Sadakat kartları',
                    'Katılımcı işletmelerde damgaları ve ödülleri takip etmek için hesabınla ilişkili alışveriş tutarı, işlem zamanı, damga ve ödül kayıtları tutulur. Mağazadaki işlem için oluşturduğun kod beş dakika geçerlidir.',
                  ),
                  const _Section(
                    'Konum ve görseller',
                    'İzin verirsen adres seçmek için cihaz konumun kullanılabilir. Haritada elle seçim de yapabilirsin. Yüklemek için seçtiğin profil, ürün ve işletme görselleri işlenir. Cihaz izinlerini telefon ayarlarından yönetebilirsin.',
                  ),
                  const _Section(
                    'Hizmet sağlayıcılar',
                    'Ana veritabanı Supabase’in Frankfurt (Almanya) bölgesindedir. Firebase sipariş bildirimlerinde, OpenStreetMap harita gösteriminde kullanılır. Bildirimler için cihaz belirteci, güvenlik ve hata takibi için teknik kayıtlar işlenebilir. Hizmet sağlayıcıları görevleri için gerekli verilere erişebilir.',
                  ),
                  const _Section(
                    'Saklama ve hakların',
                    'Veriler hizmetin gerektirdiği süre ve yasal saklama süreleri boyunca tutulur. KVKK madde 11 kapsamındaki bilgi, düzeltme ve silme taleplerin için veri sorumlusuna başvurabilirsin. Kanuni koşullar sağlandığında Kişisel Verileri Koruma Kuruluna şikâyet hakkın vardır.',
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section(this.title, this.text);

  final String title;
  final String text;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Semantics(
        header: true,
        child: Text(
          title,
          style: Theme.of(context).textTheme.titleMedium
              ?.copyWith(fontWeight: FontWeight.w800),
        ),
      ),
      const SizedBox(height: 6),
      Text(text, style: const TextStyle(height: 1.5, color: Color(0xFF694451))),
      const SizedBox(height: 14),
    ],
  );
}
