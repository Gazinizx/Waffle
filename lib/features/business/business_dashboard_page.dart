import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/backend.dart';
import '../../core/image_storage.dart';
import '../../core/notification_service.dart';
import 'product_options_management_page.dart';
import 'business_reviews_page.dart';

class BusinessDashboardPage extends StatefulWidget {
  const BusinessDashboardPage({required this.businessId, required this.businessName, this.isOwner = true, super.key});
  final String businessId;
  final String businessName;
  final bool isOwner;

  @override
  State<BusinessDashboardPage> createState() => _BusinessDashboardPageState();
}

class _BusinessDashboardPageState extends State<BusinessDashboardPage> {
  late Future<_DashboardData> _future;
  bool _busy = false;
  int _selectedTab = 0;

  Future<void> _signOut() async {
    await NotificationService.unregisterCurrentDevice();
    await Backend.client.auth.signOut();
    if (mounted) {
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
  }

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_DashboardData> _load() async {
    final businessQuery = Backend.client.from('businesses')
        .select('id,name,description,logo_url,cover_url,phone,address,pickup_enabled,delivery_enabled,minimum_order,estimated_prep_minutes')
        .eq('id', widget.businessId).single();
    final ordersQuery = Backend.client.from('orders')
        .select('id,order_number,status,fulfillment_type,total,customer_name_snapshot,customer_phone_snapshot,delivery_address_snapshot,customer_note,order_items(product_name_snapshot,quantity)')
        .eq('business_id', widget.businessId).order('created_at', ascending: false).limit(100);

    if (!widget.isOwner) {
      final rows = await Future.wait([businessQuery, ordersQuery]);
      return _DashboardData(
        business: Map<String, dynamic>.from(rows[0] as Map),
        orders: (rows[1] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList(),
      );
    }

    final rows = await Future.wait<dynamic>([
      businessQuery,
      ordersQuery,
      Backend.client.from('products')
          .select('id,name,description,image_url,price,is_available,stock_quantity,category_id')
          .eq('business_id', widget.businessId).order('created_at', ascending: false),
      Backend.client.from('delivery_zones')
          .select('id,city,district,delivery_fee,minimum_order,is_active')
          .eq('business_id', widget.businessId).order('city'),
      Backend.client.from('business_reviews').select('id,rating,comment,created_at,orders(order_number,customer_name_snapshot)').eq('business_id', widget.businessId).order('created_at', ascending: false) ,
      Backend.client.from('coupons')
          .select('id,code,discount_type,discount_value,minimum_order,usage_limit,usage_count,is_active')
          .eq('business_id', widget.businessId).order('created_at', ascending: false),
      Backend.client.rpc('get_business_staff', params: {'p_business_id': widget.businessId}),
    ]);
    return _DashboardData(
      business: Map<String, dynamic>.from(rows[0] as Map),
      orders: (rows[1] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList(),
      products: (rows[2] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList(),
      zones: (rows[3] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList(),
      reviews: (rows[4] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList(),
      coupons: (rows[5] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList(),
      staff: (rows[6] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList(),
    );
  }

  void _reload() {
    if (mounted) setState(() => _future = _load());
  }

  Future<void> _setStatus(Map<String, dynamic> order, String status) async {
    setState(() => _busy = true);
    try {
      await Backend.client.from('orders').update({'status': status})
          .eq('id', order['id'] as String).eq('business_id', widget.businessId);
      try {
        await Backend.client.functions.invoke('send-order-notification', body: {
          'order_id': order['id'],
          'event': status,
        });
      } catch (_) {
        // Order status updates must succeed even before Firebase is configured.
      }
      _reload();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Sipariş: ' + _statusLabel(status))),
      );
    } on PostgrestException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _editProduct({Map<String, dynamic>? product}) async {
    final name = TextEditingController(text: product?['name'] as String? ?? '');
    final description = TextEditingController(text: product?['description'] as String? ?? '');
    final price = TextEditingController(text: product == null ? '' : (product['price'] as num).toString());
    final image = TextEditingController(text: product?['image_url'] as String? ?? '');
    final stock = TextEditingController(text: product?['stock_quantity']?.toString() ?? '');
    final categoryRows = await Backend.client
        .from('business_categories')
        .select('id,name')
        .eq('business_id', widget.businessId)
        .eq('is_active', true)
        .order('sort_order');
    final categories = categoryRows.map((row) => Map<String, dynamic>.from(row)).toList();
    var categoryId = product?['category_id'] as String?;
    if (categoryId != null && !categories.any((category) => category['id'] == categoryId)) {
      categoryId = null;
    }
    var available = product?['is_available'] as bool? ?? true;
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(product == null ? 'Ürün ekle' : 'Ürünü düzenle'),
          content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: name, decoration: const InputDecoration(labelText: 'Ürün adı')),
            TextField(controller: description, maxLines: 2, decoration: const InputDecoration(labelText: 'Açıklama')),
            TextField(controller: price, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Fiyat (₺)')),
            DropdownButtonFormField<String?>(
              initialValue: categoryId,
              decoration: const InputDecoration(labelText: 'Kategori'),
              items: [
                const DropdownMenuItem<String?>(value: null, child: Text('Kategorisiz')),
                ...categories.map((category) => DropdownMenuItem<String?>(
                  value: category['id'] as String,
                  child: Text(category['name'] as String),
                )),
              ],
              onChanged: (value) => setDialogState(() => categoryId = value),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () async {
                  final categoryName = TextEditingController();
                  final name = await showDialog<String>(
                    context: context,
                    builder: (categoryContext) => AlertDialog(
                      title: const Text('Yeni kategori'),
                      content: TextField(
                        controller: categoryName,
                        autofocus: true,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(labelText: 'Kategori adı'),
                      ),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(categoryContext), child: const Text('Vazgeç')),
                        FilledButton(
                          onPressed: () => Navigator.pop(categoryContext, categoryName.text.trim()),
                          child: const Text('Ekle'),
                        ),
                      ],
                    ),
                  );
                  categoryName.dispose();
                  if (name == null || name.isEmpty) return;
                  try {
                    final row = await Backend.client.from('business_categories').insert({
                      'business_id': widget.businessId,
                      'name': name,
                      'sort_order': categories.length,
                      'is_active': true,
                    }).select('id,name').single();
                    setDialogState(() {
                      categories.add(Map<String, dynamic>.from(row));
                      categoryId = row['id'] as String;
                    });
                  } catch (error) {
                    if (mounted) ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Kategori eklenemedi: $error')),
                    );
                  }
                },
                icon: const Icon(Icons.add_circle_outline),
                label: const Text('Yeni kategori ekle'),
              ),
            ),
            TextField(controller: image, keyboardType: TextInputType.url, decoration: const InputDecoration(labelText: 'Görsel URL')),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () async {
                  try {
                    final file = await ImagePicker().pickImage(
                      source: ImageSource.gallery,
                      imageQuality: 82,
                      maxWidth: 1600,
                    );
                    if (file == null) return;
                    final extension = file.name.contains('.')
                        ? file.name.split('.').last.toLowerCase()
                        : 'jpg';
                    final path = 'businesses/${widget.businessId}/products/${DateTime.now().microsecondsSinceEpoch}.$extension';
                    final url = await ImageStorage.upload(file: file, path: path);
                    setDialogState(() => image.text = url);
                  } catch (error) {
                    if (mounted) ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Görsel yüklenemedi: $error')),
                    );
                  }
                },
                icon: const Icon(Icons.photo_library_outlined),
                label: const Text('Galeriden görsel seç'),
              ),
            ),
            TextField(controller: stock, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Stok adedi (boş = sınırsız)')),
            SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Satışta'), value: available, onChanged: (v) => setDialogState(() => available = v)),
          ])),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Vazgeç')),
            FilledButton(onPressed: () {
              final p = double.tryParse(price.text.trim().replaceAll(',', '.'));
              final s = stock.text.trim().isEmpty ? null : int.tryParse(stock.text.trim());
              if (name.text.trim().isEmpty || p == null || p < 0 ||
                  (stock.text.trim().isNotEmpty && (s == null || s < 0))) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Ürün adı, fiyat ve stok değerini kontrol et.')));
                return;
              }
              Navigator.pop(dialogContext, true);
            }, child: const Text('Kaydet')),
          ],
        ),
      ),
    );
    if (saved == true) {
      final stockValue = stock.text.trim().isEmpty ? null : int.parse(stock.text.trim());
      final payload = {
        'business_id': widget.businessId,
        'name': name.text.trim(),
        'description': description.text.trim().isEmpty ? null : description.text.trim(),
        'image_url': image.text.trim().isEmpty ? null : image.text.trim(),
        'category_id': categoryId,
        'price': double.parse(price.text.trim().replaceAll(',', '.')),
        'stock_quantity': stockValue,
        'is_available': available && (stockValue == null || stockValue > 0),
      };
      try {
        if (product == null) {
          await Backend.client.from('products').insert(payload);
        } else {
          await Backend.client.from('products').update(payload)
              .eq('id', product['id'] as String).eq('business_id', widget.businessId);
        }
        _reload();
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Ürün kaydedilemedi: ' + e.toString())));
      }
    }
    name.dispose(); description.dispose(); price.dispose(); image.dispose(); stock.dispose();
  }

  Future<void> _deleteProduct(Map<String, dynamic> product) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Ürün menüden kaldırılsın mı?'),
        content: Text((product['name'] as String) + ' satışa kapatılacak.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Kaldır')),
        ],
      ),
    );
    if (yes != true) return;
    try {
      await Backend.client.from('products').update({'is_available': false})
          .eq('id', product['id'] as String).eq('business_id', widget.businessId);
      _reload();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Ürün kaldırılamadı: ' + e.toString())));
    }
  }

  Future<void> _addZone() async {
    final city = TextEditingController();
    final district = TextEditingController();
    final fee = TextEditingController(text: '0');
    final minimum = TextEditingController(text: '0');
    final saved = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Teslimat bölgesi ekle'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: city, decoration: const InputDecoration(labelText: 'İl')),
          TextField(controller: district, decoration: const InputDecoration(labelText: 'İlçe')),
          TextField(controller: fee, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Teslimat ücreti (₺)')),
          TextField(controller: minimum, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Minimum sipariş (₺)')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Ekle')),
        ],
      ),
    );
    if (saved == true) {
      final f = double.tryParse(fee.text.trim().replaceAll(',', '.'));
      final m = double.tryParse(minimum.text.trim().replaceAll(',', '.'));
      if (city.text.trim().isNotEmpty && district.text.trim().isNotEmpty && f != null && f >= 0 && m != null && m >= 0) {
        try {
          await Backend.client.from('delivery_zones').insert({
            'business_id': widget.businessId, 'city': city.text.trim(),
            'district': district.text.trim(), 'delivery_fee': f, 'minimum_order': m,
          });
          _reload();
        } catch (e) {
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Bölge eklenemedi: ' + e.toString())));
        }
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Teslimat bölgesi bilgilerini kontrol et.')));
      }
    }
    city.dispose(); district.dispose(); fee.dispose(); minimum.dispose();
  }

  Future<void> _addStaff() async {
    final email = TextEditingController();
    final saved = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Çalışan ekle'),
        content: TextField(controller: email, keyboardType: TextInputType.emailAddress,
          decoration: const InputDecoration(labelText: 'Çalışanın doğrulanmış e-postası')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Ekle')),
        ],
      ),
    );
    if (saved == true) {
      try {
        await Backend.client.rpc('add_business_staff_by_email', params: {
          'p_business_id': widget.businessId, 'p_email': email.text.trim(),
        });
        _reload();
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Çalışan işletmeye eklendi.')));
      } on PostgrestException catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
    email.dispose();
  }

  Future<void> _removeStaff(Map<String, dynamic> staff) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Çalışan çıkarılsın mı?'),
        content: Text((staff['full_name'] as String? ?? 'Çalışan') + ' işletme erişimini kaybedecek.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Çıkar')),
        ],
      ),
    );
    if (yes != true) return;
    try {
      await Backend.client.rpc('remove_business_staff', params: {
        'p_business_id': widget.businessId, 'p_member_id': staff['member_id'],
      });
      _reload();
    } on PostgrestException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _addCoupon() async {
    final code = TextEditingController();
    final value = TextEditingController();
    final minimum = TextEditingController(text: '0');
    final usageLimit = TextEditingController();
    var type = 'fixed';
    final saved = await showDialog<bool>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Yeni kupon oluştur'),
          content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: code, textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(labelText: 'Kupon kodu')),
            DropdownButtonFormField<String>(
              initialValue: type,
              decoration: const InputDecoration(labelText: 'İndirim türü'),
              items: const [
                DropdownMenuItem(value: 'fixed', child: Text('Sabit tutar (₺)')),
                DropdownMenuItem(value: 'percentage', child: Text('Yüzde (%)')),
              ],
              onChanged: (v) => setDialogState(() => type = v ?? 'fixed'),
            ),
            TextField(controller: value, keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(labelText: type == 'fixed' ? 'İndirim tutarı (₺)' : 'İndirim oranı (%)')),
            TextField(controller: minimum, keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Minimum sepet (₺)')),
            TextField(controller: usageLimit, keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Kullanım limiti (boş = sınırsız)')),
          ])),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Vazgeç')),
            FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Oluştur')),
          ],
        ),
      ),
    );
    if (saved == true) {
      final normalized = code.text.trim().toUpperCase();
      final discount = double.tryParse(value.text.trim().replaceAll(',', '.'));
      final minValue = double.tryParse(minimum.text.trim().replaceAll(',', '.'));
      final limit = usageLimit.text.trim().isEmpty ? null : int.tryParse(usageLimit.text.trim());
      final validCode = RegExp(r'^[A-Z0-9_-]{3,20}$').hasMatch(normalized);
      if (!validCode || discount == null || discount <= 0 ||
          (type == 'percentage' && discount > 100) ||
          minValue == null || minValue < 0 ||
          (usageLimit.text.trim().isNotEmpty && (limit == null || limit < 1))) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Kupon bilgilerini kontrol et.')));
      } else {
        try {
          await Backend.client.from('coupons').insert({
            'business_id': widget.businessId, 'code': normalized,
            'discount_type': type, 'discount_value': discount,
            'minimum_order': minValue, 'usage_limit': limit, 'is_active': true,
          });
          _reload();
        } catch (e) {
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Kupon oluşturulamadı: ' + e.toString())));
        }
      }
    }
    code.dispose(); value.dispose(); minimum.dispose(); usageLimit.dispose();
  }

  Future<void> _settings(_DashboardData data) async {
    final businessName = TextEditingController(text: data.business['name'] as String);
    final description = TextEditingController(text: data.business['description'] as String? ?? '');
    final logo = TextEditingController(text: data.business['logo_url'] as String? ?? '');
    final cover = TextEditingController(text: data.business['cover_url'] as String? ?? '');
    final phone = TextEditingController(text: data.business['phone'] as String? ?? '');
    final address = TextEditingController(text: data.business['address'] as String? ?? '');
    final minimum = TextEditingController(text: (data.business['minimum_order'] as num).toString());
    final prep = TextEditingController(text: data.business['estimated_prep_minutes'].toString());
    var pickup = data.business['pickup_enabled'] as bool;
    var delivery = data.business['delivery_enabled'] as bool;
    final saved = await showDialog<bool>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('İşletme ayarları'),
          content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: businessName, decoration: const InputDecoration(labelText: 'İşletme adı')),
            TextField(controller: description, maxLines: 2, decoration: const InputDecoration(labelText: 'Açıklama')),
            TextField(controller: logo, keyboardType: TextInputType.url, decoration: const InputDecoration(labelText: 'Logo URL')),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () async {
                  try {
                    final file = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 85, maxWidth: 1200);
                    if (file == null) return;
                    final url = await ImageStorage.upload(file: file, path: 'businesses/${widget.businessId}/logo.jpg');
                    setDialogState(() => logo.text = url);
                  } catch (error) {
                    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Logo yüklenemedi: $error')));
                  }
                },
                icon: const Icon(Icons.storefront_outlined),
                label: const Text('Logo seç'),
              ),
            ),
            TextField(controller: cover, keyboardType: TextInputType.url, decoration: const InputDecoration(labelText: 'Kapak görseli URL')),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () async {
                  try {
                    final file = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 85, maxWidth: 1800);
                    if (file == null) return;
                    final url = await ImageStorage.upload(file: file, path: 'businesses/${widget.businessId}/cover.jpg');
                    setDialogState(() => cover.text = url);
                  } catch (error) {
                    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Kapak görseli yüklenemedi: $error')));
                  }
                },
                icon: const Icon(Icons.image_outlined),
                label: const Text('Kapak görseli seç'),
              ),
            ),
            TextField(controller: phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Telefon')),
            TextField(controller: address, maxLines: 2, decoration: const InputDecoration(labelText: 'Adres')),
            const Divider(),
            SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Gel-al'), value: pickup, onChanged: (v) => setDialogState(() => pickup = v)),
            SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Adrese teslim'), value: delivery, onChanged: (v) => setDialogState(() => delivery = v)),
            TextField(controller: minimum, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Minimum sepet (₺)')),
            TextField(controller: prep, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Hazırlık süresi (dk)')),
            const Divider(),
          ])),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Vazgeç')),
            FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Kaydet')),
          ],
        ),
      ),
    );
    if (saved == true) {
      final min = double.tryParse(minimum.text.trim().replaceAll(',', '.'));
      final prepValue = int.tryParse(prep.text.trim());
      if (businessName.text.trim().isEmpty || (!pickup && !delivery) ||
          min == null || min < 0 || prepValue == null || prepValue < 0 || prepValue > 360) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Ayar değerlerini kontrol et.')));
      } else {
        try {
          await Backend.client.from('businesses').update({
            'name': businessName.text.trim(),
            'description': description.text.trim().isEmpty ? null : description.text.trim(),
            'logo_url': logo.text.trim().isEmpty ? null : logo.text.trim(),
            'cover_url': cover.text.trim().isEmpty ? null : cover.text.trim(),
            'phone': phone.text.trim().isEmpty ? null : phone.text.trim(),
            'address': address.text.trim().isEmpty ? null : address.text.trim(),
            'pickup_enabled': pickup, 'delivery_enabled': delivery,
            'minimum_order': min, 'estimated_prep_minutes': prepValue,
          }).eq('id', widget.businessId);

          _reload();
        } catch (e) {
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Ayarlar kaydedilemedi: ' + e.toString())));
        }
      }
    }
    businessName.dispose(); description.dispose(); logo.dispose(); cover.dispose(); phone.dispose(); address.dispose();
    minimum.dispose(); prep.dispose();
  }

  @override
  Widget build(BuildContext context) => Theme(
    data: Theme.of(context).copyWith(
      brightness: Brightness.dark,
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFFFFA51F), brightness: Brightness.dark),
      scaffoldBackgroundColor: const Color(0xFF101014),
      appBarTheme: const AppBarTheme(backgroundColor: Color(0xFF101014), foregroundColor: Color(0xFFFFF4E7), elevation: 0),
      navigationBarTheme: const NavigationBarThemeData(
        backgroundColor: Color(0xFF17171D),
        surfaceTintColor: Colors.transparent,
        indicatorColor: Color(0xFF3A2B20),
        elevation: 0,
        labelTextStyle: WidgetStatePropertyAll(TextStyle(
          color: Color(0xFFE9D8C8), fontSize: 12, fontWeight: FontWeight.w700,
        )),
        iconTheme: WidgetStatePropertyAll(IconThemeData(color: Color(0xFFBDAA98))),
      ),
      cardTheme: CardThemeData(color: const Color(0xFF1D1D24), elevation: 0, margin: EdgeInsets.zero, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: const BorderSide(color: Color(0xFF303039)))),
    ),
    child: Scaffold(
    appBar: AppBar(
      title: Text(widget.businessName),
      actions: [
        IconButton(
          tooltip: 'Çıkış yap',
          onPressed: _signOut,
          icon: const Icon(Icons.logout),
        ),
        if (widget.isOwner) IconButton(
          icon: const Icon(Icons.settings_outlined),
          tooltip: 'Ayarlar',
          onPressed: () async { final data = await _future; if (mounted) await _settings(data); },
        ),
      ],
    ),
    body: FutureBuilder<_DashboardData>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
        if (snapshot.hasError) return Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('İşletme paneli yüklenemedi.'),
          TextButton(onPressed: _reload, child: const Text('Yeniden dene')),
        ]));
        final data = snapshot.data!;
        final pending = data.orders.where((o) => o['status'] == 'pending').length;
        final revenue = data.orders.where((o) => o['status'] == 'completed')
            .fold<double>(0, (sum, o) => sum + (o['total'] as num).toDouble());
        return RefreshIndicator(
          onRefresh: () async { _reload(); await _future; },
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(18),
            children: [
              if (_selectedTab == 0) ...[
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(color: const Color(0xFF24242B), borderRadius: BorderRadius.circular(20)),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(data.orders.length.toString() + ' sipariş · ' + data.products.length.toString() + ' ürün · ' + pending.toString() + ' yeni sipariş',
                      style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w900)),
                    const SizedBox(height: 7),
                    Text('Son 100 siparişte tamamlanan satış: ' + revenue.toStringAsFixed(2) + ' ₺',
                      style: const TextStyle(color: Color(0xFFF4DDC7), fontSize: 12)),
                  ]),
                ),
                const SizedBox(height: 14),
                if (widget.isOwner) _BusinessRatingCard(reviews: data.reviews, onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => BusinessReviewsPage(businessId: widget.businessId))).then((_) => _reload())),
                const SizedBox(height: 18),
                _heading('Son siparişler'),
                if (data.orders.isEmpty) const _EmptyPanel('Henüz sipariş gelmedi.')
                else ...data.orders.take(4).map((o) => _OrderCard(order: o, busy: _busy, onStatus: (s) => _setStatus(o, s))),
              ],
              if (_selectedTab == 1) ...[
                _heading('Tüm siparişler'),
                if (data.orders.isEmpty) const _EmptyPanel('Henüz sipariş gelmedi.')
                else ...data.orders.map((o) => _OrderCard(order: o, busy: _busy, onStatus: (s) => _setStatus(o, s))),
              ],
              if (_selectedTab == 2 && widget.isOwner) ...[
                Row(children: [
                  Expanded(child: _heading('Ürünlerin')),
                  TextButton.icon(onPressed: () => _editProduct(), icon: const Icon(Icons.add), label: const Text('Ürün ekle')),
                ]),
                if (data.products.isEmpty) const _EmptyPanel('Menüne ilk ürününü ekle.')
                else ...data.products.map((p) => Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    leading: p['image_url'] == null || (p['image_url'] as String).isEmpty
                        ? const Icon(Icons.icecream_outlined, color: Color(0xFFD58A3A))
                        : CircleAvatar(backgroundImage: NetworkImage(p['image_url'] as String)),
                    title: Text(p['name'] as String),
                    subtitle: Text((p['price'] as num).toStringAsFixed(2) + ' ₺ · ' +
                      ((p['is_available'] as bool) ? 'Satışta' : 'Kapalı') + ' · Stok: ' +
                      (p['stock_quantity'] == null ? 'Sınırsız' : p['stock_quantity'].toString())),
                    trailing: PopupMenuButton<String>(
                      onSelected: (v) {
                        if (v == 'edit') _editProduct(product: p);
                        if (v == 'delete') _deleteProduct(p);
                        if (v == 'options') {
                          Navigator.of(context).push(MaterialPageRoute(
                            builder: (_) => ProductOptionsManagementPage(
                              businessId: widget.businessId,
                              productId: p['id'] as String,
                              productName: p['name'] as String,
                            ),
                          )).then((_) => _reload());
                        }
                      },
                      itemBuilder: (_) => const [
                        PopupMenuItem(value: 'edit', child: Text('Düzenle')),
                        PopupMenuItem(value: 'options', child: Text('Seçenekleri yönet')),
                        PopupMenuItem(value: 'delete', child: Text('Menüden kaldır')),
                      ],
                    ),
                  ),
                )),
              ],
              if (_selectedTab == 3 && widget.isOwner) ...[
                Row(children: [
                  Expanded(child: _heading('Çalışanlar')),
                  TextButton.icon(onPressed: _addStaff, icon: const Icon(Icons.person_add_alt_1), label: const Text('Çalışan ekle')),
                ]),
                if (data.staff.isEmpty) const _EmptyPanel('Henüz çalışan eklenmedi.')
                else ...data.staff.map((staff) => Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    leading: const Icon(Icons.badge_outlined),
                    title: Text(staff['full_name'] as String? ?? 'Çalışan'),
                    subtitle: Text((staff['email'] as String? ?? '') + (staff['phone'] == null ? '' : ' · ' + staff['phone'].toString())),
                    trailing: IconButton(icon: const Icon(Icons.person_remove_outlined), onPressed: () => _removeStaff(staff)),
                  ),
                )),
                const SizedBox(height: 18),
                Row(children: [
                  Expanded(child: _heading('Teslimat bölgeleri')),
                  TextButton.icon(onPressed: _addZone, icon: const Icon(Icons.add), label: const Text('Bölge ekle')),
                ]),
                if (data.zones.isEmpty) const _EmptyPanel('Adrese teslim için bölge ekle.')
                else ...data.zones.map((z) => Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    title: Text((z['city'] as String) + ' / ' + (z['district'] as String)),
                    subtitle: Text('Ücret: ' + (z['delivery_fee'] as num).toStringAsFixed(2) + ' ₺ · Minimum: ' + (z['minimum_order'] as num).toStringAsFixed(2) + ' ₺'),
                    trailing: Switch(value: z['is_active'] as bool, onChanged: (v) async {
                      await Backend.client.from('delivery_zones').update({'is_active': v}).eq('id', z['id'] as String);
                      _reload();
                    }),
                  ),
                )),
                const SizedBox(height: 18),
                Row(children: [
                  Expanded(child: _heading('Kuponlar')),
                  TextButton.icon(onPressed: _addCoupon, icon: const Icon(Icons.add), label: const Text('Kupon oluştur')),
                ]),
                if (data.coupons.isEmpty) const _EmptyPanel('Henüz kupon oluşturmadın.')
                else ...data.coupons.map((coupon) {
                  final label = coupon['discount_type'] == 'percentage'
                      ? (coupon['discount_value'] as num).toString() + '% indirim'
                      : (coupon['discount_value'] as num).toStringAsFixed(2) + ' ₺ indirim';
                  final limit = coupon['usage_limit'];
                  final usage = coupon['usage_count'].toString() +
                      (limit == null ? ' kullanım' : ' / ' + limit.toString() + ' kullanım');
                  return Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      leading: const Icon(Icons.confirmation_number_outlined, color: Color(0xFFD58A3A)),
                      title: Text(coupon['code'] as String, style: const TextStyle(fontWeight: FontWeight.w800)),
                      subtitle: Text(label + ' · ' + usage),
                      trailing: Switch(value: coupon['is_active'] as bool, onChanged: (v) async {
                        await Backend.client.from('coupons').update({'is_active': v}).eq('id', coupon['id'] as String);
                        _reload();
                      }),
                    ),
                  );
                }),
                const SizedBox(height: 16),
                OutlinedButton.icon(onPressed: () => _settings(data), icon: const Icon(Icons.tune), label: const Text('İşletme ayarları')),
                const SizedBox(height: 8),
                OutlinedButton.icon(onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => BusinessReviewsPage(businessId: widget.businessId))), icon: const Icon(Icons.star_outline), label: const Text('Müşteri değerlendirmeleri')),
              ],
            ],
          ),
        );
      },
    ),
    bottomNavigationBar: widget.isOwner ? NavigationBar(
      selectedIndex: _selectedTab,
      onDestinationSelected: (index) => setState(() => _selectedTab = index),
      destinations: const [
        NavigationDestination(icon: Icon(Icons.dashboard_outlined), selectedIcon: Icon(Icons.dashboard), label: 'Özet'),
        NavigationDestination(icon: Icon(Icons.receipt_long_outlined), selectedIcon: Icon(Icons.receipt_long), label: 'Siparişler'),
        NavigationDestination(icon: Icon(Icons.inventory_2_outlined), selectedIcon: Icon(Icons.inventory_2), label: 'Ürünler'),
        NavigationDestination(icon: Icon(Icons.more_horiz), selectedIcon: Icon(Icons.more_horiz), label: 'Daha fazla'),
      ],
    ) : null,
  ));
}

