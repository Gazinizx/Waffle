import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/backend.dart';
import 'product_options_management_page.dart';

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

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_DashboardData> _load() async {
    final businessQuery = Backend.client.from('businesses')
        .select('id,name,description,phone,address,pickup_enabled,delivery_enabled,minimum_order,estimated_prep_minutes')
        .eq('id', widget.businessId).single();
    final ordersQuery = Backend.client.from('orders')
        .select('id,order_number,status,fulfillment_type,total,customer_name_snapshot,customer_phone_snapshot,delivery_address_snapshot,customer_note,order_items(product_name_snapshot,quantity)')
        .eq('business_id', widget.businessId)
        .order('created_at', ascending: false).limit(100);

    if (!widget.isOwner) {
      final results = await Future.wait([
        businessQuery,
        ordersQuery,
      ]);
      return _DashboardData(
        business: Map<String, dynamic>.from(results[0] as Map),
        orders: (results[1] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList(),
        products: const [],
        zones: const [],
        loyalty: const {},
        coupons: const [],
        staff: const [],
      );
    }

    final results = await Future.wait([
      businessQuery,
      ordersQuery,
      Backend.client.from('products')
          .select('id,name,description,image_url,price,is_available,stock_quantity')
          .eq('business_id', widget.businessId)
          .order('created_at', ascending: false),
      Backend.client.from('delivery_zones')
          .select('id,city,district,delivery_fee,minimum_order,is_active')
          .eq('business_id', widget.businessId).order('city'),
      Backend.client.from('business_loyalty_settings')
          .select('points_per_currency,is_enabled,redemption_value')
          .eq('business_id', widget.businessId).maybeSingle(),
      Backend.client.from('coupons')
          .select('id,code,discount_type,discount_value,minimum_order,usage_limit,usage_count,is_active')
          .eq('business_id', widget.businessId).order('created_at', ascending: false),
      Backend.client.rpc('get_business_staff', params: {'p_business_id': widget.businessId}),
    ]);
    return _DashboardData(
      business: Map<String, dynamic>.from(results[0] as Map),
      orders: (results[1] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList(),
      products: (results[2] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList(),
      zones: (results[3] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList(),
      loyalty: results[4] == null ? {} : Map<String, dynamic>.from(results[4] as Map),
      coupons: (results[5] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList(),
      staff: (results[6] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList(),
    );
  }

  void _reload() => setState(() => _future = _load());

  Future<void> _setStatus(Map<String, dynamic> order, String status) async {
    setState(() => _busy = true);
    try {
      await Backend.client.from('orders').update({'status': status})
          .eq('id', order['id'] as String).eq('business_id', widget.businessId);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Sipariş: ' + _statusLabel(status))),
      );
      _reload();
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
            TextField(controller: image, keyboardType: TextInputType.url, decoration: const InputDecoration(labelText: 'Görsel URL (isteğe bağlı)')),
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
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Ürün adı ve geçerli fiyat gerekli.')));
                return;
              }
              Navigator.pop(dialogContext, true);
            }, child: const Text('Kaydet')),
          ],
        ),
      ),
    );
    if (saved == true) {
      final payload = {
        'business_id': widget.businessId,
        'name': name.text.trim(),
        'description': description.text.trim().isEmpty ? null : description.text.trim(),
        'image_url': image.text.trim().isEmpty ? null : image.text.trim(),
        'price': double.parse(price.text.trim().replaceAll(',', '.')),
        'stock_quantity': stock.text.trim().isEmpty ? null : int.parse(stock.text.trim()),
        'is_available': available && (stock.text.trim().isEmpty || int.parse(stock.text.trim()) > 0),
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
        title: const Text('Ürün silinsin mi?'),
        content: Text((product['name'] as String) + ' ürününü silmek istiyor musun?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Sil')),
        ],
      ),
    );
    if (yes != true) return;
    try {
      await Backend.client.from('products').update({'is_available': false})
          .eq('id', product['id'] as String).eq('business_id', widget.businessId);
      _reload();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Silinemedi: ' + e.toString())));
    }
  }

  Future<void> _addZone() async {
    final city = TextEditingController();
    final district = TextEditingController();
    final fee = TextEditingController(text: '0');
    final min = TextEditingController(text: '0');
    final saved = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Teslimat bölgesi ekle'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: city, decoration: const InputDecoration(labelText: 'İl')),
          TextField(controller: district, decoration: const InputDecoration(labelText: 'İlçe')),
          TextField(controller: fee, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Teslimat ücreti (₺)')),
          TextField(controller: min, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Minimum sipariş (₺)')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Ekle')),
        ],
      ),
    );
    if (saved == true) {
      final f = double.tryParse(fee.text.trim().replaceAll(',', '.'));
      final m = double.tryParse(min.text.trim().replaceAll(',', '.'));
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
      }
    }
    city.dispose(); district.dispose(); fee.dispose(); min.dispose();
  }

  Future<void> _addStaff() async {
    final email = TextEditingController();
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Çalışan ekle'),
        content: TextField(
          controller: email,
          keyboardType: TextInputType.emailAddress,
          decoration: const InputDecoration(labelText: 'Çalışanın kayıtlı e-postası'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Ekle')),
        ],
      ),
    );
    if (saved == true) {
      try {
        await Backend.client.rpc('add_business_staff_by_email', params: {
          'p_business_id': widget.businessId,
          'p_email': email.text.trim(),
        });
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Çalışan işletmeye eklendi.')),
        );
        _reload();
      } on PostgrestException catch (error) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.message)),
        );
      }
    }
    email.dispose();
  }

  Future<void> _removeStaff(Map<String, dynamic> staff) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Çalışan çıkarılsın mı?'),
        content: Text((staff['full_name'] as String) + ' işletme erişimini kaybedecek.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Çıkar')),
        ],
      ),
    );
    if (yes != true) return;
    try {
      await Backend.client.rpc('remove_business_staff', params: {
        'p_business_id': widget.businessId,
        'p_member_id': staff['member_id'],
      });
      _reload();
    } on PostgrestException catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.message)),
      );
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
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Yeni kupon oluştur'),
          content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
              controller: code,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(labelText: 'Kupon kodu'),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              initialValue: type,
              decoration: const InputDecoration(labelText: 'İndirim türü'),
              items: const [
                DropdownMenuItem(value: 'fixed', child: Text('Sabit tutar (₺)')),
                DropdownMenuItem(value: 'percentage', child: Text('Yüzde (%)')),
              ],
              onChanged: (v) => setDialogState(() => type = v ?? 'fixed'),
            ),
            TextField(
              controller: value,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(labelText: type == 'fixed' ? 'İndirim tutarı (₺)' : 'İndirim oranı (%)'),
            ),
            TextField(
              controller: minimum,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Minimum sepet (₺)'),
            ),
            TextField(
              controller: usageLimit,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Kullanım limiti (boş = sınırsız)'),
            ),
          ])),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Vazgeç')),
            FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Oluştur')),
          ],
        ),
      ),
    );
    if (saved == true) {
      final normalizedCode = code.text.trim().toUpperCase();
      final discount = double.tryParse(value.text.trim().replaceAll(',', '.'));
      final minValue = double.tryParse(minimum.text.trim().replaceAll(',', '.'));
      final limit = usageLimit.text.trim().isEmpty ? null : int.tryParse(usageLimit.text.trim());
      final validCode = RegExp(r'^[A-Z0-9_-]{3,20}
    final businessName = TextEditingController(text: data.business['name'] as String);
    final description = TextEditingController(text: data.business['description'] as String? ?? '');
    final phone = TextEditingController(text: data.business['phone'] as String? ?? '');
    final address = TextEditingController(text: data.business['address'] as String? ?? '');
    final min = TextEditingController(text: (data.business['minimum_order'] as num).toString());
    final prep = TextEditingController(text: data.business['estimated_prep_minutes'].toString());
    final points = TextEditingController(text: (data.loyalty['points_per_currency'] as num? ?? 1).toString());
    final redemption = TextEditingController(text: (data.loyalty['redemption_value'] as num? ?? 0).toString());
    var pickup = data.business['pickup_enabled'] as bool;
    var delivery = data.business['delivery_enabled'] as bool;
    var loyalty = data.loyalty['is_enabled'] as bool? ?? true;
    final saved = await showDialog<bool>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('İşletme ayarları'),
          content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: businessName, decoration: const InputDecoration(labelText: 'İşletme adı')),
            TextField(controller: description, maxLines: 2, decoration: const InputDecoration(labelText: 'Açıklama')),
            TextField(controller: phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Telefon')),
            TextField(controller: address, maxLines: 2, decoration: const InputDecoration(labelText: 'Adres')),
            const Divider(),
            SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Gel-al'), value: pickup, onChanged: (v) => setDialogState(() => pickup = v)),
            SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Adrese teslim'), value: delivery, onChanged: (v) => setDialogState(() => delivery = v)),
            TextField(controller: min, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Minimum sepet (₺)')),
            TextField(controller: prep, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Hazırlık süresi (dk)')),
            const Divider(),
            SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Puan sistemi açık'), value: loyalty, onChanged: (v) => setDialogState(() => loyalty = v)),
            TextField(controller: points, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Her 1 ₺ için puan')),
            TextField(controller: redemption, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: '1 puanın indirim değeri (₺)')),
          ])),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Vazgeç')),
            FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Kaydet')),
          ],
        ),
      ),
    );
    if (saved == true) {
      final m = double.tryParse(min.text.trim().replaceAll(',', '.'));
      final p = int.tryParse(prep.text.trim());
      final pts = double.tryParse(points.text.trim().replaceAll(',', '.'));
      final redeemValue = double.tryParse(redemption.text.trim().replaceAll(',', '.'));
      if (businessName.text.trim().isEmpty || (!pickup && !delivery) || m == null || m < 0 || p == null || p < 0 || p > 360 || pts == null || pts < 0 || redeemValue == null || redeemValue < 0) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Ayar değerlerini kontrol et.')));
      } else {
        try {
          await Backend.client.from('businesses').update({
            'name': businessName.text.trim(),
            'description': description.text.trim().isEmpty ? null : description.text.trim(),
            'phone': phone.text.trim().isEmpty ? null : phone.text.trim(),
            'address': address.text.trim().isEmpty ? null : address.text.trim(),
            'pickup_enabled': pickup, 'delivery_enabled': delivery,
            'minimum_order': m, 'estimated_prep_minutes': p,
          }).eq('id', widget.businessId);
          await Backend.client.from('business_loyalty_settings').upsert({
            'business_id': widget.businessId, 'is_enabled': loyalty,
            'points_per_currency': pts, 'redemption_value': redeemValue,
          });
          _reload();
        } catch (e) {
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Ayarlar kaydedilemedi: ' + e.toString())));
        }
      }
    }
    businessName.dispose(); description.dispose(); phone.dispose(); address.dispose();
    min.dispose(); prep.dispose(); points.dispose(); redemption.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.businessName),
      actions: [
        if (widget.isOwner) IconButton(icon: const Icon(Icons.settings_outlined), tooltip: 'Ayarlar',
          onPressed: () async { final d = await _future; if (mounted) await _settings(d); }),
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
        final d = snapshot.data!;
        final pending = d.orders.where((o) => o['status'] == 'pending').length;
        final completed = d.orders.where((o) => o['status'] == 'completed').toList();
        final completedRevenue = completed.fold<double>(
          0,
          (sum, order) => sum + (order['total'] as num).toDouble(),
        );
        return RefreshIndicator(
          onRefresh: () async { _reload(); await _future; },
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(18),
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(color: const Color(0xFF4A2B20), borderRadius: BorderRadius.circular(20)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.isOwner
                          ? d.orders.length.toString() + ' sipariş · ' + d.products.length.toString() + ' ürün · ' + pending.toString() + ' yeni sipariş'
                          : pending.toString() + ' yeni sipariş',
                      style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w900),
                    ),
                    if (widget.isOwner) ...[
                      const SizedBox(height: 7),
                      Text(
                        'Son 100 siparişte tamamlanan satış: ' + completedRevenue.toStringAsFixed(2) + ' ₺',
                        style: const TextStyle(color: Color(0xFFF4DDC7), fontSize: 12),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 18),
              _heading('Siparişler'),
              if (d.orders.isEmpty) const _EmptyPanel('Henüz sipariş gelmedi.')
              else ...d.orders.map((o) => _OrderCard(order: o, busy: _busy, onStatus: (s) => _setStatus(o, s))),
              const SizedBox(height: 18),
              if (widget.isOwner) ...[
              Row(children: [
                Expanded(child: _heading('Çalışanlar')),
                TextButton.icon(onPressed: _addStaff, icon: const Icon(Icons.person_add_alt_1), label: const Text('Çalışan ekle')),
              ]),
              if (d.staff.isEmpty) const _EmptyPanel('Henüz çalışan eklenmedi.')
              else ...d.staff.map((staff) => Card(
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
                Expanded(child: _heading('Ürünlerin')),
                TextButton.icon(onPressed: () => _editProduct(), icon: const Icon(Icons.add), label: const Text('Ürün ekle')),
              ]),
              if (d.products.isEmpty) const _EmptyPanel('Menüne ilk ürününü ekle.')
              else ...d.products.map((p) => Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: const Icon(Icons.icecream_outlined, color: Color(0xFFD58A3A)),
                  title: Text(p['name'] as String),
                  subtitle: Text((p['price'] as num).toStringAsFixed(2) + ' ₺ · ' + ((p['is_available'] as bool) ? 'Satışta' : 'Kapalı') + ' · Stok: ' + (p['stock_quantity'] == null ? 'Sınırsız' : p['stock_quantity'].toString())),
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
              const SizedBox(height: 18),
              Row(children: [
                Expanded(child: _heading('Teslimat bölgeleri')),
                TextButton.icon(onPressed: _addZone, icon: const Icon(Icons.add), label: const Text('Bölge ekle')),
              ]),
              if (d.zones.isEmpty) const _EmptyPanel('Adrese teslim için bölge ekle.')
              else ...d.zones.map((z) => Card(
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
              if (d.coupons.isEmpty) const _EmptyPanel('Henüz kupon oluşturmadın.')
              else ...d.coupons.map((coupon) {
                final typeLabel = coupon['discount_type'] == 'percentage'
                    ? (coupon['discount_value'] as num).toString() + '% indirim'
                    : (coupon['discount_value'] as num).toStringAsFixed(2) + ' ₺ indirim';
                final limit = coupon['usage_limit'];
                final usage = coupon['usage_count'].toString() + (limit == null ? ' kullanım' : ' / ' + limit.toString() + ' kullanım');
                return Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    leading: const Icon(Icons.confirmation_number_outlined, color: Color(0xFFD58A3A)),
                    title: Text(coupon['code'] as String, style: const TextStyle(fontWeight: FontWeight.w800)),
                    subtitle: Text(typeLabel + ' · ' + usage),
                    trailing: Switch(
                      value: coupon['is_active'] as bool,
                      onChanged: (value) async {
                        await Backend.client.from('coupons').update({'is_active': value}).eq('id', coupon['id'] as String);
                        _reload();
                      },
                    ),
                  ),
                );
              }),
              const SizedBox(height: 16),
              OutlinedButton.icon(onPressed: () => _settings(d), icon: const Icon(Icons.tune), label: const Text('İşletme ve puan ayarları')),
              ],
            ],
          ),
        );
      },
    ),
  );
}

