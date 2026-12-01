import 'package:material_ui/material_ui.dart';

import '../../core/backend.dart';

class BusinessAdminPage extends StatefulWidget {
  const BusinessAdminPage({super.key});

  @override
  State<BusinessAdminPage> createState() => _BusinessAdminPageState();
}

class _BusinessAdminPageState extends State<BusinessAdminPage> {
  late Future<List<Map<String, dynamic>>> _applications;

  @override
  void initState() {
    super.initState();
    _applications = _loadApplications();
  }

  Future<List<Map<String, dynamic>>> _loadApplications() async {
    final rows = await Backend.client
        .from('business_applications')
        .select('id,business_name,contact_phone,city,district,address,application_note,created_at,status')
        .order('created_at', ascending: false);
    return rows.map((row) => Map<String, dynamic>.from(row)).toList();
  }

  Future<void> _review(Map<String, dynamic> application, bool approve) async {
    final title = approve ? 'İşletmeyi onayla' : 'Başvuruyu reddet';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(
          approve
              ? '${application['business_name']} mağazası onaylanarak yayına alınacak ve başvuru sahibi işletme sahibi olacak.'
              : '${application['business_name']} başvurusu reddedilecek.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(approve ? 'Onayla' : 'Reddet'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      await Backend.client.rpc('review_business_application', params: {
        'p_application_id': application['id'],
        'p_approve': approve,
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(approve
              ? 'İşletme onaylandı ve mağazası oluşturuldu.'
              : 'Başvuru reddedildi.'),
        ),
      );
      setState(() => _applications = _loadApplications());
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('İşlem tamamlanamadı: $error')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Wafflecım yönetim')),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _applications,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Başvurular yüklenemedi.'),
                  TextButton(
                    onPressed: () =>
                        setState(() => _applications = _loadApplications()),
                    child: const Text('Yeniden dene'),
                  ),
                ],
              ),
            );
          }

          final applications = snapshot.data ?? [];
          final pending = applications
              .where((item) => item['status'] == 'pending')
              .toList();
          final reviewed = applications.length - pending.length;

          return RefreshIndicator(
            onRefresh: () async {
              setState(() => _applications = _loadApplications());
              await _applications;
            },
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(18),
              children: [
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: const Color(0xFF4A2B20),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.admin_panel_settings_outlined,
                          color: Color(0xFFFFD69B), size: 34),
                      const SizedBox(width: 13),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Platform yönetimi',
                                style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 18,
                                    fontWeight: FontWeight.w900)),
                            const SizedBox(height: 4),
                            Text(
                              '${pending.length} bekleyen başvuru · $reviewed değerlendirilmiş',
                              style: const TextStyle(
                                  color: Color(0xFFF4DDC7), fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                const Text('İşletme başvuruları',
                    style: TextStyle(
                        color: Color(0xFF4A2B20),
                        fontSize: 18,
                        fontWeight: FontWeight.w900)),
                const SizedBox(height: 10),
                if (applications.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(22),
                      child: Text(
                        'Henüz işletme başvurusu yok.',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                ...applications.map((application) {
                  final isPending = application['status'] == 'pending';
                  final status = application['status'] as String;
                  final location = [
                    application['district'],
                    application['city'],
                  ].where((value) => value != null && value.toString().isNotEmpty)
                      .join(' / ');
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(15),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    application['business_name'] as String,
                                    style: const TextStyle(
                                        color: Color(0xFF4A2B20),
                                        fontSize: 16,
                                        fontWeight: FontWeight.w900),
                                  ),
                                ),
                                _StatusPill(status: status),
                              ],
                            ),
                            const SizedBox(height: 10),
                            _InfoLine(Icons.phone_outlined,
                                application['contact_phone']?.toString() ?? 'Telefon belirtilmedi'),
                            if (location.isNotEmpty)
                              _InfoLine(Icons.location_on_outlined, location),
                            if ((application['address'] as String?)?.isNotEmpty == true)
                              _InfoLine(Icons.map_outlined, application['address'] as String),
                            if ((application['application_note'] as String?)?.isNotEmpty == true) ...[
                              const SizedBox(height: 8),
                              Text(
                                application['application_note'] as String,
                                style: const TextStyle(
                                    color: Color(0xFF8D7667), height: 1.4),
                              ),
                            ],
                            if (isPending) ...[
                              const SizedBox(height: 14),
                              Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton(
                                      onPressed: () => _review(application, false),
                                      child: const Text('Reddet'),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: FilledButton(
                                      onPressed: () => _review(application, true),
                                      child: const Text('Onayla'),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  );
                }),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _InfoLine extends StatelessWidget {
  const _InfoLine(this.icon, this.value);
  final IconData icon;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 16, color: const Color(0xFFD58A3A)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(value,
                  style: const TextStyle(
                      color: Color(0xFF8D7667), fontSize: 12)),
            ),
          ],
        ),
      );
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.status});
  final String status;

  @override
  Widget build(BuildContext context) {
    final label = switch (status) {
      'approved' => 'Onaylandı',
      'rejected' => 'Reddedildi',
      _ => 'Bekliyor',
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: status == 'approved'
            ? const Color(0xFFE4F2E7)
            : status == 'rejected'
                ? const Color(0xFFFBE6E2)
                : const Color(0xFFFFE8C8),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(label,
          style: const TextStyle(
              color: Color(0xFF80502F),
              fontSize: 10,
              fontWeight: FontWeight.w800)),
    );
  }
}
