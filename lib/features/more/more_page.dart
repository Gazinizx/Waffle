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

  Future<void> _showInfo(String title, String body) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFFFFFFFF),
        title: Text(title,
            style: const TextStyle(
                color: Color(0xFF17131C), fontWeight: FontWeight.w900)),
        content: Text(body,
            style: const TextStyle(color: Color(0xFF766A78), height: 1.45)),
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
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                gradient: const LinearGradient(
                  colors: [Color(0xFFB85A91), Color(0xFFFCF1F6)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                border: Border.all(color: const Color(0xFFB85A91).withValues(alpha: 0.6)),
              ),
              child: const Row(
                children: [
                  Icon(Icons.icecream_rounded,
                      size: 42, color: Color(0xFFB85A91)),
                  SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Tatlı Krizim',
                            style: TextStyle(
                                color: Color(0xFF17131C),
                                fontSize: 21,
                                fontWeight: FontWeight.w900)),
                        Text('Tatlı mutluluk, bir dokunuş uzağında.',
                            style: TextStyle(color: Color(0xFF766A78))),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(19),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(23),
                gradient: const LinearGradient(
                  colors: [Color(0xFF59345F), Color(0xFFB85A91), Color(0xFFB85A91)],
                  begin: Alignment.topLeft, end: Alignment.bottomRight,
                ),
                boxShadow: const [BoxShadow(color: Color(0x22D94C68), blurRadius: 18, offset: Offset(0, 7))],
              ),
              child: Row(children: [
                const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('TATLI KRİZİM FIRSATLARI', style: TextStyle(
                    color: Color(0xFFF7EAF1), fontSize: 9, letterSpacing: 1.3, fontWeight: FontWeight.w900)),
                  SizedBox(height: 8),
                  Text('Tatlı fırsatları\nkaçırma!', style: TextStyle(
                    color: Colors.white, fontSize: 22, height: 1.08, fontWeight: FontWeight.w900)),
                  SizedBox(height: 7),
                  Text('Sana özel fırsatları burada keşfet.', style: TextStyle(color: Color(0xFFF7EAF1), fontSize: 11)),
                ])),
                Container(width: 62, height: 62, decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: .16), shape: BoxShape.circle),
                  child: const Icon(Icons.local_offer_rounded, color: Colors.white, size: 30)),
              ]),
            ),
            const SizedBox(height: 20),
            Row(children: [
              const Expanded(child: Text('Aktif kampanyalar', style: TextStyle(
                color: Color(0xFF17131C), fontSize: 18, fontWeight: FontWeight.w900))),
              if (!snapshot.hasError && snapshot.connectionState != ConnectionState.waiting)
                Text('${campaigns.length} fırsat', style: const TextStyle(
                  color: Color(0xFFB85A91), fontSize: 11, fontWeight: FontWeight.w800)),
            ]),
            const SizedBox(height: 10),
            if (snapshot.connectionState == ConnectionState.waiting)
              const Padding(padding: EdgeInsets.all(28), child: Center(child: CircularProgressIndicator()))
            else if (snapshot.hasError || campaigns.isEmpty)
              Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xFFE9DDE7))),
                child: Column(children: [
                  const Icon(Icons.redeem_rounded, color: Color(0xFFB85A91), size: 38),
                  const SizedBox(height: 9),
                  Text(snapshot.hasError ? 'Kampanyalar yüklenemedi' : 'Şu anda aktif kampanya yok',
                    style: const TextStyle(color: Color(0xFF17131C), fontWeight: FontWeight.w900)),
                  const SizedBox(height: 5),
                  const Text('Yeni fırsatlar yayınlandığında burada görebileceksin.',
                    textAlign: TextAlign.center, style: TextStyle(color: Color(0xFF766A78), fontSize: 11)),
                  if (snapshot.hasError)
                    TextButton(onPressed: () => setState(() => _campaignsFuture = _loadCampaigns()),
                      child: const Text('Yeniden dene')),
                ]),
              )
            else
              for (final item in campaigns)
                Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(21),
                    border: Border.all(color: const Color(0xFFE9DDE7)),
                    boxShadow: const [BoxShadow(color: Color(0x1417131C), blurRadius: 12, offset: Offset(0, 4))]),
                  clipBehavior: Clip.antiAlias,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    if ((item['image_url'] as String? ?? '').isNotEmpty)
                      SizedBox(height: 150, width: double.infinity,
                        child: Image.network(item['image_url'] as String, fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => const ColoredBox(color: Color(0xFFFCF1F6),
                            child: Center(child: Icon(Icons.local_offer_rounded, color: Color(0xFFB85A91), size: 42))))),
                    Padding(padding: const EdgeInsets.all(15), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Container(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                          decoration: BoxDecoration(color: const Color(0xFFF7EAF1), borderRadius: BorderRadius.circular(12)),
                          child: const Text('AKTİF FIRSAT', style: TextStyle(color: Color(0xFFB85A91),
                            fontSize: 9, letterSpacing: .6, fontWeight: FontWeight.w900))),
                        const Spacer(),
                        const Icon(Icons.local_offer_rounded, color: Color(0xFFB85A91), size: 18),
                      ]),
                      const SizedBox(height: 9),
                      Text(item['title'] as String, style: const TextStyle(
                        color: Color(0xFF17131C), fontSize: 16, fontWeight: FontWeight.w900)),
                      if ((item['description'] as String? ?? '').isNotEmpty) ...[
                        const SizedBox(height: 5),
                        Text(item['description'] as String, style: const TextStyle(
                          color: Color(0xFF766A78), fontSize: 12, height: 1.4)),
                      ],
                      if ((item['ends_at'] as String? ?? '').isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Row(children: [
                          const Icon(Icons.schedule_rounded, size: 14, color: Color(0xFF766A78)),
                          const SizedBox(width: 5),
                          Text('Son tarih: ${DateTime.tryParse(item['ends_at'] as String)?.toLocal().toString().substring(0, 16) ?? 'Belirtilmedi'}',
                            style: const TextStyle(color: Color(0xFF766A78), fontSize: 10, fontWeight: FontWeight.w600)),
                        ]),
                      ],
                    ])),
                  ]),
                ),
            const SizedBox(height: 18),
            const Text('Yardım ve bilgi', style: TextStyle(
              color: Color(0xFF17131C), fontSize: 17, fontWeight: FontWeight.w900)),
            const SizedBox(height: 9),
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
                  'Tatlı Krizim, bağımsız işletmelerin ürünlerini müşterilere ulaştırmasına yardımcı olan bir sipariş platformudur. Siparişin hazırlanması ve teslimatı ilgili işletmenin sorumluluğundadır.'),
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
              subtitle: 'Tatlı Krizim hakkında',
              onTap: () => _showInfo('Tatlı Krizim',
                  'Tatlı Krizim, farklı işletmelerin lezzetlerini tek uygulamada keşfetmeni ve sipariş vermeni sağlar.'),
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
            leading: Icon(icon, color: const Color(0xFFB85A91), size: 23),
            title: Text(title,
                style: const TextStyle(
                    color: Color(0xFF17131C), fontWeight: FontWeight.w700)),
            subtitle: Text(subtitle,
                style: const TextStyle(color: Color(0xFF766A78), fontSize: 11)),
            trailing: const Icon(Icons.chevron_right_rounded,
                color: Color(0xFF766A78)),
            onTap: onTap,
          ),
        ),
      );
}
