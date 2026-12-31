import 'package:material_ui/material_ui.dart';

import '../../core/presentation.dart';

import '../../core/backend.dart';

class BusinessCategoriesManagementPage extends StatefulWidget {
  const BusinessCategoriesManagementPage({required this.businessId, super.key});
  final String businessId;

  @override
  State<BusinessCategoriesManagementPage> createState() =>
      _BusinessCategoriesManagementPageState();
}

class _BusinessCategoriesManagementPageState
    extends State<BusinessCategoriesManagementPage> {
  late Future<List<Map<String, dynamic>>> _future;
  bool _busy = false;

  static const _suggestions = [
    'Öne çıkan ürünler',
    '2 kişilik menüler',
    '3-4 kişilik menüler',
    'Waffle çeşitleri',
    'İçecekler',
    'Kampanyalar',
  ];

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<Map<String, dynamic>>> _load() async {
    final rows = await Backend.client
        .from('business_categories')
        .select('id,name,sort_order,is_active')
        .eq('business_id', widget.businessId)
        .order('sort_order');
    return rows.map((row) => Map<String, dynamic>.from(row)).toList();
  }

  void _reload() {
    if (mounted) {
      setState(() {
        _future = _load();
      });
    }
  }

  Future<void> _edit({
    Map<String, dynamic>? category,
    String? initialName,
  }) async {
    final controller = TextEditingController(
      text: category?['name'] as String? ?? initialName ?? '',
    );
    final form = GlobalKey<FormState>();
    final saved = await showEditorDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: DialogHeading(
          Icons.category_outlined,
          Text(category == null ? 'Yeni vitrin bölümü' : 'Bölümü düzenle'),
        ),
        scrollable: true,
        content: Form(
          key: form,
          child: TextFormField(
            controller: controller,
            validator: (text) =>
                (text ?? '').trim().isEmpty ? 'Bölüm adını gir.' : null,
            autofocus: true,
            maxLength: 50,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Bölüm adı',
              hintText: 'Örn. 2 kişilik menüler',
              prefixIcon: Icon(Icons.grid_view_rounded),
            ),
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
            child: const Text('Kaydet'),
          ),
        ],
      ),
    );
    final name = controller.text.trim();
    controller.dispose();
    if (!mounted || saved != true || name.isEmpty) return;

    setState(() => _busy = true);
    try {
      if (category == null) {
        final rows = await Backend.client
            .from('business_categories')
            .select('id')
            .eq('business_id', widget.businessId);
        await Backend.client.from('business_categories').insert({
          'business_id': widget.businessId,
          'name': name,
          'sort_order': rows.length,
          'is_active': true,
        });
      } else {
        await Backend.client
            .from('business_categories')
            .update({'name': name})
            .eq('id', category['id'] as String)
            .eq('business_id', widget.businessId);
      }
      _reload();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Bölüm kaydedilemedi. Lütfen tekrar dene.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _toggle(Map<String, dynamic> category, bool active) async {
    try {
      await Backend.client
          .from('business_categories')
          .update({'is_active': active})
          .eq('id', category['id'] as String)
          .eq('business_id', widget.businessId);
      _reload();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Bölüm güncellenemedi. Lütfen tekrar dene.'),
          ),
        );
      }
    }
  }

  Future<void> _move(
    List<Map<String, dynamic>> categories,
    int index,
    int direction,
  ) async {
    final target = index + direction;
    if (target < 0 || target >= categories.length) return;
    final current = categories[index];
    final other = categories[target];
    try {
      await Backend.client
          .from('business_categories')
          .update({'sort_order': other['sort_order']})
          .eq('id', current['id'] as String)
          .eq('business_id', widget.businessId);
      await Backend.client
          .from('business_categories')
          .update({'sort_order': current['sort_order']})
          .eq('id', other['id'] as String)
          .eq('business_id', widget.businessId);
      _reload();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Sıralama değiştirilemedi. Lütfen tekrar dene.'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Mağaza vitrini'),
      actions: [
        IconButton(
          onPressed: _busy ? null : () => _edit(),
          icon: const Icon(Icons.add_rounded),
          tooltip: 'Bölüm ekle',
        ),
      ],
    ),
    body: FutureBuilder<List<Map<String, dynamic>>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(
            child: TextButton(
              onPressed: _reload,
              child: const Text('Yeniden dene'),
            ),
          );
        }
        final categories = snapshot.data ?? [];
        final existingNames = categories
            .map((item) => (item['name'] as String).toLowerCase())
            .toSet();
        return ListView(
          padding: const EdgeInsets.all(18),
          children: [
            Container(
              padding: const EdgeInsets.all(17),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF572238), Color(0xFFB62651)],
                ),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: const Color(0xFFE9DDE7)),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Vitrinini düzenle',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 19,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  SizedBox(height: 5),
                  Text(
                    'Bölümler oluştur, ürünlerini yerleştir ve menü sırasını belirle.',
                    style: TextStyle(
                      color: Color(0xFFFFEAF0),
                      fontSize: 13,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            if (_suggestions.any(
              (name) => !existingNames.contains(name.toLowerCase()),
            ))
              const Text(
                'Bölüm önerileri',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
              ),
            const SizedBox(height: 9),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _suggestions
                  .where((name) => !existingNames.contains(name.toLowerCase()))
                  .map(
                    (name) => ActionChip(
                      avatar: const Icon(Icons.add_rounded, size: 16),
                      label: Text(name),
                      onPressed: _busy ? null : () => _edit(initialName: name),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 22),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Mağaza bölümleri',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
                  ),
                ),
                Text(
                  '${categories.length} bölüm',
                  style: const TextStyle(
                    color: Color(0xFF766A78),
                    fontSize: 11,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 9),
            if (categories.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(18),
                  child: Text(
                    'Henüz bölüm yok. Yukarıdaki fikirlerden birini ekleyerek başla.',
                  ),
                ),
              )
            else
              ...categories.asMap().entries.map((entry) {
                final index = entry.key;
                final category = entry.value;
                final active = category['is_active'] == true;
                return Card(
                  margin: const EdgeInsets.only(bottom: 9),
                  child: ListTile(
                    leading: Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: const Color(0xFFFCF1F6),
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: const Icon(
                        Icons.grid_view_rounded,
                        color: Color(0xFFB62651),
                      ),
                    ),
                    title: Text(
                      category['name'] as String,
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    subtitle: Text(
                      active ? 'Vitrinde yayında' : 'Gizli',
                      style: const TextStyle(fontSize: 11),
                    ),
                    trailing: PopupMenuButton<String>(
                      enabled: !_busy,
                      tooltip: 'Bölüm işlemleri',
                      onSelected: (action) {
                        if (action == 'edit') _edit(category: category);
                        if (action == 'toggle') _toggle(category, !active);
                        if (action == 'up') _move(categories, index, -1);
                        if (action == 'down') _move(categories, index, 1);
                      },
                      itemBuilder: (_) => [
                        const PopupMenuItem(
                          value: 'edit',
                          child: Text('Adını düzenle'),
                        ),
                        PopupMenuItem(
                          value: 'toggle',
                          child: Text(active ? 'Gizle' : 'Yayına al'),
                        ),
                        if (index > 0)
                          const PopupMenuItem(
                            value: 'up',
                            child: Text('Yukarı taşı'),
                          ),
                        if (index + 1 < categories.length)
                          const PopupMenuItem(
                            value: 'down',
                            child: Text('Aşağı taşı'),
                          ),
                      ],
                    ),
                  ),
                );
              }),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _busy ? null : () => _edit(),
                icon: const Icon(Icons.add_rounded),
                label: const Text('Yeni bölüm oluştur'),
              ),
            ),
          ],
        );
      },
    ),
  );
}
