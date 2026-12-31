import 'package:material_ui/material_ui.dart';

import '../../core/presentation.dart';

import '../../core/backend.dart';
import '../more/privacy_page.dart';
import '../../core/notification_service.dart';

class BusinessAdminPage extends StatefulWidget {
  const BusinessAdminPage({super.key});

  @override
  State<BusinessAdminPage> createState() => _BusinessAdminPageState();
}

class _BusinessAdminPageState extends State<BusinessAdminPage> {
  late Future<List<Map<String, dynamic>>> _applications;
  late Future<List<Map<String, dynamic>>> _businesses;
  late Future<List<Map<String, dynamic>>> _promotions;
  late Future<List<Map<String, dynamic>>> _tickets;

  Future<void> _signOut() async {
    await NotificationService.unregisterCurrentDevice();
    await Backend.client.auth.signOut();
  }

  // Secondary sections can finish before the applications list mounts
  // their FutureBuilders. Each section displays its own error on attachment.
  @override
  void initState() {
    super.initState();
    _applications = _loadApplications();
    _businesses = _loadBusinesses()..ignore();
    _promotions = _loadPromotions()..ignore();
    _tickets = _loadTickets()..ignore();
  }

  Future<List<Map<String, dynamic>>> _loadApplications() async {
    final rows = await Backend.client
        .from('business_applications')
        .select(
          'id,business_name,contact_phone,city,district,address,application_note,created_at,status',
        )
        .order('created_at', ascending: false);
    return rows.map((row) => Map<String, dynamic>.from(row)).toList();
  }

  Future<List<Map<String, dynamic>>> _loadBusinesses() async {
    final rows = await Backend.client
        .from('businesses')
        .select('id,name,status,city,district,created_at')
        .order('created_at', ascending: false);
    return rows.map((row) => Map<String, dynamic>.from(row)).toList();
  }

  Future<List<Map<String, dynamic>>> _loadPromotions() async {
    final rows = await Backend.client
        .from('platform_promotions')
        .select('id,title,description,image_url,is_active,starts_at,ends_at')
        .order('created_at', ascending: false);
    return rows.map((row) => Map<String, dynamic>.from(row)).toList();
  }

  Future<List<Map<String, dynamic>>> _loadTickets() async {
    final rows = await Backend.client
        .from('support_tickets')
        .select('id,subject,message,status,created_at,business_id,user_id')
        .order('created_at', ascending: false);
    return rows.map((row) => Map<String, dynamic>.from(row)).toList();
  }

  void _refreshAll() {
    if (!mounted) return;
    setState(() {
      _applications = _loadApplications();
      _businesses = _loadBusinesses()..ignore();
      _promotions = _loadPromotions()..ignore();
      _tickets = _loadTickets()..ignore();
    });
  }