class _DashboardData {
  const _DashboardData({
    required this.business,
    required this.orders,
    this.products = const [],
    this.zones = const [],
    this.reviews = const [],
    this.coupons = const [],
    this.staff = const [],
  });
  final Map<String, dynamic> business;
  final List<Map<String, dynamic>> orders;
  final List<Map<String, dynamic>> products;
  final List<Map<String, dynamic>> zones;
  final List<Map<String, dynamic>> reviews;
  final List<Map<String, dynamic>> coupons;
  final List<Map<String, dynamic>> staff;
}

class _EmptyPanel extends StatelessWidget {
  const _EmptyPanel(this.message);
  final String message;
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(padding: const EdgeInsets.all(16), child: Text(message,
      style: const TextStyle(color: Color(0xFFBBAA9A)))),
  );
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({required this.order, required this.busy, required this.onStatus});
  final Map<String, dynamic> order;
  final bool busy;
  final ValueChanged<String> onStatus;

  static const next = {
    'pending': ['accepted', 'rejected'],
    'accepted': ['preparing', 'cancelled'],
    'preparing': ['ready_for_pickup', 'out_for_delivery', 'cancelled'],
    'ready_for_pickup': ['completed'],
    'out_for_delivery': ['completed'],
  };

  @override
  Widget build(BuildContext context) {
    final status = order['status'] as String;
    final nextStatuses = List<String>.from(next[status] ?? const <String>[]);
    if (status == 'preparing') {
      if (order['fulfillment_type'] == 'delivery') {
        nextStatuses.remove('ready_for_pickup');
      } else {
        nextStatuses.remove('out_for_delivery');
      }
    }
    final items = (order['order_items'] as List? ?? const [])
        .map((e) => Map<String, dynamic>.from(e as Map));
    return Card(
      margin: const EdgeInsets.only(bottom: 9),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text('#' + order['order_number'].toString() + ' · ' +
              (order['customer_name_snapshot'] as String),
              style: const TextStyle(color: Color(0xFFF7EEE4), fontWeight: FontWeight.w900))),
            Text((order['total'] as num).toStringAsFixed(2) + ' ₺',
              style: const TextStyle(color: Color(0xFF9A5C2D), fontWeight: FontWeight.w900)),
          ]),
          const SizedBox(height: 5),
          Text(_statusLabel(status) + ' · ' +
            (order['fulfillment_type'] == 'delivery' ? 'Adrese teslim' : 'Gel-al'),
            style: const TextStyle(color: Color(0xFF8D7667), fontSize: 12)),
          const Divider(height: 18),
          ...items.map((i) => Text(i['quantity'].toString() + ' × ' + (i['product_name_snapshot'] as String))),
          if (order['customer_phone_snapshot'] != null) Text('Telefon: ' + order['customer_phone_snapshot'].toString()),
          if (order['delivery_address_snapshot'] != null) Text('Adres: ' + order['delivery_address_snapshot'].toString()),
          if (order['customer_note'] != null && (order['customer_note'] as String).isNotEmpty)
            Text('Not: ' + order['customer_note'].toString()),
          if (nextStatuses.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(spacing: 7, children: nextStatuses.map((s) => OutlinedButton(
              onPressed: busy ? null : () => onStatus(s),
              child: Text(_statusAction(s)),
            )).toList()),
          ],
        ]),
      ),
    );
  }
}

