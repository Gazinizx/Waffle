import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

enum RegistrationDoc {
  notice('KVKK Aydınlatma Metni', Icons.privacy_tip_outlined),
  transfer('Yurt Dışına Veri Aktarımı', Icons.public_rounded),
  terms('Üyelik ve Kullanım Sözleşmesi', Icons.description_outlined),
  business('İşletme Üyeliği Ek Koşulları', Icons.storefront_outlined);

  const RegistrationDoc(this.title, this.icon);
  final String title;
  final IconData icon;
  bool get contract => this == terms || this == business;
  static const version = '2027-01-01.1';
  static Iterable<RegistrationDoc> requiredFor(String type) =>
      values.where((doc) => doc != business || type == 'business');

  Future<bool> open(BuildContext context, {bool review = false}) async =>
      await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (_) => _Reader(doc: this, review: review),
        ),
      ) ==
      true;
}

class RegistrationChecklist extends StatelessWidget {
  const RegistrationChecklist({
    super.key,
    required this.docs,
    required this.confirmed,
    required this.select,
  });
  final Iterable<RegistrationDoc> docs;
  final Set<RegistrationDoc> confirmed;
  final ValueChanged<RegistrationDoc>? select;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Kayıt belgeleri',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
              ),
            ),
            Text(
              '${confirmed.length} / ${docs.length}',
              style: TextStyle(color: color, fontWeight: FontWeight.w800),
            ),
          ],
        ),
        const SizedBox(height: 8),
        const Text(
          'Ana veritabanımız Almanya’da. Her belgeyi sonuna kadar inceleyip ilgili adımı tamamla.',
          style: TextStyle(fontSize: 13, height: 1.45),
        ),
        const SizedBox(height: 10),
        for (final doc in docs)
          Builder(
            builder: (_) {
              final done = confirmed.contains(doc);
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Material(
                  color: done
                      ? const Color(0xffedf8f1)
                      : const Color(0xfffff3f6),
                  borderRadius: BorderRadius.circular(16),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: select == null ? null : () => select!(doc),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 14,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            done ? Icons.check_circle_rounded : doc.icon,
                            color: done ? const Color(0xff136b47) : color,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  doc.title,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  done
                                      ? (doc.contract
                                            ? 'Kabul edildi'
                                            : 'Okundu')
                                      : (doc.contract
                                            ? 'İncele ve kabul et'
                                            : 'Bilgilendirmeyi oku'),
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ],
                            ),
                          ),
                          const Icon(Icons.chevron_right_rounded, size: 20),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
      ],
    );
  }
}

class _Reader extends StatefulWidget {
  const _Reader({required this.doc, required this.review});
  final RegistrationDoc doc;
  final bool review;
  @override
  State<_Reader> createState() => _ReaderState();
}

class _ReaderState extends State<_Reader> {
  final _scroll = ScrollController();
  bool _end = false;
  late Future<List<dynamic>> _sections = _load();
  Future<List<dynamic>> _load() async {
    final data = jsonDecode(
      await rootBundle.loadString(
        'assets/legal/registration-v1.json',
        cache: false,
      ),
    );
    final doc = data[widget.doc.name];
    if (data['version'] != RegistrationDoc.version ||
        doc['title'] != widget.doc.title ||
        (doc['sections'] as List).isEmpty) {
      throw const FormatException('Belge sürümü uyuşmuyor');
    }
    return doc['sections'] as List;
  }

  void _measure() {
    if (!mounted ||
        !_scroll.hasClients ||
        !_scroll.position.hasContentDimensions) {
      return;
    }
    final end = _scroll.position.extentAfter <= 1;
    if (end != _end) setState(() => _end = end);
  }

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_measure);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.review ? 'Kayıt belgeleri' : 'Bilgilendirme'),
    ),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: FutureBuilder<List<dynamic>>(
            future: _sections,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return TextButton(
                  onPressed: () => setState(() {
                    _sections = _load();
                  }),
                  child: const Text('Belge açılamadı · Yeniden dene'),
                );
              }
              if (!snapshot.hasData) return const CircularProgressIndicator();
              WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
              final doc = widget.doc;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: Scrollbar(
                      controller: _scroll,
                      child: SingleChildScrollView(
                        key: const Key('legal-scroll'),
                        controller: _scroll,
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(20),
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [
                                    Color(0xff521c35),
                                    Color(0xffb62651),
                                  ],
                                ),
                                borderRadius: BorderRadius.circular(22),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(doc.icon, color: Colors.white, size: 30),
                                  const SizedBox(height: 12),
                                  Text(
                                    doc.title,
                                    style: const TextStyle(
                                      fontSize: 22,
                                      fontWeight: FontWeight.w800,
                                      color: Colors.white,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  const Text(
                                    'Tatlı Krizim · Sürüm ${RegistrationDoc.version}',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            for (final section in snapshot.data!) ...[
                              const SizedBox(height: 22),
                              Text(
                                section[0] as String,
                                style: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                section[1] as String,
                                style: const TextStyle(
                                  fontSize: 15,
                                  height: 1.55,
                                  color: Color(0xff553744),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (widget.review)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 8, 18, 12),
                      child: FilledButton(
                        onPressed: _end
                            ? () => Navigator.pop(context, true)
                            : null,
                        child: Text(
                          !_end
                              ? 'Metnin sonuna ilerle'
                              : doc.contract
                              ? 'Okudum ve kabul ediyorum'
                              : 'Okudum, bilgilendirildim',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    ),
  );
}