  Future<void> _setBusinessStatus(
    Map<String, dynamic> business,
    bool active,
  ) async {
    try {
      await Backend.client
          .from('businesses')
          .update({'status': active ? 'active' : 'suspended'})
          .eq('id', business['id'] as String);
      _refreshAll();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('İşletme durumu güncellenemedi. Lütfen tekrar dene.'),
          ),
        );
      }
    }
  }

  Future<void> _setPromotionActive(
    Map<String, dynamic> promotion,
    bool active,
  ) async {
    try {
      await Backend.client
          .from('platform_promotions')
          .update({'is_active': active})
          .eq('id', promotion['id'] as String);
      _refreshAll();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Kampanya güncellenemedi. Lütfen tekrar dene.'),
          ),
        );
      }
    }
  }

  Future<void> _setTicketStatus(
    Map<String, dynamic> ticket,
    String status,
  ) async {
    try {
      await Backend.client
          .from('support_tickets')
          .update({'status': status})
          .eq('id', ticket['id'] as String);
      _refreshAll();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Destek talebi güncellenemedi. Lütfen tekrar dene.'),
          ),
        );
      }
    }
  }

  Future<void> _addPromotion() async {
    final title = TextEditingController();
    final description = TextEditingController();
    final image = TextEditingController();
    final form = GlobalKey<FormState>();
    final saved = await showEditorDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        scrollable: true,
        title: const DialogHeading(
          Icons.campaign_outlined,
          Text('Yeni kampanya'),
        ),
        content: Form(
          key: form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Kampanyanı taslak olarak kaydet. Hazır olduğunda listeden yayına alabilirsin.',
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: title,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Başlık',
                  prefixIcon: Icon(Icons.local_offer_outlined),
                ),
                validator: (value) => (value ?? '').trim().isEmpty
                    ? 'Kampanya başlığı gir.'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: description,
                minLines: 2,
                maxLines: 4,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Açıklama',
                  alignLabelWithHint: true,
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: image,
                keyboardType: TextInputType.url,
                decoration: const InputDecoration(
                  labelText: 'Görsel bağlantısı',
                  hintText: 'https://',
                  prefixIcon: Icon(Icons.link_rounded),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) return null;
                  final url = Uri.tryParse(value.trim());
                  return url == null ||
                          url.scheme != 'https' ||
                          url.host.isEmpty
                      ? 'Geçerli bir HTTPS bağlantısı gir.'
                      : null;
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) {
                Navigator.pop(dialogContext, true);
              }
            },
            child: const Text('Taslağı kaydet'),
          ),
        ],
      ),
    );
    if (saved == true && mounted && title.text.trim().isNotEmpty) {
      try {
        await Backend.client.from('platform_promotions').insert({
          'title': title.text.trim(),
          'description': description.text.trim().isEmpty
              ? null
              : description.text.trim(),
          'image_url': image.text.trim().isEmpty ? null : image.text.trim(),
          'created_by': Backend.client.auth.currentUser?.id,
          'is_active': false,
        });
        _refreshAll();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Kampanya taslak olarak kaydedildi.')),
          );
        }
      } catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Kampanya oluşturulamadı. Lütfen tekrar dene.'),
            ),
          );
        }
      }
    }
    title.dispose();
    description.dispose();
    image.dispose();
  }

  Future<void> _review(Map<String, dynamic> application, bool approve) async {
    final title = approve ? 'İşletmeyi onayla' : 'Başvuruyu reddet';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        scrollable: true,
        title: DialogHeading(
          approve ? Icons.verified_outlined : Icons.block_rounded,
          Text(title),
        ),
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
      await Backend.client.rpc(
        'review_business_application',
        params: {'p_application_id': application['id'], 'p_approve': approve},
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            approve
                ? 'İşletme onaylandı ve mağazası oluşturuldu.'
                : 'Başvuru reddedildi.',
          ),
        ),
      );
      _refreshAll();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('İşlem tamamlanamadı. Lütfen tekrar dene.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Yönetim paneli'),
        actions: [
          IconButton(
            icon: const Icon(Icons.privacy_tip_outlined),
            tooltip: 'Gizlilik ve hesap silme',
            onPressed: () => openPrivacyPage(context),
          ),
          IconButton(
            tooltip: 'Çıkış yap',
            onPressed: _signOut,
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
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
                    onPressed: _refreshAll,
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
              _refreshAll();
              await _applications.then<void>((_) {}, onError: (Object _) {});
            },
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(18),
              children: [
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: const Color(0xFF40202D),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.admin_panel_settings_outlined,
                        color: Color(0xFFFFF0F4),
                        size: 34,
                      ),
                      const SizedBox(width: 13),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Platform yönetimi',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${pending.length} bekleyen başvuru · $reviewed değerlendirilmiş',
                              style: const TextStyle(
                                color: Color(0xFFFFE4EB),
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                const Text(
                  'İşletme başvuruları',
                  style: TextStyle(
                    color: Color(0xFF40202D),
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                ),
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
                  final location =
                      [application['district'], application['city']]
                          .where(
                            (value) =>
                                value != null && value.toString().isNotEmpty,
                          )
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
                                      color: Color(0xFF40202D),
                                      fontSize: 16,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ),
                                _StatusPill(status: status),
                              ],
                            ),
                            const SizedBox(height: 10),
                            _InfoLine(
                              Icons.phone_outlined,
                              application['contact_phone']?.toString() ??
                                  'Telefon belirtilmedi',
                            ),
                            if (location.isNotEmpty)
                              _InfoLine(Icons.location_on_outlined, location),
                            if ((application['address'] as String?)
                                    ?.isNotEmpty ==
                                true)
                              _InfoLine(
                                Icons.map_outlined,
                                application['address'] as String,
                              ),
                            if ((application['application_note'] as String?)
                                    ?.isNotEmpty ==
                                true) ...[
                              const SizedBox(height: 8),
                              Text(
                                application['application_note'] as String,
                                style: const TextStyle(
                                  color: Color(0xFF8D6875),
                                  height: 1.4,
                                ),
                              ),
                            ],
                            if (isPending) ...[
                              const SizedBox(height: 14),
                              Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton(
                                      onPressed: () =>
                                          _review(application, false),
                                      child: const Text('Reddet'),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: FilledButton(
                                      onPressed: () =>
                                          _review(application, true),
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
                const SizedBox(height: 22),
                FutureBuilder<List<Map<String, dynamic>>>(
                  future: _businesses,
                  builder: (context, snapshot) {
                    final rows =
                        snapshot.data ?? const <Map<String, dynamic>>[];
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'İşletme yönetimi',
                          style: TextStyle(
                            color: Color(0xFF40202D),
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 8),
                        if (snapshot.hasError)
                          const Text('İşletmeler yüklenemedi.')
                        else if (snapshot.connectionState ==
                                ConnectionState.done &&
                            rows.isEmpty)
                          const Text('Henüz işletme yok.'),
                        ...rows.map(
                          (business) => Card(
                            margin: const EdgeInsets.only(bottom: 8),
                            child: SwitchListTile(
                              title: Text(business['name'] as String),
                              subtitle: Text(
                                [
                                  if ((business['district'] as String?)
                                          ?.isNotEmpty ==
                                      true)
                                    business['district'],
                                  switch (business['status']) {
                                    'active' => 'Yayında',
                                    'suspended' => 'Askıya alındı',
                                    _ => 'Onay bekliyor',
                                  },
                                ].join(' · '),
                              ),
                              value: business['status'] == 'active',
                              onChanged: (value) =>
                                  _setBusinessStatus(business, value),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 22),
                FutureBuilder<List<Map<String, dynamic>>>(
                  future: _promotions,
                  builder: (context, snapshot) {
                    final rows =
                        snapshot.data ?? const <Map<String, dynamic>>[];
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Expanded(
                              child: Text(
                                'Kampanyalar',
                                style: TextStyle(
                                  color: Color(0xFF40202D),
                                  fontSize: 18,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                            TextButton.icon(
                              onPressed: _addPromotion,
                              icon: const Icon(Icons.add),
                              label: const Text('Yeni kampanya'),
                            ),
                          ],
                        ),
                        if (snapshot.hasError)
                          const Text('Kampanyalar yüklenemedi.')
                        else if (snapshot.connectionState ==
                                ConnectionState.done &&
                            rows.isEmpty)
                          const Text('Henüz kampanya oluşturulmadı.'),
                        ...rows.map(
                          (promotion) => Card(
                            margin: const EdgeInsets.only(bottom: 8),
                            child: SwitchListTile(
                              title: Text(promotion['title'] as String),
                              subtitle: Text(
                                promotion['description'] as String? ??
                                    'Açıklama yok',
                              ),
                              value: promotion['is_active'] as bool,
                              onChanged: (value) =>
                                  _setPromotionActive(promotion, value),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 22),
                FutureBuilder<List<Map<String, dynamic>>>(
                  future: _tickets,
                  builder: (context, snapshot) {
                    final rows =
                        snapshot.data ?? const <Map<String, dynamic>>[];
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Destek talepleri',
                          style: TextStyle(
                            color: Color(0xFF40202D),
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 8),
                        if (snapshot.hasError)
                          const Text('Destek talepleri yüklenemedi.')
                        else if (snapshot.connectionState ==
                                ConnectionState.done &&
                            rows.isEmpty)
                          const Text('Şu anda bir destek talebi yok.'),
                        ...rows.map(
                          (ticket) => Card(
                            margin: const EdgeInsets.only(bottom: 8),
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    ticket['subject'] as String,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 5),
                                  Text(
                                    ticket['message'] as String,
                                    style: const TextStyle(
                                      color: Color(0xFF8D6875),
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  DropdownButtonFormField<String>(
                                    key: ValueKey((
                                      ticket['id'],
                                      ticket['status'],
                                    )),
                                    isExpanded: true,
                                    initialValue: ticket['status'] as String,
                                    decoration: const InputDecoration(
                                      labelText: 'Talep durumu',
                                    ),
                                    items: const [
                                      DropdownMenuItem(
                                        value: 'open',
                                        child: Text('Açık'),
                                      ),
                                      DropdownMenuItem(
                                        value: 'in_progress',
                                        child: Text('İşlemde'),
                                      ),
                                      DropdownMenuItem(
                                        value: 'resolved',
                                        child: Text('Çözüldü'),
                                      ),
                                      DropdownMenuItem(
                                        value: 'closed',
                                        child: Text('Kapatıldı'),
                                      ),
                                    ],
                                    onChanged: (value) {
                                      if (value != null) {
                                        _setTicketStatus(ticket, value);
                                      }
                                    },
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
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
        Icon(icon, size: 16, color: const Color(0xFFB62651)),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(color: Color(0xFF8D6875), fontSize: 12),
          ),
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
            ? const Color(0xFFFFF0F4)
            : status == 'rejected'
            ? const Color(0xFFFFE4EB)
            : const Color(0xFFFFE4EB),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: Color(0xFFB62651),
          fontSize: 10,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}
