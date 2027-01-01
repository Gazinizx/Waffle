import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../../core/dessert_art.dart';

import '../../core/presentation.dart';

import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../core/backend.dart';
import '../../core/money.dart';
import '../more/privacy_page.dart';
import '../loyalty/merchant_stamps.dart';
import '../../core/image_storage.dart';
import '../../core/notification_service.dart';
import 'product_options_management_page.dart';
import 'business_reviews_page.dart';
import 'business_categories_management_page.dart';
import '../addresses/map_location_picker.dart';

class BusinessDashboardPage extends StatefulWidget {
  const BusinessDashboardPage({
    required this.businessId,
    required this.businessName,
    this.isOwner = true,
    super.key,
  });
  final String businessId;
  final String businessName;
  final bool isOwner;

  @override
  State<BusinessDashboardPage> createState() => _BusinessDashboardPageState();
}

class _BusinessDashboardPageState extends State<BusinessDashboardPage> {
  late Future<_DashboardData> _future;
  RealtimeChannel? _ordersChannel;
  bool _busy = false;
  int _selectedTab = 0;
  bool _pendingOnly = false;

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
    if (!Backend.isInitialized || Backend.client.auth.currentUser == null) {
      return;
    }
    _ordersChannel = Backend.client
        .channel('business-orders-${widget.businessId}')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'orders',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'business_id',
            value: widget.businessId,
          ),
          callback: (payload) => _reload(),
        )
        .subscribe();
  }

  @override
  void dispose() {
    final channel = _ordersChannel;
    if (channel != null) Backend.client.removeChannel(channel);
    super.dispose();
  }

  Future<List<Map<String, dynamic>>> _loadAllBusinessOrders() async {
    final all = <Map<String, dynamic>>[];
    const pageSize = 500;
    var offset = 0;
    while (true) {
      final rows = await Backend.client
          .from('orders')
          .select(
            'id,order_number,status,fulfillment_type,total,subtotal,delivery_fee,coupon_discount,payment_method,created_at,customer_name_snapshot,customer_phone_snapshot,delivery_address_snapshot,delivery_latitude,delivery_longitude,delivery_location_token,customer_note,order_items(*)',
          )
          .eq('business_id', widget.businessId)
          .order('created_at', ascending: false)
          .range(offset, offset + pageSize - 1);
      all.addAll(rows.map((row) => Map<String, dynamic>.from(row)));
      if (rows.length < pageSize) break;
      offset += pageSize;
    }
    return all;
  }

  Future<_DashboardData> _load() async {
    final businessQuery = Backend.client
        .from('businesses')
        .select(
          'id,name,description,logo_url,cover_url,phone,address,pickup_enabled,delivery_enabled,delivery_latitude,delivery_longitude,minimum_order,estimated_prep_minutes',
        )
        .eq('id', widget.businessId)
        .single();
    final ordersQuery = _loadAllBusinessOrders();

    if (!widget.isOwner) {
      final rows = await Future.wait<dynamic>([businessQuery, ordersQuery]);
      return _DashboardData(
        business: Map<String, dynamic>.from(rows[0] as Map),
        orders: (rows[1] as List)
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList(),
      );
    }

    final rows = await Future.wait<dynamic>([
      businessQuery,
      ordersQuery,
      Backend.client
          .from('products')
          .select(
            'id,name,description,image_url,price,is_available,stock_quantity,category_id',
          )
          .eq('business_id', widget.businessId)
          .order('created_at', ascending: false),
      Backend.client
          .from('delivery_zones')
          .select(
            'id,city,district,neighborhoods,radius_km,delivery_fee,minimum_order,estimated_delivery_minutes,is_active',
          )
          .eq('business_id', widget.businessId)
          .order('city'),
      Backend.client
          .from('business_reviews')
          .select(
            'id,rating,comment,created_at,orders(order_number,customer_name_snapshot)',
          )
          .eq('business_id', widget.businessId)
          .order('created_at', ascending: false),
      Backend.client
          .from('coupons')
          .select(
            'id,code,discount_type,discount_value,minimum_order,usage_limit,usage_count,is_active,starts_at,ends_at',
          )
          .eq('business_id', widget.businessId)
          .order('created_at', ascending: false),
    ]);
    return _DashboardData(
      business: Map<String, dynamic>.from(rows[0] as Map),
      orders: (rows[1] as List)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList(),
      products: (rows[2] as List)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList(),
      zones: (rows[3] as List)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList(),
      reviews: (rows[4] as List)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList(),
      coupons: (rows[5] as List)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList(),
    );
  }

  void _reload() {
    if (mounted) {
      setState(() {
        _future = _load();
      });
    }
  }

  Future<void> _setActive(String table, String id, bool enabled) async {
    try {
      await Backend.client
          .from(table)
          .update({'is_active': enabled})
          .eq('business_id', widget.businessId)
          .eq('id', id)
          .select('id')
          .single();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Değişiklik doğrulanamadı. Güncel durumu kontrol et.',
            ),
          ),
        );
      }
    }
    _reload();
  }

  Future<void> _setStatus(Map<String, dynamic> order, String status) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await Backend.client
          .from('orders')
          .update({'status': status})
          .eq('id', order['id'] as String)
          .eq('business_id', widget.businessId)
          .eq('status', order['status'] as String)
          .select('id')
          .single();
      var notice = 'Sipariş: ${_statusLabel(status)}';
      try {
        final push = await Backend.client.functions.invoke(
          'send-order-notification',
          body: {'order_id': order['id'], 'event': status},
        );
        final data = push.data;
        final sent = data is Map ? (data['sent'] as num?)?.toInt() ?? 0 : 0;
        if (sent > 0) {
          notice += ' · Müşteriye $sent bildirim gönderildi.';
        } else {
          notice += ' · Müşteri bildirimi gönderilemedi.';
          debugPrint('Tatlı Krizim customer push not delivered: $data');
        }
      } catch (error) {
        notice += ' · Bildirim hatası oluştu.';
        debugPrint('Tatlı Krizim customer push invocation failed: $error');
      }
      _reload();
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(notice)));
      }
    } catch (_) {
      _reload();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Durum doğrulanamadı. Tekrar işlem yapmadan önce siparişi kontrol et.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _editProduct({Map<String, dynamic>? product}) async {
    final name = TextEditingController(text: product?['name'] as String? ?? '');
    final description = TextEditingController(
      text: product?['description'] as String? ?? '',
    );
    final price = TextEditingController(
      text: product == null ? '' : (product['price'] as num).toString(),
    );
    final image = TextEditingController(
      text: product?['image_url'] as String? ?? '',
    );
    final stock = TextEditingController(
      text: product?['stock_quantity']?.toString() ?? '',
    );

    try {
      final categoryRows = await Backend.client
          .from('business_categories')
          .select('id,name')
          .eq('business_id', widget.businessId)
          .eq('is_active', true)
          .order('sort_order');
      final categories = categoryRows
          .map((row) => Map<String, dynamic>.from(row))
          .toList();
      var categoryId = product?['category_id'] as String?;
      if (categoryId != null &&
          !categories.any((category) => category['id'] == categoryId)) {
        categoryId = null;
      }
      if (!mounted) return;
      var available = product?['is_available'] as bool? ?? true;

      final editor = GlobalKey<FormState>();
      final saved = await showEditorDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => StatefulBuilder(
          builder: (context, setDialogState) => Dialog(
            insetPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 20,
            ),
            backgroundColor: const Color(0xFFFFF4F0),
            child: SizedBox(
              width: 540,
              height: MediaQuery.of(context).size.height * .88,
              child: Form(
                key: editor,
                child: SingleChildScrollView(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.fromLTRB(20, 17, 12, 17),
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            colors: [Color(0xFF572238), Color(0xFFB62651)],
                          ),
                          borderRadius: BorderRadius.vertical(
                            top: Radius.circular(26),
                          ),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    product == null
                                        ? 'Menüne ürün ekle'
                                        : 'Ürünü düzenle',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 19,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  const Text(
                                    'Ürün bilgilerini adım adım tamamla',
                                    style: TextStyle(
                                      color: Color(0xFFFFF0F4),
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: 'Kapat',
                              onPressed: () =>
                                  Navigator.pop(dialogContext, false),
                              icon: const Icon(
                                Icons.close_rounded,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(18, 18, 18, 22),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const _EditorSectionTitle(
                              number: '01',
                              title: 'Ürün bilgileri',
                              subtitle:
                                  'Müşterinin göreceği isim ve kısa açıklama.',
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: name,
                              validator: (text) => (text ?? '').trim().isEmpty
                                  ? 'Ürün adını gir.'
                                  : null,
                              textCapitalization: TextCapitalization.sentences,
                              decoration: const InputDecoration(
                                labelText: 'Ürün adı',
                                hintText: 'Örn. Çilekli Belçika Waffle',
                                prefixIcon: Icon(Icons.cake_outlined),
                              ),
                            ),
                            const SizedBox(height: 10),
                            TextField(
                              controller: description,
                              maxLines: 3,
                              textCapitalization: TextCapitalization.sentences,
                              decoration: const InputDecoration(
                                labelText: 'Ürün açıklaması',
                                hintText:
                                    'İçeriğini ve öne çıkan lezzetini anlat.',
                                alignLabelWithHint: true,
                              ),
                            ),
                            const SizedBox(height: 22),
                            const _EditorSectionTitle(
                              number: '02',
                              title: 'Ürün fotoğrafı',
                              subtitle:
                                  'Net ve iştah açıcı bir ürün görseli kullan.',
                            ),
                            const SizedBox(height: 12),
                            Container(
                              width: double.infinity,
                              height: 164,
                              clipBehavior: Clip.antiAlias,
                              decoration: BoxDecoration(
                                color: const Color(0xFFF2D5DE),
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(
                                  color: const Color(0xFFF2D5DE),
                                ),
                              ),
                              child: image.text.trim().isEmpty
                                  ? const Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          Icons.add_photo_alternate_outlined,
                                          size: 38,
                                          color: Color(0xFFB62651),
                                        ),
                                        SizedBox(height: 8),
                                        Text(
                                          'Henüz fotoğraf seçilmedi',
                                          style: TextStyle(
                                            color: Color(0xFF765160),
                                          ),
                                        ),
                                      ],
                                    )
                                  : Image.network(
                                      image.text.trim(),
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, __, ___) =>
                                          const Center(
                                            child: Icon(
                                              Icons.broken_image_outlined,
                                              size: 38,
                                              color: Color(0xFFB62651),
                                            ),
                                          ),
                                    ),
                            ),
                            const SizedBox(height: 9),
                            SizedBox(
                              width: double.infinity,
                              child: OutlinedButton.icon(
                                onPressed: () async {
                                  try {
                                    final file = await ImagePicker().pickImage(
                                      source: ImageSource.gallery,
                                      imageQuality: 82,
                                      maxWidth: 1600,
                                    );
                                    if (file == null || !context.mounted) {
                                      return;
                                    }
                                    final extension = file.name.contains('.')
                                        ? file.name
                                              .split('.')
                                              .last
                                              .toLowerCase()
                                        : 'jpg';
                                    final path =
                                        'businesses/${widget.businessId}/products/${DateTime.now().microsecondsSinceEpoch}.$extension';
                                    final url = await ImageStorage.upload(
                                      file: file,
                                      path: path,
                                    );
                                    if (context.mounted) {
                                      setDialogState(() => image.text = url);
                                    }
                                  } catch (error) {
                                    if (mounted) {
                                      ScaffoldMessenger.of(this.context)
                                          .showSnackBar(
                                            const SnackBar(
                                              content: Text(
                                                'Fotoğraf yüklenemedi. Lütfen tekrar dene.',
                                              ),
                                            ),
                                          );
                                    }
                                  }
                                },
                                icon: const Icon(Icons.photo_library_outlined),
                                label: const Text('Galeriden fotoğraf seç'),
                              ),
                            ),
                            const SizedBox(height: 22),
                            const _EditorSectionTitle(
                              number: '03',
                              title: 'Fiyat ve stok',
                              subtitle:
                                  'Fiyatı ve stok takibini buradan yönet.',
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: price,
                              validator: _amountError,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              textInputAction: TextInputAction.next,
                              decoration: const InputDecoration(
                                labelText: 'Satış fiyatı',
                                suffixText: '₺',
                                errorMaxLines: 2,
                                prefixIcon: Icon(Icons.payments_outlined),
                              ),
                            ),
                            const SizedBox(height: 14),
                            TextFormField(
                              controller: stock,
                              keyboardType: TextInputType.number,
                              validator: (text) {
                                if (text == null || text.trim().isEmpty) {
                                  return null;
                                }
                                return (int.tryParse(text.trim()) ?? -1) < 0
                                    ? '0 veya daha büyük bir tam sayı gir.'
                                    : null;
                              },
                              decoration: const InputDecoration(
                                labelText: 'Stok adedi',
                                hintText: 'Sınırsız',
                                errorMaxLines: 3,
                                prefixIcon: Icon(Icons.inventory_2_outlined),
                              ),
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              'Stok alanını boş bırakırsan ürün sınırsız stoklu olur.',
                              style: TextStyle(
                                fontSize: 11,
                                color: Color(0xFF765160),
                              ),
                            ),
                            const SizedBox(height: 22),
                            const _EditorSectionTitle(
                              number: '04',
                              title: 'Kategori ve görünürlük',
                              subtitle: 'Ürünün menüde nerede ve nasıl görüneceğini seç.',
                            ),
                            const SizedBox(height: 12),
                            DropdownButtonFormField<String?>(
                              initialValue: categoryId,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Ürün kategorisi',
                                prefixIcon: Icon(Icons.category_outlined),
                              ),
                              items: [
                                const DropdownMenuItem<String?>(
                                  value: null,
                                  child: Text('Kategorisiz'),
                                ),
                                ...categories.map(
                                  (category) => DropdownMenuItem<String?>(
                                    value: category['id'] as String,
                                    child: Text(category['name'] as String),
                                  ),
                                ),
                              ],
                              onChanged: (value) =>
                                  setDialogState(() => categoryId = value),
                            ),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: TextButton.icon(
                                onPressed: () async {
                                  final categoryName = TextEditingController();
                                  final categoryForm = GlobalKey<FormState>();
                                  final value = await showEditorDialog<String>(
                                    context: context,
                                    builder: (categoryContext) => AlertDialog(
                                      title: const DialogHeading(
                                        Icons.category_outlined,
                                        Text('Yeni kategori oluştur'),
                                      ),
                                      scrollable: true,
                                      content: Form(
                                        key: categoryForm,
                                        child: TextFormField(
                                          controller: categoryName,
                                          maxLength: 50,
                                          validator: (text) =>
                                              (text ?? '').trim().isEmpty
                                              ? 'Kategori adını gir.'
                                              : null,
                                          autofocus: true,
                                          textCapitalization:
                                              TextCapitalization.words,
                                          decoration: const InputDecoration(
                                            labelText: 'Kategori adı',
                                            hintText:
                                                'Örn. Waffle, İçecek, Tatlı',
                                          ),
                                        ),
                                      ),
                                      actions: [
                                        TextButton(
                                          onPressed: () =>
                                              Navigator.pop(categoryContext),
                                          child: const Text('Vazgeç'),
                                        ),
                                        FilledButton(
                                          onPressed: () {
                                            if (categoryForm.currentState!
                                                .validate()) {
                                              Navigator.pop(
                                                categoryContext,
                                                categoryName.text.trim(),
                                              );
                                            }
                                          },
                                          child: const Text('Kategori ekle'),
                                        ),
                                      ],
                                    ),
                                  );
                                  categoryName.dispose();
                                  if (value == null || value.isEmpty) return;
                                  try {
                                    final row = await Backend.client
                                        .from('business_categories')
                                        .insert({
                                          'business_id': widget.businessId,
                                          'name': value,
                                          'sort_order': categories.length,
                                          'is_active': true,
                                        })
                                        .select('id,name')
                                        .single();
                                    if (!context.mounted) return;
                                    setDialogState(() {
                                      categories.add(
                                        Map<String, dynamic>.from(row),
                                      );
                                      categoryId = row['id'] as String;
                                    });
                                  } catch (error) {
                                    if (mounted) {
                                      ScaffoldMessenger.of(this.context)
                                          .showSnackBar(
                                            const SnackBar(
                                              content: Text(
                                                'Kategori eklenemedi. Lütfen tekrar dene.',
                                              ),
                                            ),
                                          );
                                    }
                                  }
                                },
                                icon: const Icon(Icons.add_circle_outline),
                                label: const Text('Yeni kategori oluştur'),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Material(
                              color: Colors.white,
                              clipBehavior: Clip.antiAlias,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(15),
                                side: const BorderSide(
                                  color: Color(0xFFF2D5DE),
                                ),
                              ),
                              child: SwitchListTile(
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                ),
                                activeThumbColor: const Color(0xFFB62651),
                                title: const Text(
                                  'Satışa açık',
                                  style: TextStyle(fontWeight: FontWeight.w800),
                                ),
                                subtitle: Text(
                                  available
                                      ? 'Müşteriler bu ürünü sipariş edebilir.'
                                      : 'Ürün menüde satışa kapalı görünecek.',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: Color(0xFF765160),
                                  ),
                                ),
                                secondary: const Icon(
                                  Icons.storefront_outlined,
                                  color: Color(0xFFB62651),
                                ),
                                value: available,
                                onChanged: (value) =>
                                    setDialogState(() => available = value),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.fromLTRB(18, 12, 18, 16),
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          border: Border(
                            top: BorderSide(color: Color(0xFFF2D5DE)),
                          ),
                          borderRadius: BorderRadius.vertical(
                            bottom: Radius.circular(26),
                          ),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                onPressed: () =>
                                    Navigator.pop(dialogContext, false),
                                child: const Text('Vazgeç'),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              flex: 2,
                              child: FilledButton.icon(
                                onPressed: () {
                                  if (!editor.currentState!.validate()) return;
                                  Navigator.pop(dialogContext, true);
                                },
                                icon: const Icon(Icons.check_rounded),
                                label: const Text('Kaydet'),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      if (saved == true) {
        final stockValue = stock.text.trim().isEmpty
            ? null
            : int.parse(stock.text.trim());
        final payload = {
          'business_id': widget.businessId,
          'name': name.text.trim(),
          'description': description.text.trim().isEmpty
              ? null
              : description.text.trim(),
          'image_url': image.text.trim().isEmpty ? null : image.text.trim(),
          'category_id': categoryId,
          'price': double.parse(price.text.trim().replaceAll(',', '.')),
          'stock_quantity': stockValue,
          'is_available': available && (stockValue == null || stockValue > 0),
        };
        String? createdProductId;
        if (product == null) {
          final created = await Backend.client
              .from('products')
              .insert(payload)
              .select('id')
              .single();
          createdProductId = created['id'] as String;
        } else {
          await Backend.client
              .from('products')
              .update(payload)
              .eq('id', product['id'] as String)
              .eq('business_id', widget.businessId);
        }
        _reload();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                product == null ? 'Ürün menüne eklendi.' : 'Ürün güncellendi.',
              ),
            ),
          );
          if (createdProductId != null) {
            await Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => ProductOptionsManagementPage(
                  businessId: widget.businessId,
                  productId: createdProductId!,
                  productName: name.text.trim(),
                ),
              ),
            );
            _reload();
          }
        }
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Ürün kaydedilemedi. Lütfen tekrar dene.'),
          ),
        );
      }
    } finally {
      name.dispose();
      description.dispose();
      price.dispose();
      image.dispose();
      stock.dispose();
    }
  }

  Future<void> _deleteProduct(Map<String, dynamic> product) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        scrollable: true,
        title: const DialogHeading(
          Icons.delete_outline_rounded,
          Text('Ürün menüden kaldırılsın mı?'),
          caution: true,
        ),
        content: Text('${product['name'] as String} satışa kapatılacak.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(d, true),
            child: const Text('Kaldır'),
          ),
        ],
      ),
    );
    if (yes != true) return;
    try {
      await Backend.client
          .from('products')
          .update({'is_available': false})
          .eq('id', product['id'] as String)
          .eq('business_id', widget.businessId);
      _reload();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Ürün kaldırılamadı. Tekrar dene.')),
        );
      }
    }
  }

  String? _amountError(String? text) {
    final amount = double.tryParse((text ?? '').trim().replaceAll(',', '.'));
    return amount != null && amount.isFinite && amount >= 0
        ? null
        : '0 veya daha yüksek bir tutar gir.';
  }

  Future<void> _addZone([Map<String, dynamic>? existing]) async {
    final city = TextEditingController(
      text: existing?['city'] as String? ?? '',
    );
    final district = TextEditingController(
      text: existing?['district'] as String? ?? '',
    );
    final neighborhoods = TextEditingController(
      text: (existing?['neighborhoods'] as List? ?? const []).join(', '),
    );
    final radius = TextEditingController(
      text: (existing?['radius_km'] ?? 5).toString(),
    );
    final eta = TextEditingController(
      text: (existing?['estimated_delivery_minutes'] ?? 30).toString(),
    );
    final fee = TextEditingController(
      text: (existing?['delivery_fee'] ?? 0).toString(),
    );
    final minimum = TextEditingController(
      text: (existing?['minimum_order'] ?? 0).toString(),
    );
    final form = GlobalKey<FormState>();
    final saved = await showEditorDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: DialogHeading(
          Icons.delivery_dining_rounded,
          Text(
            existing == null
                ? 'Teslimat bölgesi ekle'
                : 'Teslimat bölgesini düzenle',
          ),
        ),
        scrollable: true,
        content: Form(
          key: form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  '01 · Teslimat konumu',
                  style: TextStyle(
                    color: Color(0xFFB62651),
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              for (final field in [(city, 'İl'), (district, 'İlçe')]) ...[
                TextFormField(
                  controller: field.$1,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  validator: (text) => (text ?? '').trim().isEmpty
                      ? '${field.$2} gerekli.'
                      : null,
                  decoration: InputDecoration(
                    labelText: field.$2,
                    prefixIcon: const Icon(Icons.location_on_outlined),
                  ),
                ),
                const SizedBox(height: 14),
              ],
              const SizedBox(height: 12),
              const Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  '02 · Mahalle kapsamı',
                  style: TextStyle(
                    color: Color(0xFFB62651),
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              const SizedBox(height: 7),
              TextField(
                controller: neighborhoods,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Hizmet verilen mahalleler',
                  hintText: 'Örn. Hunat, Gülük, Sahabiye',
                  helperText: 'Virgülle ayır. Tüm ilçe için boş bırak.',
                  helperMaxLines: 3,
                ),
              ),
              Wrap(
                spacing: 7,
                runSpacing: 5,
                children: [
                  ActionChip(
                    label: const Text('Tüm ilçe'),
                    avatar: const Icon(Icons.location_city_rounded, size: 16),
                    onPressed: () => neighborhoods.clear(),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  '03 · Ulaşım mesafesi',
                  style: TextStyle(
                    color: Color(0xFFB62651),
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              const SizedBox(height: 7),
              TextFormField(
                controller: radius,
                validator: (text) {
                  final km = double.tryParse(
                    (text ?? '').trim().replaceAll(',', '.'),
                  );
                  return km != null && km >= .5 && km <= 200
                      ? null
                      : '0,5–200 km arasında olmalı.';
                },
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Mesafe sınırı',
                  suffixText: 'km',
                  helperText: 'Haritadaki konumuna göre ölçülür.',
                  helperMaxLines: 3,
                  errorMaxLines: 2,
                ),
              ),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: ['5', '10', '20', '50', '100', '200']
                    .map(
                      (value) => ActionChip(
                        label: Text('$value km'),
                        onPressed: () => radius.text = value,
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: 12),
              const Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  '04 · Teslimat koşulları',
                  style: TextStyle(
                    color: Color(0xFFB62651),
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              const SizedBox(height: 7),
              TextFormField(
                controller: eta,
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Teslimat süresi',
                  suffixText: 'dk',
                  errorMaxLines: 2,
                ),
                validator: (text) {
                  final minutes = int.tryParse((text ?? '').trim());
                  return minutes != null && minutes >= 5 && minutes <= 180
                      ? null
                      : '5–180 dakika arasında olmalı.';
                },
              ),
              for (final field in [
                (fee, 'Teslimat ücreti'),
                (minimum, 'Minimum sipariş'),
              ]) ...[
                const SizedBox(height: 14),
                TextFormField(
                  controller: field.$1,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: field.$2,
                    suffixText: '₺',
                    errorMaxLines: 2,
                  ),
                  validator: _amountError,
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) Navigator.pop(d, true);
            },
            child: Text(existing == null ? 'Ekle' : 'Kaydet'),
          ),
        ],
      ),
    );
    if (saved == true) {
      final radiusValue = double.tryParse(
        radius.text.trim().replaceAll(',', '.'),
      );
      final etaValue = int.tryParse(eta.text.trim());
      final f = double.tryParse(fee.text.trim().replaceAll(',', '.'));
      final m = double.tryParse(minimum.text.trim().replaceAll(',', '.'));
      final neighborhoodList = neighborhoods.text
          .split(',')
          .map((item) => item.trim())
          .where((item) => item.isNotEmpty)
          .toSet()
          .toList();
      if (city.text.trim().isNotEmpty &&
          district.text.trim().isNotEmpty &&
          radiusValue != null &&
          radiusValue >= 0.5 &&
          radiusValue <= 200 &&
          etaValue != null &&
          etaValue >= 5 &&
          etaValue <= 180 &&
          f != null &&
          f >= 0 &&
          m != null &&
          m >= 0) {
        try {
          final payload = {
            'business_id': widget.businessId,
            'city': city.text.trim(),
            'district': district.text.trim(),
            'neighborhoods': neighborhoodList,
            'radius_km': radiusValue,
            'estimated_delivery_minutes': etaValue,
            'delivery_fee': f,
            'minimum_order': m,
          };
          if (existing == null) {
            await Backend.client.from('delivery_zones').insert(payload);
          } else {
            await Backend.client
                .from('delivery_zones')
                .update(payload)
                .eq('id', existing['id'] as String)
                .eq('business_id', widget.businessId);
          }
          _reload();
        } catch (e) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Bölge eklenemedi. Lütfen tekrar dene.'),
              ),
            );
          }
        }
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'İl, ilçe, mahalle, 0,5–200 km sınırı ve ücret bilgilerini kontrol et.',
            ),
          ),
        );
      }
    }
    city.dispose();
    district.dispose();
    neighborhoods.dispose();
    radius.dispose();
    eta.dispose();
    fee.dispose();
    minimum.dispose();
  }

  Future<void> _addCoupon({Map<String, dynamic>? coupon}) async {
    final isEditing = coupon != null;
    final code = TextEditingController(text: coupon?['code'] as String? ?? '');
    final value = TextEditingController(
      text: coupon?['discount_value']?.toString() ?? '',
    );
    final minimum = TextEditingController(
      text: (coupon?['minimum_order'] ?? 0).toString(),
    );
    final usageLimit = TextEditingController(
      text: coupon?['usage_limit']?.toString() ?? '',
    );
    var type = coupon?['discount_type'] as String? ?? 'fixed';
    DateTime? startsAt = DateTime.tryParse(
      coupon?['starts_at']?.toString() ?? '',
    )?.toLocal();
    DateTime? endsAt = DateTime.tryParse(coupon?['ends_at']?.toString() ?? '')
        ?.toLocal();

    String dateLabel(DateTime? date) => date == null
        ? 'Sınır yok'
        : '${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}.${date.year}';

    final form = GlobalKey<FormState>();
    Future<void> pickDate(
      BuildContext context,
      StateSetter rebuild, {
      required bool start,
    }) async {
      final first = !start && startsAt != null
          ? DateUtils.dateOnly(startsAt!)
          : DateTime(2024);
      final initial = (start ? startsAt : endsAt) ?? DateTime.now();
      final selected = await showDatePicker(
        context: context,
        initialDate: initial.isBefore(first) ? first : initial,
        firstDate: first,
        lastDate: DateTime(2100, 12, 31),
      );
      if (selected == null || !context.mounted) return;
      rebuild(() {
        if (start) {
          startsAt = selected;
          if (endsAt?.isBefore(selected) ?? false) endsAt = null;
        } else {
          endsAt = selected;
        }
      });
    }

    final saved = await showEditorDialog<bool>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: DialogHeading(
            Icons.confirmation_number_outlined,
            Text(isEditing ? 'Kuponu düzenle' : 'Yeni kupon oluştur'),
          ),
          scrollable: true,
          content: Form(
            key: form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  controller: code,
                  enabled: !isEditing,
                  validator: (text) =>
                      RegExp(r'^[A-Z0-9_-]{3,20}$')
                          .hasMatch((text ?? '').trim().toUpperCase())
                      ? null
                      : '3–20 karakter kullan. A–Z, 0–9, - ve _ geçerli.',
                  textCapitalization: TextCapitalization.characters,
                  decoration: const InputDecoration(
                    labelText: 'Kupon kodu',
                    hintText: 'Örn. TATLI20',
                    errorMaxLines: 3,
                  ),
                ),
                const SizedBox(height: 14),
                DropdownButtonFormField<String>(
                  initialValue: type,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'İndirim türü'),
                  items: const [
                    DropdownMenuItem(
                      value: 'fixed',
                      child: Text('Sabit tutar (₺)'),
                    ),
                    DropdownMenuItem(
                      value: 'percentage',
                      child: Text('Yüzde (%)'),
                    ),
                  ],
                  onChanged: (v) => setDialogState(() => type = v ?? 'fixed'),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: value,
                  validator: (text) {
                    final amount = double.tryParse(
                      (text ?? '').trim().replaceAll(',', '.'),
                    );
                    if (amount == null || !amount.isFinite || amount <= 0) {
                      return 'Pozitif bir değer gir.';
                    }
                    if (type == 'percentage' && amount > 100) {
                      return 'En fazla %100 olabilir.';
                    }
                    return null;
                  },
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: 'İndirim',
                    suffixText: type == 'fixed' ? '₺' : '%',
                    errorMaxLines: 2,
                  ),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: minimum,
                  validator: _amountError,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Minimum sepet',
                    suffixText: '₺',
                    errorMaxLines: 2,
                  ),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: usageLimit,
                  keyboardType: TextInputType.number,
                  validator: (text) {
                    if (text == null || text.trim().isEmpty) return null;
                    return (int.tryParse(text.trim()) ?? 0) < 1
                        ? 'En az 1 kullanım olmalı.'
                        : null;
                  },
                  decoration: const InputDecoration(
                    labelText: 'Kullanım limiti',
                    helperText: 'Sınırsız kullanım için boş bırak.',
                    helperMaxLines: 2,
                    errorMaxLines: 2,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Geçerlilik tarihleri',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 6),
                for (final start in [true, false])
                  OutlinedButton.icon(
                    icon: Icon(
                      start
                          ? Icons.event_available_outlined
                          : Icons.event_busy_outlined,
                    ),
                    label: Text(
                      "${start ? 'Başlangıç' : 'Bitiş'} · ${dateLabel(start ? startsAt : endsAt)}",
                    ),
                    onPressed: () =>
                        pickDate(context, setDialogState, start: start),
                  ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    onPressed: () => setDialogState(() {
                      startsAt = null;
                      endsAt = null;
                    }),
                    child: const Text('Tarih sınırlarını kaldır'),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(d, false),
              child: const Text('Vazgeç'),
            ),
            FilledButton(
              onPressed: () {
                if (form.currentState!.validate()) Navigator.pop(d, true);
              },
              child: Text(isEditing ? 'Kaydet' : 'Oluştur'),
            ),
          ],
        ),
      ),
    );

    if (saved == true) {
      final normalized = code.text.trim().toUpperCase();
      final discount = double.tryParse(value.text.trim().replaceAll(',', '.'));
      final minValue = double.tryParse(
        minimum.text.trim().replaceAll(',', '.'),
      );
      final limit = usageLimit.text.trim().isEmpty
          ? null
          : int.tryParse(usageLimit.text.trim());
      final validCode = RegExp(r'^[A-Z0-9_-]{3,20}$').hasMatch(normalized);
      final validDates =
          startsAt == null || endsAt == null || !endsAt!.isBefore(startsAt!);
      if (!validCode ||
          discount == null ||
          discount <= 0 ||
          (type == 'percentage' && discount > 100) ||
          minValue == null ||
          minValue < 0 ||
          (usageLimit.text.trim().isNotEmpty && (limit == null || limit < 1)) ||
          !validDates) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Kupon bilgilerini ve geçerlilik tarihlerini kontrol et.',
              ),
            ),
          );
        }
      } else {
        final payload = <String, dynamic>{
          'discount_type': type,
          'discount_value': discount,
          'minimum_order': minValue,
          'usage_limit': limit,
          'starts_at': startsAt == null
              ? null
              : DateTime(
                  startsAt!.year,
                  startsAt!.month,
                  startsAt!.day,
                ).toUtc().toIso8601String(),
          'ends_at': endsAt == null
              ? null
              : DateTime(
                  endsAt!.year,
                  endsAt!.month,
                  endsAt!.day,
                  23,
                  59,
                  59,
                ).toUtc().toIso8601String(),
        };
        if (!isEditing) {
          payload.addAll({
            'business_id': widget.businessId,
            'code': normalized,
            'is_active': true,
          });
        }
        try {
          if (isEditing) {
            await Backend.client
                .from('coupons')
                .update(payload)
                .eq('id', coupon['id'] as String)
                .eq('business_id', widget.businessId);
          } else {
            await Backend.client.from('coupons').insert(payload);
          }
          _reload();
        } catch (e) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Kupon kaydedilemedi. Lütfen tekrar dene.'),
              ),
            );
          }
        }
      }
    }
    code.dispose();
    value.dispose();
    minimum.dispose();
    usageLimit.dispose();
  }

  Future<void> _settings(_DashboardData data) async {
    final businessName = TextEditingController(
      text: data.business['name'] as String,
    );
    final description = TextEditingController(
      text: data.business['description'] as String? ?? '',
    );
    final logo = TextEditingController(
      text: data.business['logo_url'] as String? ?? '',
    );
    final cover = TextEditingController(
      text: data.business['cover_url'] as String? ?? '',
    );
    final phone = TextEditingController(
      text: data.business['phone'] as String? ?? '',
    );
    final address = TextEditingController(
      text: data.business['address'] as String? ?? '',
    );
    final minimum = TextEditingController(
      text: (data.business['minimum_order'] as num).toString(),
    );
    final prep = TextEditingController(
      text: data.business['estimated_prep_minutes'].toString(),
    );
    double? deliveryLatitude = (data.business['delivery_latitude'] as num?)
        ?.toDouble();
    double? deliveryLongitude = (data.business['delivery_longitude'] as num?)
        ?.toDouble();
    var delivery = data.business['delivery_enabled'] as bool;
    final editor = GlobalKey<FormState>();
    Widget section(
      String title,
      String subtitle,
      IconData icon,
      List<Widget> children,
    ) => Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFFFF),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFF2D5DE)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: const Color(0xFFFFEAF0),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(icon, color: const Color(0xFFB62651), size: 21),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: Color(0xFF40202D),
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: Color(0xFF765160),
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ...children,
        ],
      ),
    );

    final saved = await showEditorDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (d) => StatefulBuilder(
        builder: (context, setDialogState) => Dialog(
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 18,
          ),
          backgroundColor: const Color(0xFFFFF4F0),
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(26),
          ),
          child: SizedBox(
            width: 560,
            height: MediaQuery.of(context).size.height * .92,
            child: Form(
              key: editor,
              child: SingleChildScrollView(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.fromLTRB(20, 19, 14, 19),
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            Color(0xFF572238),
                            Color(0xFF812440),
                            Color(0xFFB62651),
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 46,
                            height: 46,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: .16),
                              borderRadius: BorderRadius.circular(15),
                            ),
                            child: const Icon(
                              Icons.tune_rounded,
                              color: Colors.white,
                              size: 24,
                            ),
                          ),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'İşletme ayarları',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 19,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                                SizedBox(height: 3),
                                Text(
                                  'Mağazanı ve teslimat tercihlerini yönet',
                                  style: TextStyle(
                                    color: Color(0xFFFFF0F4),
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: () => Navigator.pop(d, false),
                            tooltip: 'Kapat',
                            icon: const Icon(
                              Icons.close_rounded,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 17, 16, 20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          section(
                            'Mağaza kimliği',
                            'Müşterilerin mağazanı tanımasını sağla.',
                            Icons.storefront_rounded,
                            [
                              TextFormField(
                                controller: businessName,
                                validator: (text) => (text ?? '').trim().isEmpty
                                    ? 'İşletme adını gir.'
                                    : null,
                                textCapitalization: TextCapitalization.words,
                                decoration: const InputDecoration(
                                  labelText: 'İşletme adı',
                                  prefixIcon: Icon(Icons.storefront_outlined),
                                ),
                              ),
                              const SizedBox(height: 11),
                              TextField(
                                controller: description,
                                maxLines: 3,
                                textCapitalization:
                                    TextCapitalization.sentences,
                                decoration: const InputDecoration(
                                  labelText: 'Mağaza açıklaması',
                                  alignLabelWithHint: true,
                                  hintText:
                                      'Lezzetlerini ve mağazanı kısaca tanıt.',
                                ),
                              ),
                              const SizedBox(height: 14),
                              Row(
                                children: [
                                  Container(
                                    width: 68,
                                    height: 68,
                                    clipBehavior: Clip.antiAlias,
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFFFEAF0),
                                      borderRadius: BorderRadius.circular(17),
                                    ),
                                    child: logo.text.trim().isEmpty
                                        ? const Icon(
                                            Icons.storefront_rounded,
                                            color: Color(0xFFB62651),
                                            size: 30,
                                          )
                                        : Image.network(
                                            logo.text.trim(),
                                            fit: BoxFit.cover,
                                            errorBuilder: (_, __, ___) =>
                                                const Icon(
                                                  Icons.storefront_rounded,
                                                  color: Color(0xFFB62651),
                                                  size: 30,
                                                ),
                                          ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        const Text(
                                          'Mağaza logosu',
                                          style: TextStyle(
                                            fontWeight: FontWeight.w800,
                                            color: Color(0xFF40202D),
                                          ),
                                        ),
                                        const SizedBox(height: 3),
                                        const Text(
                                          'Profilinde ve mağaza listelerinde görünür.',
                                          style: TextStyle(
                                            fontSize: 10,
                                            color: Color(0xFF765160),
                                          ),
                                        ),
                                        TextButton.icon(
                                          onPressed: () async {
                                            try {
                                              final file = await ImagePicker()
                                                  .pickImage(
                                                    source: ImageSource.gallery,
                                                    imageQuality: 85,
                                                    maxWidth: 1200,
                                                  );
                                              if (file == null ||
                                                  !context.mounted) {
                                                return;
                                              }
                                              final url = await ImageStorage.upload(
                                                file: file,
                                                path:
                                                    'businesses/${widget.businessId}/logo.jpg',
                                              );
                                              if (context.mounted) {
                                                setDialogState(
                                                  () => logo.text = url,
                                                );
                                              }
                                            } catch (error) {
                                              if (mounted) {
                                                ScaffoldMessenger.of(
                                                  this.context,
                                                ).showSnackBar(
                                                  const SnackBar(
                                                    content: Text(
                                                      'Logo yüklenemedi. Lütfen tekrar dene.',
                                                    ),
                                                  ),
                                                );
                                              }
                                            }
                                          },
                                          icon: const Icon(
                                            Icons.add_photo_alternate_outlined,
                                            size: 17,
                                          ),
                                          label: const Text('Logo yükle'),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          section(
                            'Mağaza vitrini',
                            'Kapak fotoğrafın müşterinin ilk izlenimini oluşturur.',
                            Icons.photo_library_outlined,
                            [
                              Container(
                                width: double.infinity,
                                height: 150,
                                clipBehavior: Clip.antiAlias,
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFFEAF0),
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: cover.text.trim().isEmpty
                                    ? const Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          Icon(
                                            Icons.add_photo_alternate_outlined,
                                            color: Color(0xFFB62651),
                                            size: 34,
                                          ),
                                          SizedBox(height: 7),
                                          Text(
                                            'Henüz kapak görseli eklenmedi',
                                            style: TextStyle(
                                              color: Color(0xFF765160),
                                              fontSize: 11,
                                            ),
                                          ),
                                        ],
                                      )
                                    : Image.network(
                                        cover.text.trim(),
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, __, ___) =>
                                            const Center(
                                              child: Text(
                                                'Kapak görseli yüklenemedi',
                                              ),
                                            ),
                                      ),
                              ),
                              const SizedBox(height: 9),
                              Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      onPressed: () async {
                                        try {
                                          final file = await ImagePicker()
                                              .pickImage(
                                                source: ImageSource.gallery,
                                                imageQuality: 85,
                                                maxWidth: 1800,
                                              );
                                          if (file == null ||
                                              !context.mounted) {
                                            return;
                                          }
                                          final url = await ImageStorage.upload(
                                            file: file,
                                            path:
                                                'businesses/${widget.businessId}/cover.jpg',
                                          );
                                          if (context.mounted) {
                                            setDialogState(
                                              () => cover.text = url,
                                            );
                                          }
                                        } catch (error) {
                                          if (mounted) {
                                            ScaffoldMessenger.of(this.context)
                                                .showSnackBar(
                                                  const SnackBar(
                                                    content: Text(
                                                      'Kapak görseli yüklenemedi. Lütfen tekrar dene.',
                                                    ),
                                                  ),
                                                );
                                          }
                                        }
                                      },
                                      icon: const Icon(
                                        Icons.upload_rounded,
                                        size: 17,
                                      ),
                                      label: const Text('Görsel yükle'),
                                    ),
                                  ),
                                  if (cover.text.trim().isNotEmpty) ...[
                                    const SizedBox(width: 8),
                                    IconButton.filledTonal(
                                      tooltip: 'Kapak görselini kaldır',
                                      onPressed: () =>
                                          setDialogState(cover.clear),
                                      icon: const Icon(
                                        Icons.delete_outline_rounded,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ],
                          ),
                          section(
                            'İletişim ve adres',
                            'Sipariş gerektiğinde müşterilerin sana ulaşabilsin.',
                            Icons.contact_phone_outlined,
                            [
                              TextField(
                                controller: phone,
                                keyboardType: TextInputType.phone,
                                decoration: const InputDecoration(
                                  labelText: 'Telefon numarası',
                                  prefixIcon: Icon(Icons.phone_outlined),
                                ),
                              ),
                              const SizedBox(height: 11),
                              TextField(
                                controller: address,
                                maxLines: 2,
                                decoration: const InputDecoration(
                                  labelText: 'İşletme adresi',
                                  prefixIcon: Icon(Icons.location_on_outlined),
                                  alignLabelWithHint: true,
                                ),
                              ),
                              const SizedBox(height: 12),
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFFEAF0),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.pin_drop_rounded,
                                      color: Color(0xFFB62651),
                                      size: 22,
                                    ),
                                    const SizedBox(width: 9),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          const Text(
                                            'Teslimat merkezi',
                                            style: TextStyle(
                                              fontWeight: FontWeight.w800,
                                              color: Color(0xFF40202D),
                                              fontSize: 12,
                                            ),
                                          ),
                                          Text(
                                            deliveryLatitude == null ||
                                                    deliveryLongitude == null
                                                ? 'Haritadan konum seçilmedi'
                                                : 'Konum kaydedildi · ${deliveryLatitude!.toStringAsFixed(4)}, ${deliveryLongitude!.toStringAsFixed(4)}',
                                            style: const TextStyle(
                                              fontSize: 10,
                                              color: Color(0xFF765160),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    IconButton(
                                      onPressed: () async {
                                        final point =
                                            await MapLocationPicker.pick(
                                              context,
                                              latitude: deliveryLatitude,
                                              longitude: deliveryLongitude,
                                            );
                                        if (point != null && context.mounted) {
                                          setDialogState(() {
                                            deliveryLatitude = point.latitude;
                                            deliveryLongitude = point.longitude;
                                          });
                                        }
                                      },
                                      icon: const Icon(
                                        Icons.map_outlined,
                                        color: Color(0xFFB62651),
                                      ),
                                      tooltip: 'Haritada seç',
                                    ),
                                  ],
                                ),
                              ),
                              if (deliveryLatitude == null)
                                const Padding(
                                  padding: EdgeInsets.only(top: 7),
                                  child: Text(
                                    'Adrese teslim için işletmenin harita konumu zorunludur.',
                                    style: TextStyle(
                                      color: Color(0xFFB62651),
                                      fontSize: 10,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          section(
                            'Sipariş ve teslimat',
                            'Siparişlerin hazırlanma ve teslimat tercihlerini belirle.',
                            Icons.delivery_dining_rounded,
                            [
                              Material(
                                color: const Color(0xFFFFEAF0),
                                clipBehavior: Clip.antiAlias,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: SwitchListTile(
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 13,
                                    vertical: 3,
                                  ),
                                  activeThumbColor: const Color(0xFFB62651),
                                  secondary: const Icon(
                                    Icons.delivery_dining_rounded,
                                    color: Color(0xFFB62651),
                                  ),
                                  title: const Text(
                                    'Adrese teslim siparişi al',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 13,
                                    ),
                                  ),
                                  subtitle: const Text(
                                    'Gel-al şu anda kapalıdır.',
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: Color(0xFF765160),
                                    ),
                                  ),
                                  value: delivery,
                                  onChanged: (v) =>
                                      setDialogState(() => delivery = v),
                                ),
                              ),
                              const SizedBox(height: 12),
                              Column(
                                children: [
                                  TextFormField(
                                    controller: minimum,
                                    validator: _amountError,
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                          decimal: true,
                                        ),
                                    decoration: const InputDecoration(
                                      labelText: 'Minimum sepet',
                                      suffixText: '₺',
                                      prefixIcon: Icon(
                                        Icons.shopping_basket_outlined,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                  TextFormField(
                                    controller: prep,
                                    keyboardType: TextInputType.number,
                                    validator: (text) {
                                      final duration = int.tryParse(
                                        (text ?? '').trim(),
                                      );
                                      return duration != null &&
                                              duration >= 0 &&
                                              duration <= 360
                                          ? null
                                          : '0–360 dakika arasında olmalı.';
                                    },
                                    decoration: const InputDecoration(
                                      labelText: 'Hazırlık süresi',
                                      suffixText: 'dk',
                                      prefixIcon: Icon(Icons.schedule_rounded),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              const Text(
                                'Mahalle, kilometre sınırı, teslimat ücreti ve tahmini teslimat süresini “Ayarlar > Teslimat bölgeleri” bölümünden yönetebilirsin.',
                                style: TextStyle(
                                  fontSize: 10,
                                  height: 1.4,
                                  color: Color(0xFF765160),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 15),
                      decoration: const BoxDecoration(
                        color: Color(0xFFFFFFFF),
                        border: Border(
                          top: BorderSide(color: Color(0xFFF2D5DE)),
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => Navigator.pop(d, false),
                              child: const Text('Vazgeç'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            flex: 2,
                            child: FilledButton.icon(
                              onPressed: () {
                                if (!editor.currentState!.validate()) return;
                                if (delivery &&
                                    (deliveryLatitude == null ||
                                        deliveryLongitude == null)) {
                                  FocusScope.of(context).unfocus();
                                  showDialog<void>(
                                    context: context,
                                    builder: (dialog) => AlertDialog(
                                      scrollable: true,
                                      title: const DialogHeading(
                                        Icons.location_on_outlined,
                                        Text('Teslimat merkezi gerekli'),
                                      ),
                                      content: const Text(
                                        'Adrese teslimatı açmak için önce mağazanı haritada işaretle.',
                                      ),
                                      actions: [
                                        TextButton(
                                          onPressed: () =>
                                              Navigator.pop(dialog),
                                          child: const Text('Tamam'),
                                        ),
                                      ],
                                    ),
                                  );
                                  return;
                                }
                                Navigator.pop(d, true);
                              },
                              icon: const Icon(Icons.check_rounded),
                              label: const Text('Kaydet'),
                              style: FilledButton.styleFrom(
                                minimumSize: const Size.fromHeight(48),
                                backgroundColor: const Color(0xFFB62651),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    if (saved == true) {
      final min = double.tryParse(minimum.text.trim().replaceAll(',', '.'));
      final prepValue = int.tryParse(prep.text.trim());
      if (businessName.text.trim().isEmpty ||
          min == null ||
          min < 0 ||
          prepValue == null ||
          prepValue < 0 ||
          prepValue > 360 ||
          (delivery &&
              (deliveryLatitude == null || deliveryLongitude == null))) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Ayar değerlerini kontrol et.')),
          );
        }
      } else {
        try {
          await Backend.client
              .from('businesses')
              .update({
                'name': businessName.text.trim(),
                'description': description.text.trim().isEmpty
                    ? null
                    : description.text.trim(),
                'logo_url': logo.text.trim().isEmpty ? null : logo.text.trim(),
                'cover_url': cover.text.trim().isEmpty
                    ? null
                    : cover.text.trim(),
                'phone': phone.text.trim().isEmpty ? null : phone.text.trim(),
                'address': address.text.trim().isEmpty
                    ? null
                    : address.text.trim(),
                'pickup_enabled': false,
                'delivery_enabled': delivery,
                'delivery_latitude': deliveryLatitude,
                'delivery_longitude': deliveryLongitude,
                'minimum_order': min,
                'estimated_prep_minutes': prepValue,
              })
              .eq('id', widget.businessId);

          _reload();
        } catch (e) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'Ayarlar kaydedilemedi. Bilgileri kontrol edip tekrar dene.',
                ),
              ),
            );
          }
        }
      }
    }
    businessName.dispose();
    description.dispose();
    logo.dispose();
    cover.dispose();
    phone.dispose();
    address.dispose();
    minimum.dispose();
    prep.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      titleSpacing: 18,
      title: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(11),
              color: const Color(0xFFB62651),
            ),
            child: const Icon(
              Icons.bakery_dining_rounded,
              color: Color(0xFFFFEAF0),
              size: 23,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Tatlı Krizim',
                  style: TextStyle(
                    color: Color(0xFFB62651),
                    fontWeight: FontWeight.w900,
                    fontSize: 17,
                  ),
                ),
                Text(
                  widget.businessName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF40202D),
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      actions: [
        IconButton(
          tooltip: 'Çıkış yap',
          onPressed: _signOut,
          icon: const Icon(Icons.logout_rounded),
        ),
        if (widget.isOwner)
          IconButton(
            icon: const Icon(Icons.tune_rounded),
            tooltip: 'Ayarlar',
            onPressed: () async {
              try {
                final data = await _future;
                if (mounted) await _settings(data);
              } catch (_) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Ayarlar yüklenemedi.')),
                  );
                }
              }
            },
          ),
        const SizedBox(width: 6),
      ],
    ),
    body: FutureBuilder<_DashboardData>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: Color(0xFFB62651)),
          );
        }
        if (snapshot.hasError) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.cloud_off_rounded,
                  color: Color(0xFFB62651),
                  size: 42,
                ),
                const SizedBox(height: 12),
                const Text(
                  'İşletme paneli yüklenemedi.',
                  style: TextStyle(color: Color(0xFF40202D)),
                ),
                TextButton(
                  onPressed: _reload,
                  child: const Text('Yeniden dene'),
                ),
              ],
            ),
          );
        }
        final data = snapshot.data!;
        final pending = data.orders
            .where((o) => o['status'] == 'pending')
            .length;
        final listedOrders = _pendingOnly
            ? data.orders.where((o) => o['status'] == 'pending')
            : data.orders;
        final completed = data.orders
            .where((o) => o['status'] == 'completed')
            .toList();
        final revenue = completed.fold<double>(
          0,
          (sum, o) => sum + (o['total'] as num).toDouble(),
        );
        return RefreshIndicator(
          color: const Color(0xFFB62651),
          backgroundColor: const Color(0xFFFFFFFF),
          onRefresh: () async {
            _reload();
            await _future.then<void>((_) {}, onError: (Object _) {});
          },
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: [
              if (_selectedTab == 0) ...[
                _buildWelcome(data, pending, revenue),
                if (widget.isOwner) ...[
                  const SizedBox(height: 14),
                  StampCashierLink(
                    businessId: widget.businessId,
                    businessName: widget.businessName,
                  ),
                ],
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: _MetricCard(
                        icon: Icons.receipt_long_rounded,
                        label: 'Toplam sipariş',
                        value: data.orders.length.toString(),
                        foot: '$pending yeni sipariş',
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _MetricCard(
                        icon: Icons.star_rounded,
                        label: 'Ortalama puan',
                        value: data.reviews.isEmpty
                            ? '—'
                            : (data.reviews.fold<int>(
                                        0,
                                        (s, r) => s + (r['rating'] as int),
                                      ) /
                                      data.reviews.length)
                                  .toStringAsFixed(1),
                        foot: '${data.reviews.length} değerlendirme',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 22),
                _SectionTitle(
                  title: 'Son siparişler',
                  action: 'Tümünü gör',
                  onAction: () => setState(() => _selectedTab = 1),
                ),
                if (data.orders.isEmpty)
                  const _EmptyPanel(
                    'Henüz sipariş gelmedi. Yeni siparişlerin burada görünecek.',
                  )
                else
                  ...data.orders
                      .take(3)
                      .map(
                        (o) => _OrderCard(
                          order: o,
                          busy: _busy,
                          onStatus: (s) => _setStatus(o, s),
                        ),
                      ),
                if (widget.isOwner) ...[
                  const SizedBox(height: 18),
                  const _SectionTitle(title: 'Mağaza performansı'),
                  _SalesSummaryCard(
                    revenue: revenue,
                    completedCount: completed.length,
                  ),
                  const SizedBox(height: 18),
                  _SectionTitle(
                    title: 'Müşteri değerlendirmeleri',
                    action: 'Tümünü gör',
                    onAction: () => Navigator.of(context)
                        .push(
                          MaterialPageRoute(
                            builder: (_) => BusinessReviewsPage(
                              businessId: widget.businessId,
                              forOwner: true,
                            ),
                          ),
                        )
                        .then((_) => _reload()),
                  ),
                  _BusinessRatingCard(
                    reviews: data.reviews,
                    onTap: () => Navigator.of(context)
                        .push(
                          MaterialPageRoute(
                            builder: (_) => BusinessReviewsPage(
                              businessId: widget.businessId,
                              forOwner: true,
                            ),
                          ),
                        )
                        .then((_) => _reload()),
                  ),
                  const SizedBox(height: 18),
                  _SectionTitle(
                    title: 'Menünden öne çıkanlar',
                    action: 'Ürünlere git',
                    onAction: () => setState(() => _selectedTab = 2),
                  ),
                  if (data.products.isEmpty)
                    const _EmptyPanel(
                      'Menüne ilk ürününü ekleyerek mağazanı hazırla.',
                    )
                  else
                    _ProductGrid(
                      products: data.products.take(4).toList(),
                      onEdit: (p) => _editProduct(product: p),
                      onDelete: _deleteProduct,
                      onOptions: (p) => _openProductOptions(p),
                    ),
                ],
              ],
              if (_selectedTab == 1) ...[
                const _SectionTitle(title: 'Sipariş yönetimi'),
                Wrap(
                  spacing: 10,
                  children: [
                    ChoiceChip(
                      label: Text('Tümü (${data.orders.length})'),
                      selected: !_pendingOnly,
                      onSelected: (_) => setState(() => _pendingOnly = false),
                    ),
                    ChoiceChip(
                      label: Text('Beklemede ($pending)'),
                      selected: _pendingOnly,
                      onSelected: (_) => setState(() => _pendingOnly = true),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (data.orders.isEmpty)
                  const _EmptyPanel(
                    'Henüz sipariş yok. Sipariş geldiğinde buradan yönetebilirsin.',
                  )
                else if (listedOrders.isEmpty)
                  const _EmptyPanel('Onay bekleyen sipariş yok.')
                else
                  ...listedOrders.map(
                    (o) => _OrderCard(
                      order: o,
                      busy: _busy,
                      onStatus: (s) => _setStatus(o, s),
                    ),
                  ),
              ],
              if (_selectedTab == 2 && widget.isOwner) ...[
                _SectionTitle(
                  title: 'Ürünlerin',
                  action: '+ Ürün ekle',
                  onAction: _editProduct,
                ),
                _ManagementTile(
                  icon: Icons.dashboard_customize_rounded,
                  title: 'Mağaza vitrini ve kategoriler',
                  subtitle: 'Öne çıkanlar, 2 kişilik ve 3-4 kişilik menü bölümlerini yönet',
                  action: () => Navigator.of(context)
                      .push(
                        MaterialPageRoute(
                          builder: (_) => BusinessCategoriesManagementPage(
                            businessId: widget.businessId,
                          ),
                        ),
                      )
                      .then((_) => _reload()),
                ),
                const SizedBox(height: 8),
                if (data.products.isEmpty)
                  const _EmptyPanel(
                    'Menüne ilk ürününü ekle. Ürün fotoğrafı ekleyerek vitrini güzelleştirebilirsin.',
                  )
                else
                  _ProductGrid(
                    products: data.products,
                    onEdit: (p) => _editProduct(product: p),
                    onDelete: _deleteProduct,
                    onOptions: (p) => _openProductOptions(p),
                  ),
              ],
              if (_selectedTab == 3 && widget.isOwner) ...[
                const _SectionTitle(title: 'Ayarlar'),
                _ManagementTile(
                  icon: Icons.loyalty_outlined,
                  title: 'Sadakat kartı',
                  subtitle: 'Damga hedefi, ödül ve kasa işlemleri',
                  action: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => MerchantStampsPage(
                        businessId: widget.businessId,
                        businessName: widget.businessName,
                      ),
                    ),
                  ),
                ),
                _ManagementTile(
                  icon: Icons.privacy_tip_outlined,
                  title: 'Gizlilik ve hesap silme',
                  subtitle: 'Veri kullanımı ve hesap silme talebi',
                  action: () => openPrivacyPage(context),
                ),
                _ManagementTile(
                  icon: Icons.storefront_rounded,
                  title: 'İşletme bilgileri',
                  subtitle:
                      'Mağaza adı, görseller, iletişim ve teslimat noktası',
                  action: () => _settings(data),
                ),
                const SizedBox(height: 18),
                _SectionTitle(
                  title: 'Teslimat bölgeleri',
                  action: '+ Bölge ekle',
                  onAction: _addZone,
                ),
                if (data.zones.isEmpty)
                  const _EmptyPanel('Adrese teslim için bölge ekle.')
                else
                  ...data.zones.map(
                    (z) => _DeliveryZoneCard(
                      zone: z,
                      onEdit: () => _addZone(Map<String, dynamic>.from(z)),
                      onToggle: (enabled) => _setActive(
                        'delivery_zones',
                        z['id'] as String,
                        enabled,
                      ),
                    ),
                  ),
                const SizedBox(height: 18),
                _SectionTitle(
                  title: 'Kampanyalar',
                  action: '+ Kupon oluştur',
                  onAction: () => _addCoupon(),
                ),
                if (data.coupons.isEmpty)
                  const _EmptyPanel('Henüz kampanya veya kupon oluşturmadın.')
                else
                  ...data.coupons.map((coupon) {
                    final percentage = coupon['discount_type'] == 'percentage';
                    final amount = (coupon['discount_value'] as num).toDouble();
                    final minimum = (coupon['minimum_order'] as num? ?? 0)
                        .toDouble();
                    final usageCount = (coupon['usage_count'] as num? ?? 0)
                        .toInt();
                    final usageLimit = coupon['usage_limit'] as int?;
                    final start = DateTime.tryParse(
                      coupon['starts_at']?.toString() ?? '',
                    )?.toLocal();
                    final end = DateTime.tryParse(
                      coupon['ends_at']?.toString() ?? '',
                    )?.toLocal();
                    final active = coupon['is_active'] as bool? ?? false;
                    final period = start == null && end == null
                        ? 'Süresiz'
                        : '${start == null ? 'Başlangıç yok' : '${start.day}.${start.month}.${start.year}'} – ${end == null ? 'Bitiş yok' : '${end.day}.${end.month}.${end.year}'}';
                    return Container(
                      margin: const EdgeInsets.only(top: 10),
                      padding: const EdgeInsets.all(15),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: const Color(0xFFF2D5DE)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF1E6D5),
                                  borderRadius: BorderRadius.circular(13),
                                ),
                                child: const Icon(
                                  Icons.confirmation_number_rounded,
                                  color: Color(0xFFB62651),
                                ),
                              ),
                              const SizedBox(width: 11),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      coupon['code'] as String,
                                      style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w900,
                                        color: Color(0xFF40202D),
                                      ),
                                    ),
                                    Text(
                                      percentage
                                          ? '%${amount.toStringAsFixed(0)} indirim'
                                          : '${formatLira(amount)} indirim',
                                      style: const TextStyle(
                                        color: Color(0xFFB62651),
                                        fontSize: 13,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                tooltip: 'Kuponu düzenle',
                                onPressed: () => _addCoupon(coupon: coupon),
                                icon: const Icon(Icons.edit_outlined),
                              ),
                              Switch(
                                value: active,
                                activeThumbColor: const Color(0xFFB62651),
                                onChanged: (value) => _setActive(
                                  'coupons',
                                  coupon['id'] as String,
                                  value,
                                ),
                              ),
                            ],
                          ),
                          const Divider(height: 18),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              _InfoChip(
                                icon: Icons.shopping_basket_outlined,
                                label: minimum > 0
                                    ? 'Min. sepet ${formatLira(minimum)}'
                                    : 'Alt limit yok',
                              ),
                              _InfoChip(
                                icon: Icons.people_alt_outlined,
                                label: usageLimit == null
                                    ? '$usageCount kullanım · sınırsız'
                                    : '$usageCount / $usageLimit kullanım',
                              ),
                              _InfoChip(
                                icon: Icons.calendar_month_outlined,
                                label: period,
                              ),
                              _InfoChip(
                                icon: active
                                    ? Icons.check_circle_outline
                                    : Icons.pause_circle_outline,
                                label: active ? 'Yayında' : 'Pasif',
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  }),
                const SizedBox(height: 18),
                _ManagementTile(
                  icon: Icons.star_rounded,
                  title: 'Değerlendirmeler',
                  subtitle: 'Müşteri yorumlarını görüntüle',
                  action: () => Navigator.of(context)
                      .push(
                        MaterialPageRoute(
                          builder: (_) => BusinessReviewsPage(
                            businessId: widget.businessId,
                            forOwner: true,
                          ),
                        ),
                      )
                      .then((_) => _reload()),
                ),
              ],
            ],
          ),
        );
      },
    ),
    bottomNavigationBar: widget.isOwner
        ? NavigationBar(
            selectedIndex: _selectedTab,
            onDestinationSelected: (index) =>
                setState(() => _selectedTab = index),
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.home_outlined),
                selectedIcon: Icon(Icons.home_rounded),
                label: 'Ana Sayfa',
              ),
              NavigationDestination(
                icon: Icon(Icons.receipt_long_outlined),
                selectedIcon: Icon(Icons.receipt_long_rounded),
                label: 'Siparişler',
              ),
              NavigationDestination(
                icon: Icon(Icons.grid_view_rounded),
                selectedIcon: Icon(Icons.grid_view_rounded),
                label: 'Ürünler',
              ),
              NavigationDestination(
                icon: Icon(Icons.more_horiz_rounded),
                selectedIcon: Icon(Icons.more_horiz_rounded),
                label: 'Ayarlar',
              ),
            ],
          )
        : null,
  );

  Widget _buildWelcome(_DashboardData data, int pending, double revenue) {
    final logo = data.business['logo_url'] as String?;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(23),
        border: Border.all(color: const Color(0xFFB62651), width: 1.1),
        gradient: const LinearGradient(
          colors: [Color(0xFFFFEAF0), Color(0xFFFFFFFF), Color(0xFFFFEAF0)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1A21140F),
            blurRadius: 22,
            offset: Offset(0, 9),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: SizedBox(
                  width: 58,
                  height: 58,
                  child: logo == null || logo.isEmpty
                      ? const ColoredBox(
                          color: Color(0xFFF2D5DE),
                          child: Icon(
                            Icons.storefront_rounded,
                            color: Color(0xFFB62651),
                            size: 30,
                          ),
                        )
                      : Image.network(
                          logo,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => const ColoredBox(
                            color: Color(0xFFF2D5DE),
                            child: Icon(
                              Icons.storefront_rounded,
                              color: Color(0xFFB62651),
                              size: 30,
                            ),
                          ),
                        ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.businessName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFF40202D),
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 3),
                    const Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Icon(
                          Icons.verified_rounded,
                          color: Color(0xFFB62651),
                          size: 14,
                        ),
                        SizedBox(width: 4),
                        Text(
                          'İşletme paneli',
                          style: TextStyle(
                            color: Color(0xFF765160),
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (pending > 0)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFB62651),
                    borderRadius: BorderRadius.circular(30),
                  ),
                  child: Text(
                    '$pending yeni',
                    style: const TextStyle(
                      color: Color(0xFFFFEAF0),
                      fontWeight: FontWeight.w900,
                      fontSize: 11,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 20),
          const Text(
            'TOPLAM SATIŞ TUTARI',
            style: TextStyle(
              color: Color(0xFF765160),
              fontSize: 10,
              letterSpacing: 1.1,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            formatLira(revenue),
            style: const TextStyle(
              color: Color(0xFFB62651),
              fontSize: 29,
              fontWeight: FontWeight.w900,
              letterSpacing: -.8,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const Icon(
                Icons.inventory_2_outlined,
                color: Color(0xFFB62651),
                size: 16,
              ),
              const SizedBox(width: 6),
              Text(
                '${data.products.length} ürün',
                style: const TextStyle(color: Color(0xFF40202D), fontSize: 12),
              ),
              const SizedBox(width: 16),
              const Icon(
                Icons.shopping_bag_outlined,
                color: Color(0xFFB62651),
                size: 16,
              ),
              const SizedBox(width: 6),
              Text(
                '${data.orders.length} sipariş',
                style: const TextStyle(color: Color(0xFF40202D), fontSize: 12),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _openProductOptions(Map<String, dynamic> product) {
    Navigator.of(context)
        .push(
          MaterialPageRoute(
            builder: (_) => ProductOptionsManagementPage(
              businessId: widget.businessId,
              productId: product['id'] as String,
              productName: product['name'] as String,
            ),
          ),
        )
        .then((_) => _reload());
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, this.action, this.onAction});
  final String title;
  final String? action;
  final VoidCallback? onAction;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 11),
    child: Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              color: Color(0xFF40202D),
              fontSize: 17,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
        if (action != null)
          TextButton(
            onPressed: onAction,
            style: TextButton.styleFrom(
              foregroundColor: const Color(0xFFB62651),
              padding: const EdgeInsets.symmetric(horizontal: 8),
            ),
            child: Text(
              action!,
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
            ),
          ),
      ],
    ),
  );
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.foot,
  });
  final IconData icon;
  final String label, value, foot;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(15),
    decoration: BoxDecoration(
      color: const Color(0xFFFFFFFF),
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: const Color(0xFFF2D5DE)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: const Color(0xFFB62651), size: 22),
        const SizedBox(height: 12),
        Text(
          value,
          style: const TextStyle(
            color: Color(0xFF40202D),
            fontSize: 25,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(
            color: Color(0xFF40202D),
            fontWeight: FontWeight.w700,
            fontSize: 12,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          foot,
          style: const TextStyle(color: Color(0xFF765160), fontSize: 10),
        ),
      ],
    ),
  );
}