class _DashboardData {
  const _DashboardData({required this.business, required this.orders, required this.products, required this.zones, required this.loyalty, required this.coupons, required this.staff});
  final Map<String, dynamic> business;
  final List<Map<String, dynamic>> orders;
  final List<Map<String, dynamic>> products;
  final List<Map<String, dynamic>> zones;
  final Map<String, dynamic> loyalty;
  final List<Map<String, dynamic>> coupons;
  final List<Map<String, dynamic>> staff;
}

class _EmptyPanel extends StatelessWidget {
  const _EmptyPanel(this.message);
  final String message;
  @override
  Widget build(BuildContext context) => Card(child: Padding(padding: const EdgeInsets.all(16), child: Text(message, style: const TextStyle(color: Color(0xFF8D7667)))));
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
    final items = (order['order_items'] as List? ?? const []).map((e) => Map<String, dynamic>.from(e as Map));
    return Card(
      margin: const EdgeInsets.only(bottom: 9),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text('#' + order['order_number'].toString() + ' · ' + (order['customer_name_snapshot'] as String), style: const TextStyle(color: Color(0xFF4A2B20), fontWeight: FontWeight.w900))),
            Text((order['total'] as num).toStringAsFixed(2) + ' ₺', style: const TextStyle(color: Color(0xFF9A5C2D), fontWeight: FontWeight.w900)),
          ]),
          const SizedBox(height: 5),
          Text(_statusLabel(status) + ' · ' + (order['fulfillment_type'] == 'delivery' ? 'Adrese teslim' : 'Gel-al'), style: const TextStyle(color: Color(0xFF8D7667), fontSize: 12)),
          const Divider(height: 18),
          ...items.map((i) => Text(i['quantity'].toString() + ' × ' + (i['product_name_snapshot'] as String))),
          if (order['customer_phone_snapshot'] != null) Text('Telefon: ' + order['customer_phone_snapshot'].toString()),
          if (order['delivery_address_snapshot'] != null) Text('Adres: ' + order['delivery_address_snapshot'].toString()),
          if (order['customer_note'] != null && (order['customer_note'] as String).isNotEmpty) Text('Not: ' + order['customer_note'].toString()),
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