Widget _heading(String text) => Text(text,
  style: const TextStyle(color: Color(0xFFFFC078), fontSize: 18, fontWeight: FontWeight.w900));

String _statusLabel(String s) => switch (s) {
  'pending' => 'Onay bekliyor',
  'accepted' => 'Onaylandı',
  'preparing' => 'Hazırlanıyor',
  'ready_for_pickup' => 'Gel-al için hazır',
  'out_for_delivery' => 'Yola çıktı',
  'completed' => 'Tamamlandı',
  'cancelled' => 'İptal edildi',
  'rejected' => 'Reddedildi',
  _ => s,
};

String _statusAction(String s) => switch (s) {
  'accepted' => 'Siparişi kabul et',
  'rejected' => 'Reddet',
  'preparing' => 'Hazırlanıyor',
  'ready_for_pickup' => 'Gel-al için hazır',
  'out_for_delivery' => 'Yola çıktı',
  'completed' => 'Tamamlandı',
  'cancelled' => 'İptal et',
  _ => _statusLabel(s),
};

class _BusinessRatingCard extends StatelessWidget {
  const _BusinessRatingCard({required this.reviews, required this.onTap});
  final List<Map<String, dynamic>> reviews;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final avg = reviews.isEmpty
        ? 0.0
        : reviews.fold<int>(0, (sum, review) => sum + (review['rating'] as int)) / reviews.length;
    return Card(
      color: const Color(0xFF1D1D24),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
          child: Row(children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: const Color(0xFF332719),
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Icon(Icons.star_rounded, color: Color(0xFFFFB547), size: 34),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Müşteri değerlendirmeleri',
                    style: TextStyle(color: Color(0xFFFFF4E7), fontWeight: FontWeight.w900, fontSize: 14)),
                  const SizedBox(height: 5),
                  Row(children: [
                    ...List.generate(5, (i) => Icon(
                      i < avg.round() ? Icons.star_rounded : Icons.star_outline_rounded,
                      size: 17, color: const Color(0xFFFFB547))),
                    const SizedBox(width: 7),
                    Text(reviews.isEmpty ? 'Puan bekleniyor' : '${avg.toStringAsFixed(1)} / 5',
                      style: const TextStyle(color: Color(0xFFF4DDC7), fontWeight: FontWeight.w700, fontSize: 12)),
                  ]),
                  const SizedBox(height: 3),
                  Text('${reviews.length} müşteri değerlendirmesi',
                    style: const TextStyle(color: Color(0xFFB9A99A), fontSize: 12)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            const Icon(Icons.chevron_right_rounded, color: Color(0xFFB9A99A), size: 25),
          ]),
        ),
      ),
    );
  }
}
