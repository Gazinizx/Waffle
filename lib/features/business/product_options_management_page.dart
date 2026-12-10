import 'package:material_ui/material_ui.dart';

import '../../core/backend.dart';

class ProductOptionsManagementPage extends StatefulWidget {
  const ProductOptionsManagementPage({
    required this.businessId,
    required this.productId,
    required this.productName,
    super.key,
  });

  final String businessId;
  final String productId;
  final String productName;

  @override
  State<ProductOptionsManagementPage> createState() =>
      _ProductOptionsManagementPageState();
}

class _ProductOptionsManagementPageState
    extends State<ProductOptionsManagementPage> {
  late Future<List<Map<String, dynamic>>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<Map<String, dynamic>>> _load() async {
    final links = await Backend.client
        .from('product_option_group_products')
        .select('group_id')
        .eq('product_id', widget.productId);
    final ids = links.map((row) => row['group_id'] as String).toList();
    if (ids.isEmpty) return [];

    final groups = await Backend.client
        .from('product_option_groups')
        .select('id,title,min_select,max_select,is_required,sort_order')
        .inFilter('id', ids)
        .order('sort_order');
    final output = <Map<String, dynamic>>[];
    for (final raw in groups) {
      final group = Map<String, dynamic>.from(raw);
      final choices = await Backend.client
          .from('product_option_choices')
          .select('id,label,extra_price,is_available,sort_order')
          .eq('group_id', group['id'] as String)
          .order('sort_order');
      group['choices'] =
          choices.map((row) => Map<String, dynamic>.from(row)).toList();
      output.add(group);
    }
    return output;
  }

  void _reload() {
    if (mounted) setState(() => _future = _load());
  }

  Future<bool> _confirm({
    required String title,
    required String message,
    String confirmLabel = 'Sil',
  }) async {
    return await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: Text(title),
            content: Text(message),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Vazgeç'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: Text(confirmLabel),
              ),
            ],
          ),
        ) ??
        false;
  }

  Future<void> _addGroup() async {
    final title = TextEditingController();
    final min = TextEditingController(text: '0');
    final max = TextEditingController(text: '1');
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Seçenek grubu ekle'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
            controller: title,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'Grup adı (örn. Sos seçimi)'),
          ),
          TextField(
            controller: min,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'En az seçim'),
          ),
          TextField(
            controller: max,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'En fazla seçim'),
          ),
        ]),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Ekle'),
          ),
        ],
      ),
    );

    if (saved == true) {
      final minValue = int.tryParse(min.text.trim());
      final maxValue = int.tryParse(max.text.trim());
      if (title.text.trim().isEmpty ||
          minValue == null ||
          maxValue == null ||
          minValue < 0 ||
          maxValue < 1 ||
          minValue > maxValue) {
        _showMessage('Grup adını ve seçim sınırlarını kontrol et.');
      } else {
        try {
          final group = await Backend.client
              .from('product_option_groups')
              .insert({
                'business_id': widget.businessId,
                'title': title.text.trim(),
                'min_select': minValue,
                'max_select': maxValue,
                'is_required': minValue > 0,
              })
              .select('id')
              .single();
          await Backend.client.from('product_option_group_products').insert({
            'product_id': widget.productId,
            'group_id': group['id'],
          });
          _reload();
        } catch (error) {
          _showMessage('Seçenek grubu eklenemedi: $error');
        }
      }
    }
    title.dispose();
    min.dispose();
    max.dispose();
  }

  Future<void> _editGroup(Map<String, dynamic> group) async {
    final title = TextEditingController(text: group['title'] as String);
    final min = TextEditingController(text: group['min_select'].toString());
    final max = TextEditingController(text: group['max_select'].toString());
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Seçenek grubunu düzenle'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
            controller: title,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'Grup adı'),
          ),
          TextField(
            controller: min,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'En az seçim'),
          ),
          TextField(
            controller: max,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'En fazla seçim'),
          ),
        ]),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Kaydet'),
          ),
        ],
      ),
    );

    if (saved == true) {
      final minValue = int.tryParse(min.text.trim());
      final maxValue = int.tryParse(max.text.trim());
      if (title.text.trim().isEmpty ||
          minValue == null ||
          maxValue == null ||
          minValue < 0 ||
          maxValue < 1 ||
          minValue > maxValue) {
        _showMessage('Grup adını ve seçim sınırlarını kontrol et.');
      } else {
        try {
          await Backend.client
              .from('product_option_groups')
              .update({
                'title': title.text.trim(),
                'min_select': minValue,
                'max_select': maxValue,
                'is_required': minValue > 0,
              })
              .eq('id', group['id'] as String)
              .eq('business_id', widget.businessId);
          _reload();
        } catch (error) {
          _showMessage('Seçenek grubu güncellenemedi: $error');
        }
      }
    }
    title.dispose();
    min.dispose();
    max.dispose();
  }

  Future<void> _addChoice(Map<String, dynamic> group) async {
    final label = TextEditingController();
    final extra = TextEditingController(text: '0');
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('${group['title']} · Seçenek ekle'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
            controller: label,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'Seçenek adı'),
          ),
          TextField(
            controller: extra,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Ek ücret (₺)'),
          ),
        ]),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Ekle'),
          ),
        ],
      ),
    );

    if (saved == true) {
      final price = double.tryParse(extra.text.trim().replaceAll(',', '.'));
      if (label.text.trim().isEmpty || price == null || price < 0) {
        _showMessage('Seçenek adı ve geçerli ek ücret gerekli.');
      } else {
        try {
          await Backend.client.from('product_option_choices').insert({
            'group_id': group['id'],
            'label': label.text.trim(),
            'extra_price': price,
            'is_available': true,
          });
          _reload();
        } catch (error) {
          _showMessage('Seçenek eklenemedi: $error');
        }
      }
    }
    label.dispose();
    extra.dispose();
  }

  Future<void> _editChoice(Map<String, dynamic> choice) async {
    final label = TextEditingController(text: choice['label'] as String);
    final extra = TextEditingController(
      text: (choice['extra_price'] as num).toString(),
    );
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Seçeneği düzenle'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
            controller: label,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'Seçenek adı'),
          ),
          TextField(
            controller: extra,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Ek ücret (₺)'),
          ),
        ]),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Kaydet'),
          ),
        ],
      ),
    );

    if (saved == true) {
      final price = double.tryParse(extra.text.trim().replaceAll(',', '.'));
      if (label.text.trim().isEmpty || price == null || price < 0) {
        _showMessage('Seçenek adı ve geçerli ek ücret gerekli.');
      } else {
        try {
          await Backend.client
              .from('product_option_choices')
              .update({
                'label': label.text.trim(),
                'extra_price': price,
              })
              .eq('id', choice['id'] as String);
          _reload();
        } catch (error) {
          _showMessage('Seçenek güncellenemedi: $error');
        }
      }
    }
    label.dispose();
    extra.dispose();
  }

  Future<void> _removeChoice(Map<String, dynamic> choice) async {
    final yes = await _confirm(
      title: 'Seçenek silinsin mi?',
      message: '${choice['label']} seçeneği bu gruptan tamamen silinecek.',
    );
    if (!yes) return;
    try {
      await Backend.client
          .from('product_option_choices')
          .delete()
          .eq('id', choice['id'] as String);
      _reload();
    } catch (error) {
      _showMessage('Seçenek silinemedi: $error');
    }
  }

  Future<void> _removeGroup(Map<String, dynamic> group) async {
    final yes = await _confirm(
      title: 'Grup üründen kaldırılsın mı?',
      message:
          '${group['title']} bu ürünün menüsünden kaldırılacak. Diğer ürünlerde kullanılıyorsa etkilenmeyecek.',
      confirmLabel: 'Üründen kaldır',
    );
    if (!yes) return;
    try {
      await Backend.client
          .from('product_option_group_products')
          .delete()
          .eq('product_id', widget.productId)
          .eq('group_id', group['id'] as String);

      final remainingLinks = await Backend.client
          .from('product_option_group_products')
          .select('product_id')
          .eq('group_id', group['id'] as String)
          .limit(1);
      if (remainingLinks.isEmpty) {
        await Backend.client
            .from('product_option_groups')
            .delete()
            .eq('id', group['id'] as String)
            .eq('business_id', widget.businessId);
      }
      _reload();
    } catch (error) {
      _showMessage('Grup kaldırılamadı: $error');
    }
  }

  Future<void> _setChoiceAvailability(
    Map<String, dynamic> choice,
    bool value,
  ) async {
    try {
      await Backend.client
          .from('product_option_choices')
          .update({'is_available': value})
          .eq('id', choice['id'] as String);
      _reload();
    } catch (error) {
      _showMessage('Seçenek güncellenemedi: $error');
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('Ürün seçenekleri'),
          actions: [
            IconButton(
              onPressed: _addGroup,
              icon: const Icon(Icons.add),
              tooltip: 'Grup ekle',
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
            final groups = snapshot.data ?? const <Map<String, dynamic>>[];
            if (groups.isEmpty) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.tune,
                          size: 48, color: Color(0xFFC85A4A)),
                      const SizedBox(height: 12),
                      const Text('Bu üründe henüz seçenek yok.'),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed: _addGroup,
                        icon: const Icon(Icons.add),
                        label: const Text('Seçenek grubu oluştur'),
                      ),
                    ],
                  ),
                ),
              );
            }
            return RefreshIndicator(
              onRefresh: () async {
                final future = _load();
                setState(() => _future = future);
                await future;
              },
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Text(
                    widget.productName,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      color: Color(0xFF3A251F),
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Müşterinin sipariş sırasında seçebileceği malzeme ve ekstraları yönet.',
                    style: TextStyle(color: Color(0xFF806A60)),
                  ),
                  const SizedBox(height: 16),
                  ...groups.map((group) {
                    final choices =
                        (group['choices'] as List).cast<Map<String, dynamic>>();
                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    group['title'] as String,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w900,
                                      color: Color(0xFF3A251F),
                                    ),
                                  ),
                                ),
                                IconButton(
                                  onPressed: () => _editGroup(group),
                                  icon: const Icon(Icons.edit_outlined),
                                  tooltip: 'Grubu düzenle',
                                ),
                                IconButton(
                                  onPressed: () => _removeGroup(group),
                                  icon: const Icon(Icons.link_off_outlined),
                                  tooltip: 'Bu üründen kaldır',
                                ),
                              ],
                            ),
                            Text(
                              'En az ${group['min_select']} · En fazla ${group['max_select']} seçim',
                              style: const TextStyle(
                                color: Color(0xFF806A60),
                                fontSize: 12,
                              ),
                            ),
                            const Divider(),
                            if (choices.isEmpty)
                              const Text('Henüz seçenek eklenmedi.'),
                            ...choices.map((choice) => ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  title: Text(choice['label'] as String),
                                  subtitle: Text(
                                    '+${(choice['extra_price'] as num).toStringAsFixed(2)} ₺',
                                  ),
                                  leading: Switch(
                                    value: choice['is_available'] as bool,
                                    onChanged: (value) =>
                                        _setChoiceAvailability(choice, value),
                                  ),
                                  trailing: PopupMenuButton<String>(
                                    tooltip: 'Seçenek işlemleri',
                                    onSelected: (action) {
                                      if (action == 'edit') {
                                        _editChoice(choice);
                                      } else if (action == 'delete') {
                                        _removeChoice(choice);
                                      }
                                    },
                                    itemBuilder: (context) => const [
                                      PopupMenuItem(
                                        value: 'edit',
                                        child: Text('Düzenle'),
                                      ),
                                      PopupMenuItem(
                                        value: 'delete',
                                        child: Text('Sil'),
                                      ),
                                    ],
                                  ),
                                )),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: TextButton.icon(
                                onPressed: () => _addChoice(group),
                                icon: const Icon(Icons.add),
                                label: const Text('Seçenek ekle'),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                  OutlinedButton.icon(
                    onPressed: _addGroup,
                    icon: const Icon(Icons.add),
                    label: const Text('Yeni seçenek grubu'),
                  ),
                ],
              ),
            );
          },
        ),
      );
}