Widget _heading(String text) => Text(text, style: const TextStyle(color: Color(0xFF4A2B20), fontSize: 18, fontWeight: FontWeight.w900));

String _statusLabel(String s) => switch (s) {
  'pending' => 'Onay bekliyor', 'accepted' => 'Onaylandı', 'preparing' => 'Hazırlanıyor',
  'ready_for_pickup' => 'Gel-al için hazır', 'out_for_delivery' => 'Yola çıktı',
  'completed' => 'Tamamlandı', 'cancelled' => 'İptal edildi', 'rejected' => 'Reddedildi', _ => s,
};

String _statusAction(String s) => switch (s) {
  'accepted' => 'Siparişi kabul et', 'rejected' => 'Reddet', 'preparing' => 'Hazırlanıyor',
  'ready_for_pickup' => 'Gel-al için hazır', 'out_for_delivery' => 'Yola çıktı',
  'completed' => 'Tamamlandı', 'cancelled' => 'İptal et', _ => _statusLabel(s),
};
).hasMatch(normalizedCode);
      if (!validCode || discount == null || discount <= 0 ||
          (type == 'percentage' && discount > 100) ||
          minValue == null || minValue < 0 ||
          (usageLimit.text.trim().isNotEmpty && (limit == null || limit < 1))) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Kupon bilgilerini kontrol et.')),
        );
      } else {
        try {
          await Backend.client.from('coupons').insert({
            'business_id': widget.businessId,
            'code': normalizedCode,
            'discount_type': type,
            'discount_value': discount,
            'minimum_order': minValue,
            'usage_limit': limit,
            'is_active': true,
          });
          _reload();
        } catch (e) {
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Kupon oluşturulamadı: ' + e.toString())),
          );
        }
      }
    }
    code.dispose(); value.dispose(); minimum.dispose(); usageLimit.dispose();
  }

  Future<void> _settings(_DashboardData data) async {
    final businessName = TextEditingController(text: data.business['name'] as String);
    final description = TextEditingController(text: data.business['description'] as String? ?? '');
    final phone = TextEditingController(text: data.business['phone'] as String? ?? '');
    final address = TextEditingController(text: data.business['address'] as String? ?? '');
    final min = TextEditingController(text: (data.business['minimum_order'] as num).toString());
    final prep = TextEditingController(text: data.business['estimated_prep_minutes'].toString());
    final points = TextEditingController(text: (data.loyalty['points_per_currency'] as num? ?? 1).toString());
    final redemption = TextEditingController(text: (data.loyalty['redemption_value'] as num? ?? 0).toString());
    var pickup = data.business['pickup_enabled'] as bool;
    var delivery = data.business['delivery_enabled'] as bool;
    var loyalty = data.loyalty['is_enabled'] as bool? ?? true;
    final saved = await showDialog<bool>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('İşletme ayarları'),
          content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: businessName, decoration: const InputDecoration(labelText: 'İşletme adı')),
            TextField(controller: description, maxLines: 2, decoration: const InputDecoration(labelText: 'Açıklama')),
            TextField(controller: phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Telefon')),
            TextField(controller: address, maxLines: 2, decoration: const InputDecoration(labelText: 'Adres')),
            const Divider(),
            SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Gel-al'), value: pickup, onChanged: (v) => setDialogState(() => pickup = v)),
            SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Adrese teslim'), value: delivery, onChanged: (v) => setDialogState(() => delivery = v)),
            TextField(controller: min, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Minimum sepet (₺)')),
            TextField(controller: prep, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Hazırlık süresi (dk)')),
            const Divider(),
            SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Puan sistemi açık'), value: loyalty, onChanged: (v) => setDialogState(() => loyalty = v)),
            TextField(controller: points, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Her 1 ₺ için puan')),
            TextField(controller: redemption, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: '1 puanın indirim değeri (₺)')),
          ])),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Vazgeç')),
            FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Kaydet')),
          ],
        ),
      ),
    );
    if (saved == true) {
      final m = double.tryParse(min.text.trim().replaceAll(',', '.'));
      final p = int.tryParse(prep.text.trim());
      final pts = double.tryParse(points.text.trim().replaceAll(',', '.'));
      final redeemValue = double.tryParse(redemption.text.trim().replaceAll(',', '.'));
      if (businessName.text.trim().isEmpty || (!pickup && !delivery) || m == null || m < 0 || p == null || p < 0 || p > 360 || pts == null || pts < 0 || redeemValue == null || redeemValue < 0) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Ayar değerlerini kontrol et.')));
      } else {
        try {
          await Backend.client.from('businesses').update({
            'name': businessName.text.trim(),
            'description': description.text.trim().isEmpty ? null : description.text.trim(),
            'phone': phone.text.trim().isEmpty ? null : phone.text.trim(),
            'address': address.text.trim().isEmpty ? null : address.text.trim(),
            'pickup_enabled': pickup, 'delivery_enabled': delivery,
            'minimum_order': m, 'estimated_prep_minutes': p,
          }).eq('id', widget.businessId);
          await Backend.client.from('business_loyalty_settings').upsert({
            'business_id': widget.businessId, 'is_enabled': loyalty,
            'points_per_currency': pts, 'redemption_value': redeemValue,
          });
          _reload();
        } catch (e) {
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Ayarlar kaydedilemedi: ' + e.toString())));
        }
      }
    }
    businessName.dispose(); description.dispose(); phone.dispose(); address.dispose();
    min.dispose(); prep.dispose(); points.dispose(); redemption.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.businessName),
      actions: [
        IconButton(icon: const Icon(Icons.settings_outlined), tooltip: 'Ayarlar',
          onPressed: () async { final d = await _future; if (mounted) await _settings(d); }),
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
        final d = snapshot.data!;
        final pending = d.orders.where((o) => o['status'] == 'pending').length;
        return RefreshIndicator(
          onRefresh: () async { _reload(); await _future; },
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(18),
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(color: const Color(0xFF4A2B20), borderRadius: BorderRadius.circular(20)),
                child: Text(
                  d.orders.length.toString() + ' sipariş · ' + d.products.length.toString() + ' ürün · ' + pending.toString() + ' yeni sipariş',
                  style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900),
                ),
              ),
              const SizedBox(height: 18),
              _heading('Siparişler'),
              if (d.orders.isEmpty) const _EmptyPanel('Henüz sipariş gelmedi.')
              else ...d.orders.map((o) => _OrderCard(order: o, busy: _busy, onStatus: (s) => _setStatus(o, s))),
              const SizedBox(height: 18),
              Row(children: [
                Expanded(child: _heading('Ürünlerin')),
                TextButton.icon(onPressed: () => _editProduct(), icon: const Icon(Icons.add), label: const Text('Ürün ekle')),
              ]),
              if (d.products.isEmpty) const _EmptyPanel('Menüne ilk ürününü ekle.')
              else ...d.products.map((p) => Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: const Icon(Icons.icecream_outlined, color: Color(0xFFD58A3A)),
                  title: Text(p['name'] as String),
                  subtitle: Text((p['price'] as num).toStringAsFixed(2) + ' ₺ · ' + ((p['is_available'] as bool) ? 'Satışta' : 'Kapalı')),
                  trailing: PopupMenuButton<String>(
                    onSelected: (v) { if (v == 'edit') _editProduct(product: p); if (v == 'delete') _deleteProduct(p); },
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'edit', child: Text('Düzenle')),
                      PopupMenuItem(value: 'delete', child: Text('Sil')),
                    ],
                  ),
                ),
              )),
              const SizedBox(height: 18),
              Row(children: [
                Expanded(child: _heading('Teslimat bölgeleri')),
                TextButton.icon(onPressed: _addZone, icon: const Icon(Icons.add), label: const Text('Bölge ekle')),
              ]),
              if (d.zones.isEmpty) const _EmptyPanel('Adrese teslim için bölge ekle.')
              else ...d.zones.map((z) => Card(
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
              const SizedBox(height: 16),
              OutlinedButton.icon(onPressed: () => _settings(d), icon: const Icon(Icons.tune), label: const Text('İşletme ve puan ayarları')),
            ],
          ),
        );
      },
    ),
  );
}