class _SalesSummaryCard extends StatelessWidget {
  const _SalesSummaryCard({
    required this.revenue,
    required this.completedCount,
  });
  final double revenue;
  final int completedCount;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: const Color(0xFFFFFFFF),
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: const Color(0xFFB62651)),
    ),
    child: Row(
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: const Color(0xFFF2D5DE),
            borderRadius: BorderRadius.circular(14),
          ),
          child: const Icon(
            Icons.trending_up_rounded,
            color: Color(0xFFB62651),
            size: 25,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                formatLira(revenue),
                style: const TextStyle(
                  color: Color(0xFFB62651),
                  fontSize: 21,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const Text(
                'Tamamlanan siparişlerin toplamı',
                style: TextStyle(color: Color(0xFF765160), fontSize: 11),
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            color: const Color(0xFFF2D5DE),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            '$completedCount tamamlandı',
            style: const TextStyle(
              color: Color(0xFFB62651),
              fontSize: 10,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    ),
  );
}

class _ManagementTile extends StatelessWidget {
  const _ManagementTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.action,
  });
  final IconData icon;
  final String title, subtitle;
  final VoidCallback action;
  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 8),
    child: ListTile(
      onTap: action,
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: const Color(0xFFF2D5DE),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, color: const Color(0xFFB62651)),
      ),
      title: Text(
        title,
        style: const TextStyle(
          color: Color(0xFF40202D),
          fontWeight: FontWeight.w800,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: const TextStyle(color: Color(0xFF765160), fontSize: 11),
      ),
      trailing: const Icon(
        Icons.chevron_right_rounded,
        color: Color(0xFF765160),
      ),
    ),
  );
}

