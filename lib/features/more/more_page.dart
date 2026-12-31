import 'package:material_ui/material_ui.dart';

import '../../core/presentation.dart';

import '../discover/promotions.dart';
import 'privacy_page.dart';

class MorePage extends StatefulWidget {
  const MorePage({super.key});

  @override
  State<MorePage> createState() => _MorePageState();
}

class _MorePageState extends State<MorePage> {
  late Future<List<Map<String, dynamic>>> _campaignsFuture;

  @override
  void initState() {
    super.initState();
    _campaignsFuture = loadActivePromotions();
  }

  Future<void> _showInfo(
    String title,
    String body, {
    List<(String, String)> answers = const [],
  }) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        scrollable: true,
        title: DialogHeading(
          Icons.info_outline_rounded,
          Text(
            title,
            style: const TextStyle(
              color: Color(0xFF40202D),
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (body.isNotEmpty)
                SelectableText(
                  body,
                  style: const TextStyle(color: Color(0xFF694451), height: 1.5),
                ),
              for (final (question, answer) in answers) ...[
                Text(
                  question,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                Text(
                  answer,
                  style: const TextStyle(
                    color: Color(0xFF694451),
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 16),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Kapat'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Kampanyalar')),
    body: FutureBuilder<List<Map<String, dynamic>>>(
      future: _campaignsFuture,
      builder: (context, snapshot) {
        final campaigns = snapshot.data ?? const <Map<String, dynamic>>[];
        return ListView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Aktif kampanyalar',
                    style: TextStyle(
                      color: Color(0xFF40202D),
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                if (!snapshot.hasError &&
                    snapshot.connectionState != ConnectionState.waiting)
                  Text(
                    '${campaigns.length} fırsat',
                    style: const TextStyle(
                      color: Color(0xFFB62651),
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            if (snapshot.connectionState == ConnectionState.waiting)
              const Padding(
                padding: EdgeInsets.all(28),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (snapshot.hasError || campaigns.isEmpty)
              Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xFFF2D5DE)),
                ),
                child: Column(
                  children: [
                    const Icon(
                      Icons.redeem_rounded,
                      color: Color(0xFFB62651),
                      size: 38,
                    ),
                    const SizedBox(height: 9),
                    Text(
                      snapshot.hasError
                          ? 'Kampanyalar yüklenemedi'
                          : 'Şu anda aktif kampanya yok',
                      style: const TextStyle(
                        color: Color(0xFF40202D),
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      snapshot.hasError
                          ? 'İnternet bağlantını kontrol edip yeniden dene.'
                          : 'Yeni fırsatlar yayınlandığında burada görebileceksin.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Color(0xFF775563),
                        fontSize: 13,
                      ),
                    ),
                    if (snapshot.hasError)
                      TextButton(
                        onPressed: () => setState(() {
                          _campaignsFuture = loadActivePromotions();
                        }),
                        child: const Text('Yeniden dene'),
                      ),
                  ],
                ),
              )
            else
              for (final item in campaigns)
                Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(21),
                    border: Border.all(color: const Color(0xFFF2D5DE)),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x1417131C),
                        blurRadius: 12,
                        offset: Offset(0, 4),
                      ),
                    ],
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if ((item['image_url'] as String? ?? '').isNotEmpty)
                        SizedBox(
                          height: 150,
                          width: double.infinity,
                          child: Image.network(
                            item['image_url'] as String,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => const ColoredBox(
                              color: Color(0xFFFCF1F6),
                              child: Center(
                                child: Icon(
                                  Icons.local_offer_rounded,
                                  color: Color(0xFFB62651),
                                  size: 42,
                                ),
                              ),
                            ),
                          ),
                        ),
                      Padding(
                        padding: const EdgeInsets.all(15),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF7EAF1),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: const Text(
                                    'AKTİF FIRSAT',
                                    style: TextStyle(
                                      color: Color(0xFFB62651),
                                      fontSize: 11,
                                      letterSpacing: .6,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ),
                                const Spacer(),
                                const Icon(
                                  Icons.local_offer_rounded,
                                  color: Color(0xFFB62651),
                                  size: 18,
                                ),
                              ],
                            ),
                            const SizedBox(height: 9),
                            Text(
                              item['title'] as String,
                              style: const TextStyle(
                                color: Color(0xFF40202D),
                                fontSize: 16,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            if ((item['description'] as String? ?? '')
                                .isNotEmpty) ...[
                              const SizedBox(height: 5),
                              Text(
                                item['description'] as String,
                                style: const TextStyle(
                                  color: Color(0xFF775563),
                                  fontSize: 13,
                                  height: 1.4,
                                ),
                              ),
                            ],
                            if ((item['ends_at'] as String? ?? '')
                                .isNotEmpty) ...[
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  const Icon(
                                    Icons.schedule_rounded,
                                    size: 14,
                                    color: Color(0xFF775563),
                                  ),
                                  const SizedBox(width: 5),
                                  Expanded(
                                    child: Text(
                                      _deadline(item['ends_at'] as String),
                                      style: const TextStyle(
                                        color: Color(0xFF775563),
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
            const SizedBox(height: 18),
            const Text(
              'Yardım ve bilgi',
              style: TextStyle(
                color: Color(0xFF40202D),
                fontSize: 17,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 9),
            _MoreTile(
              icon: Icons.help_outline_rounded,
              title: 'Sıkça Sorulan Sorular',
              subtitle: 'Sipariş ve hesap hakkında',
              onTap: () => _showInfo(
                'Sıkça Sorulan Sorular',
                '',
                answers: const [
                  (
                    'Nasıl sipariş veririm?',
                    'Önce teslimat adresini seç. Bir işletmenin menüsünden ürünleri sepetine ekle ve siparişini onayla.',
                  ),
                  (
                    'Ödemeyi nasıl yaparım?',
                    'Siparişini teslim alırken kapıda nakit ödeyebilirsin.',
                  ),
                  (
                    'Siparişim nerede?',
                    'Siparişler bölümünde aktif siparişine dokunarak durumunu takip edebilirsin.',
                  ),
                  (
                    'Nasıl yardım alırım?',
                    'Profilindeki Yardım ve destek bölümünden sipariş numaranla talep oluşturabilirsin.',
                  ),
                ],
              ),
            ),
            _MoreTile(
              icon: Icons.description_outlined,
              title: 'Kullanım Koşulları',
              subtitle: 'Uygulama kullanım esasları',
              onTap: () => _showInfo(
                'Kullanım Koşulları',
                'Tatlı Krizim, bağımsız işletmelerin ürünlerini müşterilere ulaştırmasına yardımcı olan bir sipariş platformudur. Siparişin hazırlanması ve teslimatı ilgili işletmenin sorumluluğundadır.',
              ),
            ),
            _MoreTile(
              icon: Icons.lock_outline_rounded,
              title: 'Gizlilik ve hesap silme',
              subtitle: 'Kişisel veriler ve hakların',
              onTap: () => openPrivacyPage(context),
            ),
            _MoreTile(
              icon: Icons.support_agent_rounded,
              title: 'İletişim',
              subtitle: 'Yardım ve destek',
              onTap: () => _showInfo(
                'İletişim',
                'Profil bölümündeki Yardım ve destek alanından talep gönderebilir veya $supportEmail adresine yazabilirsin.',
              ),
            ),
            _MoreTile(
              icon: Icons.info_outline_rounded,
              title: 'Uygulama Hakkında',
              subtitle: 'Tatlı Krizim hakkında',
              onTap: () => _showInfo(
                'Tatlı Krizim',
                'Tatlı Krizim, farklı işletmelerin lezzetlerini tek uygulamada keşfetmeni ve sipariş vermeni sağlar.',
              ),
            ),
          ],
        );
      },
    ),
  );
}

class _MoreTile extends StatelessWidget {
  const _MoreTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 9),
    child: Card(
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 4),
        leading: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: const Color(0xFFFFE8EF),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(icon, color: const Color(0xFFB62651), size: 22),
        ),
        title: Text(
          title,
          style: const TextStyle(
            color: Color(0xFF40202D),
            fontWeight: FontWeight.w700,
          ),
        ),
        subtitle: Text(
          subtitle,
          style: const TextStyle(color: Color(0xFF775563), fontSize: 13),
        ),
        trailing: const Icon(
          Icons.chevron_right_rounded,
          color: Color(0xFF775563),
        ),
        onTap: onTap,
      ),
    ),
  );
}

String _deadline(String value) {
  final date = DateTime.tryParse(value)?.toLocal();
  if (date == null) return 'Son tarih belirtilmedi';
  String pad(int n) => n.toString().padLeft(2, '0');
  return 'Son tarih ${pad(date.day)}.${pad(date.month)}.${date.year} · ${pad(date.hour)}.${pad(date.minute)}';
}
