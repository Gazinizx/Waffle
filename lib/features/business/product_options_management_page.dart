import 'package:material_ui/material_ui.dart';

import '../../core/presentation.dart';

import '../../core/backend.dart';
import '../../core/money.dart';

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
      group['choices'] = choices
          .map((row) => Map<String, dynamic>.from(row))
          .toList();
      output.add(group);
    }
    return output;
  }

  void _reload() {
    if (mounted) {
      setState(() {
        _future = _load();
      });
    }
  }

  Future<bool> _confirm({
    required String title,
    required String message,
    String confirmLabel = 'Sil',
  }) async {
    return await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            scrollable: true,
            title: DialogHeading(
              Icons.delete_outline_rounded,
              Text(title),
              caution: true,
            ),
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

  Future<void> _addTemplate({
    required String title,
    required int maxSelect,
    required List<String> choices,
  }) async {
    try {
      final existing = await Backend.client
          .from('product_option_group_products')
          .select('group_id')
          .eq('product_id', widget.productId);
      final group = await Backend.client
          .from('product_option_groups')
          .insert({
            'business_id': widget.businessId,
            'title': title,
            'min_select': 0,
            'max_select': maxSelect,
            'is_required': false,
            'sort_order': existing.length,
          })
          .select('id')
          .single();
      final groupId = group['id'] as String;
      try {
        await Backend.client.from('product_option_group_products').insert({
          'product_id': widget.productId,
          'group_id': groupId,
        });
        await Backend.client.from('product_option_choices').insert([
          for (var i = 0; i < choices.length; i++)
            {
              'group_id': groupId,
              'label': choices[i],
              'extra_price': 0,
              'is_available': true,
              'sort_order': i,
            },
        ]);
      } catch (_) {
        await Backend.client
            .from('product_option_group_products')
            .delete()
            .eq('product_id', widget.productId)
            .eq('group_id', groupId);
        await Backend.client
            .from('product_option_groups')
            .delete()
            .eq('id', groupId)
            .eq('business_id', widget.businessId);
        rethrow;
      }
      _reload();
      _showMessage(
        '$title seçenekleri eklendi. Ek ücretlerini düzenleyebilirsin.',
      );
    } catch (error) {
      _showMessage('Hazır seçenek eklenemedi. Lütfen tekrar dene.');
    }
  }

  Future<bool?> _groupDialog(
    TextEditingController title,
    TextEditingController min,
    TextEditingController max, {
    required bool editing,
  }) {
    final form = GlobalKey<FormState>();
    return showEditorDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        scrollable: true,
        title: DialogHeading(
          Icons.tune_rounded,
          Text(editing ? 'Seçenek grubunu düzenle' : 'Seçenek grubu ekle'),
        ),
        content: Form(
          key: form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: title,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Grup adı',
                  hintText: 'Örn. Sos seçimi',
                  prefixIcon: Icon(Icons.layers_outlined),
                ),
                validator: (text) =>
                    (text ?? '').trim().isEmpty ? 'Grup adını gir.' : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: min,
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'En az seçim',
                  helperText: 'İsteğe bağlıysa 0 yaz.',
                  helperMaxLines: 2,
                  errorMaxLines: 2,
                ),
                validator: (text) =>
                    (int.tryParse(text?.trim() ?? '') ?? -1) < 0
                    ? '0 veya daha büyük bir tam sayı gir.'
                    : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: max,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'En fazla seçim',
                  errorMaxLines: 3,
                ),
                validator: (text) {
                  final limit = int.tryParse(text?.trim() ?? '') ?? 0;
                  if (limit < 1) return 'En az 1 seçim olmalı.';
                  return limit < (int.tryParse(min.text.trim()) ?? 0)
                      ? 'Üst sınır en az seçim sayısından küçük olamaz.'
                      : null;
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) Navigator.pop(dialog, true);
            },
            child: Text(editing ? 'Kaydet' : 'Ekle'),
          ),
        ],
      ),
    );
  }

  Future<bool?> _choiceDialog(
    TextEditingController label,
    TextEditingController extra, {
    required String? groupTitle,
  }) {
    final form = GlobalKey<FormState>();
    return showEditorDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        scrollable: true,
        title: DialogHeading(
          Icons.add_circle_outline_rounded,
          Text(groupTitle == null ? 'Seçeneği düzenle' : 'Seçenek ekle'),
        ),
        content: Form(
          key: form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (groupTitle != null) ...[
                Text(
                  groupTitle,
                  style: const TextStyle(
                    color: Color(0xFFB62651),
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 14),
              ],
              TextFormField(
                controller: label,
                textInputAction: TextInputAction.next,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Seçenek adı',
                  hintText: 'Örn. Bitter çikolata',
                  prefixIcon: Icon(Icons.local_offer_outlined),
                ),
                validator: (text) =>
                    (text ?? '').trim().isEmpty ? 'Seçenek adını gir.' : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: extra,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Ek ücret',
                  suffixText: '₺',
                  helperText: 'Ücretsizse 0 yaz.',
                  helperMaxLines: 2,
                  errorMaxLines: 3,
                ),
                validator: (text) {
                  final price = double.tryParse(
                    (text ?? '').trim().replaceAll(',', '.'),
                  );
                  return price == null || !price.isFinite || price < 0
                      ? '0 veya daha yüksek bir tutar gir.'
                      : null;
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) Navigator.pop(dialog, true);
            },
            child: Text(groupTitle == null ? 'Kaydet' : 'Ekle'),
          ),
        ],
      ),
    );
  }

  Future<void> _addGroup() async {
    final title = TextEditingController();
    final min = TextEditingController(text: '0');
    final max = TextEditingController(text: '1');
    final saved = await _groupDialog(title, min, max, editing: false);

    if (saved == true && mounted) {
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
          _showMessage('Seçenek grubu eklenemedi. Lütfen tekrar dene.');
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
    final saved = await _groupDialog(title, min, max, editing: true);

    if (saved == true && mounted) {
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
          _showMessage('Seçenek grubu güncellenemedi. Lütfen tekrar dene.');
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
    final saved = await _choiceDialog(
      label,
      extra,
      groupTitle: group['title'] as String,
    );

    if (saved == true && mounted) {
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
          _showMessage('Seçenek eklenemedi. Lütfen tekrar dene.');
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
    final saved = await _choiceDialog(label, extra, groupTitle: null);

    if (saved == true && mounted) {
      final price = double.tryParse(extra.text.trim().replaceAll(',', '.'));
      if (label.text.trim().isEmpty || price == null || price < 0) {
        _showMessage('Seçenek adı ve geçerli ek ücret gerekli.');
      } else {
        try {
          await Backend.client
              .from('product_option_choices')
              .update({'label': label.text.trim(), 'extra_price': price})
              .eq('id', choice['id'] as String);
          _reload();
        } catch (error) {
          _showMessage('Seçenek güncellenemedi. Lütfen tekrar dene.');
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
      _showMessage('Seçenek silinemedi. Lütfen tekrar dene.');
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
      _showMessage('Grup kaldırılamadı. Lütfen tekrar dene.');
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
      _showMessage('Seçenek güncellenemedi. Lütfen tekrar dene.');
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFFFF8F5),
    appBar: AppBar(
      title: const Text('Ürün seçenekleri'),
      actions: [
        IconButton(
          onPressed: _addGroup,
          icon: const Icon(Icons.add_rounded),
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
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.cloud_off_outlined,
                  size: 42,
                  color: Color(0xFFB62651),
                ),
                const SizedBox(height: 10),
                const Text('Seçenekler yüklenemedi.'),
                TextButton(
                  onPressed: _reload,
                  child: const Text('Yeniden dene'),
                ),
              ],
            ),
          );
        }
        final groups = snapshot.data ?? const <Map<String, dynamic>>[];
        final choiceCount = groups.fold<int>(
          0,
          (total, group) => total + (group['choices'] as List).length,
        );
        return RefreshIndicator(
          onRefresh: () async {
            final future = _load();
            setState(() {
              _future = future;
            });
            await future.then<void>((_) {}, onError: (Object _) {});
          },
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 100),
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF572238), Color(0xFFB62651)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.tune_rounded, color: Colors.white, size: 20),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'ÜRÜNÜNÜ KİŞİSELLEŞTİR',
                            style: TextStyle(
                              color: Color(0xFFFCF1F6),
                              fontWeight: FontWeight.w900,
                              fontSize: 10,
                              letterSpacing: 1.1,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      widget.productName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                        fontSize: 21,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Müşterinin sipariş verirken seçebileceği malzemeleri, sosları ve ekstraları belirle.',
                      style: TextStyle(
                        color: Color(0xFFFCF1F6),
                        fontSize: 12,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _OptionSummaryPill(
                          icon: Icons.layers_outlined,
                          label: '${groups.length} grup',
                        ),
                        _OptionSummaryPill(
                          icon: Icons.checklist_rounded,
                          label: '$choiceCount seçenek',
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Seçim grupları',
                      style: TextStyle(
                        color: Color(0xFF40202D),
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  Text(
                    '${groups.length} grup',
                    style: const TextStyle(
                      color: Color(0xFF766A78),
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFFFFF),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: const Color(0xFFE9DDE7)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Hazır seçenek paketleri',
                      style: TextStyle(
                        color: Color(0xFF40202D),
                        fontWeight: FontWeight.w900,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Hazır grupları ekledikten sonra adları ve ücretleri düzenleyebilirsin.',
                      style: TextStyle(
                        color: Color(0xFF766A78),
                        fontSize: 11,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 11),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ActionChip(
                          avatar: const Icon(
                            Icons.water_drop_outlined,
                            size: 17,
                          ),
                          label: const Text('Çikolata sosları'),
                          onPressed: () => _addTemplate(
                            title: 'Sos seçimi',
                            maxSelect: 3,
                            choices: [
                              'Sütlü çikolata sosu',
                              'Beyaz çikolata sosu',
                              'Çilek sosu',
                              'Karamel sos',
                              'Fındık kreması',
                            ],
                          ),
                        ),
                        ActionChip(
                          avatar: const Icon(Icons.auto_awesome, size: 17),
                          label: const Text('Draje ve süsleme'),
                          onPressed: () => _addTemplate(
                            title: 'Draje ve süsleme',
                            maxSelect: 5,
                            choices: [
                              'Renkli draje',
                              'Bonibon',
                              'Fındık kırığı',
                              'Antep fıstığı',
                              'Hindistan cevizi',
                              'Oreo kırığı',
                            ],
                          ),
                        ),
                        ActionChip(
                          avatar: const Icon(Icons.eco_outlined, size: 17),
                          label: const Text('Meyveler'),
                          onPressed: () => _addTemplate(
                            title: 'Meyve seçimi',
                            maxSelect: 3,
                            choices: ['Çilek', 'Muz', 'Kivi', 'Yaban mersini'],
                          ),
                        ),
                        ActionChip(
                          avatar: const Icon(Icons.icecream_outlined, size: 17),
                          label: const Text('Ekstra lezzetler'),
                          onPressed: () => _addTemplate(
                            title: 'Ekstra lezzetler',
                            maxSelect: 4,
                            choices: [
                              'Dondurma topu',
                              'Marshmallow',
                              'Brownie parçaları',
                              'Ekstra waffle',
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              if (groups.isEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 22,
                    vertical: 28,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: const Color(0xFFE9DDE7)),
                  ),
                  child: Column(
                    children: [
                      Container(
                        width: 62,
                        height: 62,
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFEAF0),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Icon(
                          Icons.add_shopping_cart_rounded,
                          size: 30,
                          color: Color(0xFFB62651),
                        ),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Henüz seçenek grubu yok',
                        style: TextStyle(
                          color: Color(0xFF40202D),
                          fontWeight: FontWeight.w900,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 5),
                      const Text(
                        'Örneğin sos, meyve veya ekstra malzeme grubu oluşturarak müşteriye seçim sunabilirsin.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Color(0xFF766A78),
                          fontSize: 12,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 14),
                      FilledButton.icon(
                        onPressed: _addGroup,
                        icon: const Icon(Icons.add_rounded),
                        label: const Text('İlk grubu oluştur'),
                      ),
                    ],
                  ),
                )
              else
                ...groups.map((group) {
                  final choices = (group['choices'] as List)
                      .cast<Map<String, dynamic>>();
                  final min = group['min_select'] as int;
                  final max = group['max_select'] as int;
                  return Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(19),
                      border: Border.all(color: const Color(0xFFE9DDE7)),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x0A3A251F),
                          blurRadius: 12,
                          offset: Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: const Color(0xFFFFEAF0),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(
                                Icons.checklist_rounded,
                                color: Color(0xFFB62651),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    group['title'] as String,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w900,
                                      color: Color(0xFF40202D),
                                      fontSize: 15,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    min == 0
                                        ? 'İsteğe bağlı · En fazla $max seçim'
                                        : 'Zorunlu · $min–$max seçim',
                                    style: const TextStyle(
                                      color: Color(0xFF766A78),
                                      fontSize: 11,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            PopupMenuButton<String>(
                              tooltip: 'Grup işlemleri',
                              onSelected: (action) {
                                if (action == 'edit') _editGroup(group);
                                if (action == 'remove') _removeGroup(group);
                              },
                              itemBuilder: (_) => const [
                                PopupMenuItem(
                                  value: 'edit',
                                  child: Text('Grubu düzenle'),
                                ),
                                PopupMenuItem(
                                  value: 'remove',
                                  child: Text('Bu üründen kaldır'),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFF8F5),
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.touch_app_outlined,
                                size: 16,
                                color: Color(0xFFB62651),
                              ),
                              const SizedBox(width: 7),
                              Expanded(
                                child: Text(
                                  '${choices.length} seçenek tanımlı',
                                  style: const TextStyle(
                                    color: Color(0xFF766A78),
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              TextButton.icon(
                                onPressed: () => _addChoice(group),
                                icon: const Icon(Icons.add, size: 16),
                                label: const Text('Ekle'),
                              ),
                            ],
                          ),
                        ),
                        if (choices.isEmpty)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 14),
                            child: Text(
                              'Bu gruba henüz seçenek eklenmedi.',
                              style: TextStyle(
                                color: Color(0xFF766A78),
                                fontSize: 12,
                              ),
                            ),
                          )
                        else
                          ...choices.map((choice) {
                            final isAvailable =
                                choice['is_available'] as bool? ?? false;
                            return Container(
                              margin: const EdgeInsets.only(top: 8),
                              padding: const EdgeInsets.fromLTRB(10, 5, 4, 5),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFFFFFF),
                                borderRadius: BorderRadius.circular(13),
                                border: Border.all(
                                  color: const Color(0xFFE9DDE7),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Switch(
                                    value: isAvailable,
                                    activeThumbColor: const Color(0xFFB62651),
                                    onChanged: (value) =>
                                        _setChoiceAvailability(choice, value),
                                  ),
                                  const SizedBox(width: 5),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          choice['label'] as String,
                                          style: const TextStyle(
                                            color: Color(0xFF40202D),
                                            fontWeight: FontWeight.w800,
                                            fontSize: 13,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          (choice['extra_price'] as num) == 0
                                              ? 'Ücretsiz'
                                              : '+${formatLira(choice['extra_price'] as num)}',
                                          style: const TextStyle(
                                            color: Color(0xFFB62651),
                                            fontWeight: FontWeight.w800,
                                            fontSize: 11,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  PopupMenuButton<String>(
                                    tooltip: 'Seçenek işlemleri',
                                    onSelected: (action) {
                                      if (action == 'edit') _editChoice(choice);
                                      if (action == 'delete') {
                                        _removeChoice(choice);
                                      }
                                    },
                                    itemBuilder: (_) => const [
                                      PopupMenuItem(
                                        value: 'edit',
                                        child: Text('Düzenle'),
                                      ),
                                      PopupMenuItem(
                                        value: 'delete',
                                        child: Text(
                                          'Sil',
                                          style: TextStyle(
                                            color: Color(0xFFB62651),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            );
                          }),
                      ],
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

class _OptionSummaryPill extends StatelessWidget {
  const _OptionSummaryPill({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
    decoration: BoxDecoration(
      color: const Color(0x33FFFFFF),
      borderRadius: BorderRadius.circular(30),
      border: Border.all(color: const Color(0x55FFFFFF)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: Colors.white),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w800,
            fontSize: 11,
          ),
        ),
      ],
    ),
  );
}