class _DashboardData {
  const _DashboardData({required this.business, required this.orders, required this.products, required this.zones, required this.loyalty});
  final Map<String, dynamic> business;
  final List<Map<String, dynamic>> orders;
  final List<Map<String, dynamic>> products;
  final List<Map<String, dynamic>> zones;
  final Map<String, dynamic> loyalty;
}

class _EmptyPanel extends StatelessWidget {
  const _EmptyPanel(this.message);
  final String message;
  @override
  Widget build(BuildContext context) => Card(child: Padding(padding: const EdgeInsets.all(16), child: Text(message, style: const TextStyle(color: Color(0xFF8D7667)))));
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
    final items = (order['order_items'] as List? ?? const []).map((e) => Map<String, dynamic>.from(e as Map));
    return Card(
      margin: const EdgeInsets.only(bottom: 9),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text('#' + order['order_number'].toString() + ' · ' + (order['customer_name_snapshot'] as String), style: const TextStyle(color: Color(0xFF4A2B20), fontWeight: FontWeight.w900))),
            Text((order['total'] as num).toStringAsFixed(2) + ' ₺', style: const TextStyle(color: Color(0xFF9A5C2D), fontWeight: FontWeight.w900)),
          ]),
          const SizedBox(height: 5),
          Text(_statusLabel(status) + ' · ' + (order['fulfillment_type'] == 'delivery' ? 'Adrese teslim' : 'Gel-al'), style: const TextStyle(color: Color(0xFF8D7667), fontSize: 12)),
          const Divider(height: 18),
          ...items.map((i) => Text(i['quantity'].toString() + ' × ' + (i['product_name_snapshot'] as String))),
          if (order['customer_phone_snapshot'] != null) Text('Telefon: ' + order['customer_phone_snapshot'].toString()),
          if (order['delivery_address_snapshot'] != null) Text('Adres: ' + order['delivery_address_snapshot'].toString()),
          if (order['customer_note'] != null && (order['customer_note'] as String).isNotEmpty) Text('Not: ' + order['customer_note'].toString()),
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

Widget _heading(String text) => Text(text, style: const TextStyle(color: Color(0xFF4A2B20), fontSize: 18, fontWeight: FontWeight.w900));

String _statusLabel(String s) => switch (s) {
  'pending' => 'Onay bekliyor', 'accepted' => 'Onaylandı', 'preparing' => 'Hazırlanıyor',
  'ready_for_pickup' => 'Gel-al için hazır', 'out_for_delivery' => 'Yola çıktı',
  'completed' => 'Tamamlandı', 'cancelled' => 'İptal edildi', 'rejected' => 'Reddedildi', _ => s,
};

String _statusAction(String s) => switch (s) {
  'accepted' => 'Siparişi kabul et', 'rejected' => 'Reddet', 'preparing' => 'Hazırlanıyor',
  'ready_for_pickup' => 'Gel-al için hazır', 'out_for_delivery' => 'Yola çıktı',
  'completed' => 'Tamamlandı', 'cancelled' => 'İptal et', _ => _statusLabel(s),
};
