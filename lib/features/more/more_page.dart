import 'package:material_ui/material_ui.dart';

import '../../core/backend.dart';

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
    _campaignsFuture = _loadCampaigns();
  }

  Future<List<Map<String, dynamic>>> _loadCampaigns() async {
    if (!Backend.isInitialized) return [];
    try {
      final rows = await Backend.client
          .from('platform_promotions')
          .select('id,title,description,image_url,starts_at,ends_at')
          .eq('is_active', true)
          .order('created_at', ascending: false);
      final now = DateTime.now().toUtc();
      return rows.map((row) => Map<String, dynamic>.from(row)).where((row) {
        final start = DateTime.tryParse(row['starts_at'] as String? ?? '');
        final end = DateTime.tryParse(row['ends_at'] as String? ?? '');
        return (start == null || !start.isAfter(now)) &&
            (end == null || end.isAfter(now));
      }).toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> _showCampaigns() async {
    final campaigns = await _campaignsFuture;
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFFFFFFFF),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Kampanyalar',
                  style: TextStyle(
                      color: Color(0xFF25213A),
                      fontWeight: FontWeight.w900,
                      fontSize: 20)),
              const SizedBox(height: 14),
              if (campaigns.isEmpty)
                const Text('Şu anda aktif kampanya bulunmuyor.',
                    style: TextStyle(color: Color(0xFF766F7E))),
              for (final item in campaigns)
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.local_offer_rounded,
                        color: Color(0xFFF05A5F)),
                    title: Text(item['title'] as String),
                    subtitle: Text(item['description'] as String? ?? ''),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showInfo(String title, String body) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFFFFFFFF),
        title: Text(title,
            style: const TextStyle(
                color: Color(0xFF25213A), fontWeight: FontWeight.w900)),
        content: Text(body,
            style: const TextStyle(color: Color(0xFF766F7E), height: 1.45)),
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
        appBar: AppBar(title: const Text('Daha Fazla')),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                gradient: const LinearGradient(
                  colors: [Color(0xFFD94C68), Color(0xFFFFEDE2)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                border: Border.all(color: const Color(0xFFF05A5F).withValues(alpha: 0.6)),
              ),
              child: const Row(
                children: [
                  Icon(Icons.icecream_rounded,
                      size: 42, color: Color(0xFFF05A5F)),
                  SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Wafflecım',
                            style: TextStyle(
                                color: Color(0xFF25213A),
                                fontSize: 21,
                                fontWeight: FontWeight.w900)),
                        Text('Tatlı mutluluk, bir dokunuş uzağında.',
                            style: TextStyle(color: Color(0xFF766F7E))),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            _MoreTile(
              icon: Icons.card_giftcard_rounded,
              title: 'Kampanyalar',
              subtitle: 'Aktif fırsatları keşfet',
              onTap: _showCampaigns,
            ),
            _MoreTile(
              icon: Icons.help_outline_rounded,
              title: 'Sıkça Sorulan Sorular',
              subtitle: 'Sipariş ve hesap hakkında',
              onTap: () => _showInfo('Sıkça Sorulan Sorular',
                  'Sipariş vermek için bir işletme seç, ürünlerini sepete ekle ve ödeme adımını tamamla. Siparişinin durumunu Siparişlerim bölümünden takip edebilirsin. İptal ve teslimat koşulları işletmeye göre değişebilir.'),
            ),
            _MoreTile(
              icon: Icons.description_outlined,
              title: 'Kullanım Koşulları',
              subtitle: 'Uygulama kullanım esasları',
              onTap: () => _showInfo('Kullanım Koşulları',
                  'Wafflecım, bağımsız işletmelerin ürünlerini müşterilere ulaştırmasına yardımcı olan bir sipariş platformudur. Siparişin hazırlanması ve teslimatı ilgili işletmenin sorumluluğundadır.'),
            ),
            _MoreTile(
              icon: Icons.lock_outline_rounded,
              title: 'Gizlilik Politikası',
              subtitle: 'Verilerinin korunması',
              onTap: () => _showInfo('Gizlilik Politikası',
                  'Hesap, sipariş ve uygulama işlevleri için gerekli bilgiler güvenli hizmet sağlayıcılarında işlenir. Hesap verilerine erişim yetkilendirme kurallarıyla sınırlandırılır.'),
            ),
            _MoreTile(
              icon: Icons.support_agent_rounded,
              title: 'İletişim',
              subtitle: 'Yardım ve destek',
              onTap: () => _showInfo('İletişim',
                  'Destek talebini Profilim bölümündeki Yardım ve Destek alanından iletebilirsin.'),
            ),
            _MoreTile(
              icon: Icons.info_outline_rounded,
              title: 'Uygulama Hakkında',
              subtitle: 'Wafflecım hakkında',
              onTap: () => _showInfo('Wafflecım',
                  'Wafflecım, farklı işletmelerin lezzetlerini tek uygulamada keşfetmeni ve sipariş vermeni sağlar.'),
            ),
          ],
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
            leading: Icon(icon, color: const Color(0xFFF05A5F), size: 23),
            title: Text(title,
                style: const TextStyle(
                    color: Color(0xFF25213A), fontWeight: FontWeight.w700)),
            subtitle: Text(subtitle,
                style: const TextStyle(color: Color(0xFF766F7E), fontSize: 11)),
            trailing: const Icon(Icons.chevron_right_rounded,
                color: Color(0xFF766F7E)),
            onTap: onTap,
          ),
        ),
      );
}