class _EditorSectionTitle extends StatelessWidget {
  const _EditorSectionTitle({
    required this.number,
    required this.title,
    required this.subtitle,
  });

  final String number;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Container(
        width: 32,
        height: 32,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: const Color(0xFFFFE4EB),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          number,
          style: const TextStyle(
            color: Color(0xFFB62651),
            fontWeight: FontWeight.w900,
            fontSize: 11,
          ),
        ),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                color: Color(0xFF40202D),
                fontWeight: FontWeight.w900,
                fontSize: 15,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: const TextStyle(color: Color(0xFF765160), fontSize: 11),
            ),
          ],
        ),
      ),
    ],
  );
}

class _ProductGrid extends StatelessWidget {
  const _ProductGrid({
    required this.products,
    required this.onEdit,
    required this.onDelete,
    required this.onOptions,
  });

  final List<Map<String, dynamic>> products;
  final ValueChanged<Map<String, dynamic>> onEdit, onDelete, onOptions;

  @override
  Widget build(BuildContext context) => GridView.builder(
    shrinkWrap: true,
    physics: const NeverScrollableScrollPhysics(),
    itemCount: products.length,
    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
      crossAxisCount:
          MediaQuery.sizeOf(context).width <
              MediaQuery.textScalerOf(context).scale(360)
          ? 1
          : 2,
      crossAxisSpacing: 12,
      mainAxisSpacing: 12,
      mainAxisExtent: 134 + MediaQuery.textScalerOf(context).scale(128),
    ),
    itemBuilder: (context, index) {
      final product = products[index];
      final image = product['image_url'] as String?;
      final available = product['is_available'] as bool? ?? false;
      return Container(
        decoration: BoxDecoration(
          color: const Color(0xFFFFFFFF),
          borderRadius: BorderRadius.circular(19),
          border: Border.all(color: const Color(0xFFF2D5DE)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x1464263F),
              blurRadius: 12,
              offset: Offset(0, 4),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: 100,
              width: double.infinity,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  image == null || image.isEmpty
                      ? DessertArt(product['name'] as String)
                      : Image.network(
                          image,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) =>
                              DessertArt(product['name'] as String),
                        ),
                  Positioned(
                    top: 6,
                    right: 6,
                    child: Material(
                      color: const Color(0x99000000),
                      borderRadius: BorderRadius.circular(30),
                      child: PopupMenuButton<String>(
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(minWidth: 176),
                        icon: const Icon(
                          Icons.more_horiz_rounded,
                          color: Colors.white,
                          size: 21,
                        ),
                        onSelected: (value) {
                          if (value == 'edit') onEdit(product);
                          if (value == 'options') onOptions(product);
                          if (value == 'delete') onDelete(product);
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(
                            value: 'edit',
                            child: Text('Ürünü düzenle'),
                          ),
                          PopupMenuItem(
                            value: 'options',
                            child: Text('Ekstra ve seçenekler'),
                          ),
                          PopupMenuItem(
                            value: 'delete',
                            child: Text('Menüden kaldır'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 9, 10, 7),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      product['name'] as String? ?? 'Ürün',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFF40202D),
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                        height: 1.15,
                      ),
                    ),
                    const Spacer(),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            formatLira(product['price'] as num),
                            maxLines: 1,
                            style: const TextStyle(
                              color: Color(0xFFB62651),
                              fontWeight: FontWeight.w900,
                              fontSize: 14,
                            ),
                          ),
                        ),
                        Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(
                            color: available
                                ? const Color(0xFF64263F)
                                : const Color(0xFF765160),
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          available ? 'Satışta' : 'Kapalı',
                          style: const TextStyle(
                            color: Color(0xFF765160),
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Row(
                      children: [
                        Expanded(
                          child: _ProductActionButton(
                            icon: Icons.edit_outlined,
                            label: 'Düzenle',
                            onTap: () => onEdit(product),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: _ProductActionButton(
                            icon: Icons.tune_rounded,
                            label: 'Seçenek',
                            onTap: () => onOptions(product),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    },
  );
}

class _ProductActionButton extends StatelessWidget {
  const _ProductActionButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: const Color(0xFFFFF0F4),
    borderRadius: BorderRadius.circular(9),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(9),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 4),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 13, color: const Color(0xFFB62651)),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Color(0xFF64263F),
                  fontSize: 9,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _DashboardData {
  const _DashboardData({
    required this.business,
    required this.orders,
    this.products = const [],
    this.zones = const [],
    this.reviews = const [],
    this.coupons = const [],
  });
  final Map<String, dynamic> business;
  final List<Map<String, dynamic>> orders;
  final List<Map<String, dynamic>> products;
  final List<Map<String, dynamic>> zones;
  final List<Map<String, dynamic>> reviews;
  final List<Map<String, dynamic>> coupons;
}

class _EmptyPanel extends StatelessWidget {
  const _EmptyPanel(this.message);
  final String message;
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Text(message, style: const TextStyle(color: Color(0xFF765160))),
    ),
  );
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({
    required this.order,
    required this.busy,
    required this.onStatus,
  });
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

  Color _statusColor(String status) => switch (status) {
    'pending' => const Color(0xFFB62651),
    'accepted' || 'preparing' => const Color(0xFF64263F),
    'ready_for_pickup' ||
    'out_for_delivery' ||
    'completed' => const Color(0xFF64263F),
    'cancelled' || 'rejected' => const Color(0xFFE46D5D),
    _ => const Color(0xFF765160),
  };

  void _showDeliveryLocation(BuildContext context) {
    final latitude = (order['delivery_latitude'] as num).toDouble();
    final longitude = (order['delivery_longitude'] as num).toDouble();
    final point = LatLng(latitude, longitude);
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        scrollable: true,
        title: const DialogHeading(Icons.map_outlined, Text('Teslimat konumu')),
        content: SizedBox(
          width: 520,
          height: 360,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: FlutterMap(
                    options: MapOptions(initialCenter: point, initialZoom: 16),
                    children: [
                      TileLayer(
                        urlTemplate:
                            'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                        userAgentPackageName: 'com.gazinizx.wafflecim',
                      ),
                      MarkerLayer(
                        markers: [
                          Marker(
                            point: point,
                            width: 44,
                            height: 52,
                            child: const Icon(
                              Icons.location_pin,
                              color: Color(0xFFB62651),
                              size: 44,
                            ),
                          ),
                        ],
                      ),
                      ExpandableAttributionLayer(
                        customButtonTooltipTextBuilder: (open) =>
                            open ? 'Kaynağı gizle' : 'Harita kaynağı',
                        expandedBuilder: (_) => const Text(
                          '© OpenStreetMap contributors',
                          style: TextStyle(fontSize: 11),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '${latitude.toStringAsFixed(6)}, ${longitude.toStringAsFixed(6)}',
                style: const TextStyle(fontSize: 12, color: Color(0xFF765160)),
              ),
            ],
          ),
        ),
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
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFFFF),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFF2D5DE)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: const Color(0xFFF2D5DE),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: const Icon(
                  Icons.receipt_long_rounded,
                  color: Color(0xFFB62651),
                  size: 22,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '#${order['order_number']}',
                      style: const TextStyle(
                        color: Color(0xFF40202D),
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Text(
                      order['customer_name_snapshot'] as String? ?? 'Müşteri',
                      style: const TextStyle(
                        color: Color(0xFF765160),
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: _statusColor(status).withValues(alpha: .15),
                  borderRadius: BorderRadius.circular(30),
                ),
                child: Text(
                  status == 'completed' &&
                          order['fulfillment_type'] == 'delivery'
                      ? 'Teslim edildi'
                      : _statusLabel(status),
                  style: TextStyle(
                    color: _statusColor(status),
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Divider(color: Color(0xFFF2D5DE), height: 1),
          ),
          ...items.map((item) {
            final options = _orderItemOptions(item);
            return Padding(
              padding: const EdgeInsets.only(bottom: 9),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${item['quantity']} × ',
                        style: const TextStyle(
                          color: Color(0xFFB62651),
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      Expanded(
                        child: Text(
                          item['product_name_snapshot'] as String? ?? 'Ürün',
                          style: const TextStyle(
                            color: Color(0xFF40202D),
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      if ((item['unit_price'] ??
                              item['unit_price_snapshot'] ??
                              item['price'])
                          is num)
                        Text(
                          formatLira(
                            (item['unit_price'] ??
                                    item['unit_price_snapshot'] ??
                                    item['price'])
                                as num,
                          ),
                          style: const TextStyle(
                            color: Color(0xFF64263F),
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                    ],
                  ),
                  if (options.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(left: 28, top: 4),
                      child: Wrap(
                        spacing: 5,
                        runSpacing: 5,
                        children: options
                            .map(
                              (option) => Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFFEAF0),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: const Color(0xFFF2D5DE),
                                  ),
                                ),
                                child: Text(
                                  option,
                                  style: const TextStyle(
                                    color: Color(0xFFB62651),
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            )
                            .toList(),
                      ),
                    )
                  else
                    const Padding(
                      padding: EdgeInsets.only(left: 28, top: 3),
                      child: Text(
                        'Ekstra seçenek yok',
                        style: TextStyle(
                          color: Color(0xFF765160),
                          fontSize: 10,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ),
                ],
              ),
            );
          }),
          if (order['customer_note'] != null &&
              (order['customer_note'] as String).isNotEmpty) ...[
            const SizedBox(height: 7),
            Text(
              'Not: ${order['customer_note']}',
              style: const TextStyle(color: Color(0xFFB62651), fontSize: 11),
            ),
          ],
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 6,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      order['fulfillment_type'] == 'delivery'
                          ? Icons.delivery_dining_rounded
                          : Icons.storefront_rounded,
                      color: const Color(0xFF765160),
                      size: 16,
                    ),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        order['fulfillment_type'] == 'delivery'
                            ? 'Adrese teslim'
                            : 'Gel-al',
                        style: const TextStyle(
                          color: Color(0xFF765160),
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
                Text(
                  formatLira(order['total'] as num),
                  style: const TextStyle(
                    color: Color(0xFFB62651),
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
          ),
          if (order['customer_phone_snapshot'] != null) ...[
            const SizedBox(height: 7),
            Text(
              'Telefon: ${order['customer_phone_snapshot']}',
              style: const TextStyle(color: Color(0xFF765160), fontSize: 11),
            ),
          ],
          if (order['fulfillment_type'] == 'delivery' &&
              status != 'completed') ...[
            if (order['delivery_address_snapshot'] != null)
              Padding(
                padding: const EdgeInsets.only(top: 7),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFEAF0),
                    borderRadius: BorderRadius.circular(13),
                    border: Border.all(color: const Color(0xFFF2D5DE)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(
                            Icons.location_on_rounded,
                            color: Color(0xFFB62651),
                            size: 17,
                          ),
                          SizedBox(width: 5),
                          Text(
                            'Teslimat adresi',
                            style: TextStyle(
                              color: Color(0xFF40202D),
                              fontSize: 11,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Text(
                        order['delivery_address_snapshot'].toString(),
                        style: const TextStyle(
                          color: Color(0xFF443448),
                          fontSize: 11,
                          height: 1.35,
                        ),
                      ),
                      if (order['delivery_latitude'] is num &&
                          order['delivery_longitude'] is num)
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                            onPressed: () => _showDeliveryLocation(context),
                            icon: const Icon(Icons.map_outlined, size: 17),
                            label: const Text('Haritada aç'),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
          ] else if (order['fulfillment_type'] == 'delivery' &&
              status == 'completed') ...[
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Row(
                children: [
                  Icon(
                    Icons.lock_outline_rounded,
                    size: 15,
                    color: Color(0xFF64263F),
                  ),
                  SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      'Teslim edildi · adres gizlendi',
                      style: TextStyle(
                        color: Color(0xFF64263F),
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (nextStatuses.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 7,
              runSpacing: 7,
              children: nextStatuses
                  .map(
                    (s) => FilledButton.tonal(
                      style: FilledButton.styleFrom(
                        backgroundColor: s == 'rejected' || s == 'cancelled'
                            ? const Color(0xFFFFE4EB)
                            : const Color(0xFFB62651),
                        foregroundColor: s == 'rejected' || s == 'cancelled'
                            ? const Color(0xFFA1163A)
                            : Colors.white,
                      ),
                      onPressed: busy
                          ? null
                          : () async {
                              if (s == 'rejected' || s == 'cancelled') {
                                final confirmed = await showDialog<bool>(
                                  context: context,
                                  builder: (dialog) => AlertDialog(
                                    scrollable: true,
                                    title: DialogHeading(
                                      Icons.cancel_outlined,
                                      Text(
                                        s == 'rejected'
                                            ? 'Sipariş reddedilsin mi?'
                                            : 'Sipariş iptal edilsin mi?',
                                      ),
                                      caution: true,
                                    ),
                                    content: Text(
                                      '#${order['order_number']} numaralı sipariş kapanacak. Bu işlem geri alınamaz.',
                                    ),
                                    actions: [
                                      TextButton(
                                        onPressed: () =>
                                            Navigator.pop(dialog, false),
                                        child: const Text('Vazgeç'),
                                      ),
                                      FilledButton(
                                        onPressed: () =>
                                            Navigator.pop(dialog, true),
                                        child: Text(
                                          s == 'rejected'
                                              ? 'Reddet'
                                              : 'İptal et',
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                                if (confirmed != true || !context.mounted) {
                                  return;
                                }
                              }
                              onStatus(s);
                            },
                      child: Text(
                        s == 'completed' &&
                                order['fulfillment_type'] == 'delivery'
                            ? 'Teslim edildi'
                            : _statusAction(s),
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ],
        ],
      ),
    );
  }
}

List<String> _orderItemOptions(Map<String, dynamic> item) {
  // Order creation stores the customer's option labels as an immutable item snapshot.
  // Accept the supported snapshot shapes so old orders without options remain readable.
  for (final key in const [
    'selected_options_snapshot',
    'options_snapshot',
    'selected_options',
    'option_labels',
    'customizations',
  ]) {
    final raw = item[key];
    if (raw == null) continue;
    dynamic value = raw;
    if (value is String) {
      try {
        value = jsonDecode(value);
      } catch (_) {
        if (value.trim().isNotEmpty) return [value.trim()];
        continue;
      }
    }
    if (value is List) {
      final labels = value
          .map((entry) {
            if (entry is String) return entry.trim();
            if (entry is Map) {
              final label = entry['label'] ?? entry['name'] ?? entry['title'];
              final price = entry['extra_price'] ?? entry['price'];
              if (label == null) return '';
              final amount = price is num ? price : num.tryParse('$price');
              return amount != null && amount > 0
                  ? '$label (+${formatLira(amount)})'
                  : '$label';
            }
            return '';
          })
          .where((label) => label.isNotEmpty)
          .toList();
      if (labels.isNotEmpty) return labels;
    } else if (value is Map) {
      final labels = value.entries
          .map((entry) => '${entry.key}: ${entry.value}')
          .toList();
      if (labels.isNotEmpty) return labels;
    }
  }
  return const [];
}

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
        : reviews.fold<int>(
                0,
                (sum, review) => sum + (review['rating'] as int),
              ) /
              reviews.length;
    return Card(
      color: const Color(0xFFFFEAF0),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
          child: Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: const Color(0xFFF2D5DE),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Icon(
                  Icons.star_rounded,
                  color: Color(0xFFB62651),
                  size: 34,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Müşteri değerlendirmeleri',
                      style: TextStyle(
                        color: Color(0xFF40202D),
                        fontWeight: FontWeight.w900,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Row(
                      children: [
                        ...List.generate(
                          5,
                          (i) => Icon(
                            i < avg.round()
                                ? Icons.star_rounded
                                : Icons.star_outline_rounded,
                            size: 17,
                            color: const Color(0xFFB62651),
                          ),
                        ),
                        const SizedBox(width: 7),
                        Text(
                          reviews.isEmpty
                              ? 'Puan bekleniyor'
                              : '${avg.toStringAsFixed(1)} / 5',
                          style: const TextStyle(
                            color: Color(0xFF40202D),
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${reviews.length} müşteri değerlendirmesi',
                      style: const TextStyle(
                        color: Color(0xFF765160),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Icon(
                Icons.chevron_right_rounded,
                color: Color(0xFF765160),
                size: 25,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DeliveryZoneCard extends StatelessWidget {
  const _DeliveryZoneCard({
    required this.zone,
    required this.onEdit,
    required this.onToggle,
  });

  final Map<String, dynamic> zone;
  final VoidCallback onEdit;
  final ValueChanged<bool> onToggle;

  @override
  Widget build(BuildContext context) {
    final active = zone['is_active'] == true;
    final neighborhoods = (zone['neighborhoods'] as List? ?? const [])
        .map((value) => value.toString())
        .toList();
    final city = zone['city']?.toString() ?? '';
    final district = zone['district']?.toString() ?? '';
    final radius = (zone['radius_km'] as num? ?? 0)
        .toStringAsFixed(1)
        .replaceFirst('.', ',');
    final eta = zone['estimated_delivery_minutes']?.toString() ?? '30';
    final fee = formatLira(zone['delivery_fee'] as num? ?? 0);
    final minimum = formatLira(zone['minimum_order'] as num? ?? 0);

    return Card(
      margin: const EdgeInsets.only(top: 12),
      clipBehavior: Clip.antiAlias,
      color: const Color(0xFFFFFFFF),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: const BorderSide(color: Color(0xFFF2D5DE)),
      ),
      child: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFFFFFFF), Color(0xFFFFF4F0)],
          ),
        ),
        padding: const EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFFB62651), Color(0xFFB62651)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: const Icon(
                    Icons.location_on_rounded,
                    color: Colors.white,
                    size: 23,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '$district, $city',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFF40202D),
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        neighborhoods.isEmpty
                            ? 'İlçenin tüm mahalleleri'
                            : neighborhoods.join(', '),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFF765160),
                          fontSize: 11,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Bölgeyi düzenle',
                  onPressed: onEdit,
                  visualDensity: VisualDensity.compact,
                  style: IconButton.styleFrom(
                    backgroundColor: const Color(0xFFFFE4EB),
                    foregroundColor: const Color(0xFFB62651),
                  ),
                  icon: const Icon(Icons.edit_rounded, size: 19),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 7,
              runSpacing: 7,
              children: [
                _ZoneInfoPill(icon: Icons.radar_rounded, label: '$radius km'),
                _ZoneInfoPill(icon: Icons.schedule_rounded, label: '$eta dk'),
                _ZoneInfoPill(
                  icon: Icons.delivery_dining_rounded,
                  label: '$fee teslimat',
                ),
                _ZoneInfoPill(
                  icon: Icons.shopping_bag_outlined,
                  label: 'En az $minimum',
                ),
              ],
            ),
            const SizedBox(height: 12),
            const Divider(height: 1, color: Color(0xFFF2D5DE)),
            const SizedBox(height: 7),
            Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: active
                        ? const Color(0xFF64263F)
                        : const Color(0xFFB48D99),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    active
                        ? 'Teslimat bölgesi aktif'
                        : 'Teslimat bölgesi pasif',
                    style: TextStyle(
                      color: active
                          ? const Color(0xFF64263F)
                          : const Color(0xFF765160),
                      fontWeight: FontWeight.w800,
                      fontSize: 12,
                    ),
                  ),
                ),
                Switch.adaptive(
                  value: active,
                  activeTrackColor: const Color(0xFFB62651),
                  onChanged: onToggle,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
    decoration: BoxDecoration(
      color: const Color(0xFFF1E6D5),
      borderRadius: BorderRadius.circular(30),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: const Color(0xFFB62651)),
        const SizedBox(width: 5),
        Text(
          label,
          style: const TextStyle(
            color: Color(0xFF64263F),
            fontSize: 10,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    ),
  );
}

class _ZoneInfoPill extends StatelessWidget {
  const _ZoneInfoPill({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF0F4),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: const Color(0xFFF2D5DE)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: const Color(0xFFB62651)),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(
              color: Color(0xFF64263F),
              fontSize: 10,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}
