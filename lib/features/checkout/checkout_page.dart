import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/backend.dart';
import '../../core/cart_controller.dart';
import '../../core/delivery_availability.dart';
import '../../core/money.dart';
import '../addresses/address_book_page.dart';
import '../auth/contact_validation.dart';
import '../orders/orders_home_page.dart';

class CheckoutPage extends StatefulWidget {
  const CheckoutPage({super.key});

  @override
  State<CheckoutPage> createState() => _CheckoutPageState();
}

class _CheckoutPageState extends State<CheckoutPage> {
  final _note = TextEditingController();
  final _couponCode = TextEditingController();
  late Future<_CheckoutData> _dataFuture;
  bool _saving = false;
  bool _validatingCoupon = false;
  double _couponDiscount = 0;
  String? _couponValidationMessage;
  String? _validatedCouponCode;
  String? _selectedAddressId;

  String get _code => _couponCode.text.trim().toUpperCase();
  bool get _needsValidation =>
      _code.isNotEmpty && _validatedCouponCode != _code;

  @override
  void initState() {
    super.initState();
    _dataFuture = _loadData();
  }

  @override
  void dispose() {
    _note.dispose();
    _couponCode.dispose();
    super.dispose();
  }

  Future<_CheckoutData> _loadData() async {
    final user = Backend.client.auth.currentUser;
    final lines = CartController.items.value;
    if (user == null || lines.isEmpty) {
      throw const _CheckoutIssue(
        'Sipariş için giriş yapmalı ve sepetinde ürün bulunmalı.',
      );
    }
    final businessId = lines.first.businessId;
    final results = await Future.wait([
      Backend.client
          .from('businesses')
          .select(
            'name,delivery_enabled,delivery_latitude,delivery_longitude,minimum_order',
          )
          .eq('id', businessId)
          .single(),
      Backend.client
          .from('delivery_zones')
          .select(
            'city,district,neighborhoods,radius_km,estimated_delivery_minutes,delivery_fee,minimum_order',
          )
          .eq('business_id', businessId)
          .eq('is_active', true)
          .order('city'),
      Backend.client
          .from('customer_addresses')
          .select(
            'id,label,recipient_name,phone,city,district,neighborhood,address_line,latitude,longitude,is_default',
          )
          .eq('user_id', user.id)
          .order('is_default', ascending: false)
          .order('created_at', ascending: false),
      Backend.client
          .from('coupons')
          .select(
            'code,discount_type,discount_value,minimum_order,usage_limit,usage_count,starts_at,ends_at',
          )
          .eq('business_id', businessId)
          .eq('is_active', true),
    ]);

    final business = Map<String, dynamic>.from(results[0] as Map);
    final zones = (results[1] as List)
        .map(
          (row) =>
              _DeliveryZone.fromJson(Map<String, dynamic>.from(row as Map)),
        )
        .toList();
    final addresses = (results[2] as List)
        .map((row) => Map<String, dynamic>.from(row as Map))
        .toList();
    final deliveryEnabled = business['delivery_enabled'] as bool? ?? false;
    final deliveryLatitude = (business['delivery_latitude'] as num?)
        ?.toDouble();
    final deliveryLongitude = (business['delivery_longitude'] as num?)
        ?.toDouble();
    if (!deliveryEnabled) {
      throw const _CheckoutIssue(
        'Bu işletme şu anda adrese teslim sipariş kabul etmiyor.',
      );
    }
    if (deliveryLatitude == null || deliveryLongitude == null) {
      throw const _CheckoutIssue(
        'İşletme teslimat merkezini haritada henüz belirlememiş.',
      );
    }

    return _CheckoutData(
      businessName: business['name'] as String,
      userId: user.id,
      lines: lines,
      deliveryLatitude: deliveryLatitude,
      deliveryLongitude: deliveryLongitude,
      minimumOrder: (business['minimum_order'] as num).toDouble(),
      zones: zones,
      addresses: addresses,
      availableCoupons: (results[3] as List)
          .map((row) => Map<String, dynamic>.from(row as Map))
          .where((coupon) {
            final now = DateTime.now();
            final startsAt = DateTime.tryParse(
              coupon['starts_at']?.toString() ?? '',
            )?.toLocal();
            final endsAt = DateTime.tryParse(
              coupon['ends_at']?.toString() ?? '',
            )?.toLocal();
            final limit = (coupon['usage_limit'] as num?)?.toInt();
            final used = (coupon['usage_count'] as num?)?.toInt() ?? 0;
            return (startsAt == null || !startsAt.isAfter(now)) &&
                (endsAt == null || endsAt.isAfter(now)) &&
                (limit == null || used < limit);
          })
          .toList(),
    );
  }

  Map<String, dynamic>? _selectedAddress(_CheckoutData data) {
    for (final address in data.addresses) {
      if (address['id'] == _selectedAddressId) return address;
    }
    // Results are sorted by default first, then newest. Apply this fallback
    // on every successful load, including retry and deleted-address recovery.
    return data.addresses.firstOrNull;
  }

  _DeliveryZone? _selectedZone(_CheckoutData data) {
    final address = _selectedAddress(data);
    if (address == null) return null;
    final latitude = (address['latitude'] as num?)?.toDouble();
    final longitude = (address['longitude'] as num?)?.toDouble();
    if (latitude == null || longitude == null) return null;
    for (final zone in data.zones) {
      final addressKey =
          '${(address['city'] as String? ?? '').trim().toLowerCase()}|${(address['district'] as String? ?? '').trim().toLowerCase()}';
      if (zone.key != addressKey ||
          !zone.allowsNeighborhood(address['neighborhood'] as String?)) {
        continue;
      }
      final distance = DeliveryAvailability.distanceKm(
        latitudeA: latitude,
        longitudeA: longitude,
        latitudeB: data.deliveryLatitude,
        longitudeB: data.deliveryLongitude,
      );
      if (distance <= zone.radiusKm) return zone;
    }
    return null;
  }

  Future<void> _openAddressBook() async {
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const AddressBookPage()));
    if (!mounted) return;
    setState(() {
      _dataFuture = _loadData();
    });
  }

  void _clearCoupon() {
    _couponDiscount = 0;
    _couponValidationMessage = null;
    _validatedCouponCode = null;
  }

  Future<void> _validateCoupon(_CheckoutData data) async {
    if (_saving || _validatingCoupon || _code.isEmpty) return;
    final code = _code;
    FocusScope.of(context).unfocus();
    setState(() {
      _clearCoupon();
      _validatingCoupon = true;
    });
    try {
      final result = await Backend.client
          .rpc(
            'validate_customer_coupon',
            params: {
              'p_business_id': data.lines.first.businessId,
              'p_coupon_code': code,
              'p_subtotal': CartController.subtotal,
              'p_loyalty_discount': 0,
            },
          )
          .timeout(const Duration(seconds: 15));
      if (!mounted || _code != code) return;
      final validation = Map<String, dynamic>.from(result as Map);
      final valid = validation['valid'] == true;
      setState(() {
        if (valid) {
          _couponDiscount = (validation['discount'] as num).toDouble();
          _validatedCouponCode = code;
        }
        _couponValidationMessage =
            validation['message'] as String? ??
            (valid ? 'Kupon uygulandı.' : 'Kupon doğrulanamadı.');
      });
    } catch (_) {
      if (mounted && _code == code) {
        setState(() {
          _couponValidationMessage =
              'Kupon doğrulanamadı. Bağlantını kontrol edip tekrar dene.';
        });
      }
    } finally {
      if (mounted) setState(() => _validatingCoupon = false);
    }
  }

  Future<void> _notifyBusiness(String orderId) async {
    try {
      await Backend.client.functions.invoke(
        'send-order-notification',
        body: {'order_id': orderId, 'event': 'created'},
      );
    } catch (_) {
      // Notification delivery is independent of the completed transaction.
      debugPrint('Tatlı Krizim: sipariş bildirimi gönderilemedi.');
    }
  }

  /// A restored cart can outlive the store's menu. Never knowingly submit an
  /// amount that differs from the one the customer has just confirmed.
  Future<void> _checkMenu(List<CartLine> lines) async {
    final quantities = <String, int>{};
    final options = <String>{};
    for (final line in lines) {
      quantities[line.productId] =
          (quantities[line.productId] ?? 0) + line.quantity;
      options.addAll(line.selectedOptionIds);
    }
    final results = await Future.wait([
      Backend.client
          .from('products')
          .select('id,price,stock_quantity')
          .eq('business_id', lines.first.businessId)
          .eq('is_available', true)
          .inFilter('id', quantities.keys.toList()),
      if (options.isNotEmpty)
        Backend.client
            .from('product_option_choices')
            .select('id,extra_price')
            .eq('is_available', true)
            .inFilter('id', options.toList()),
    ]).timeout(const Duration(seconds: 15));
    final products = {
      for (final row in results.first) row['id'] as String: row,
    };
    final extras = <String, num>{
      if (options.isNotEmpty)
        for (final row in results.last)
          row['id'] as String: row['extra_price'] as num,
    };
    for (final line in lines) {
      final product = products[line.productId];
      final stock = product?['stock_quantity'] as int?;
      if (product == null ||
          (stock != null && stock < quantities[line.productId]!)) {
        throw _CheckoutIssue(
          '${line.productName} için yeterli stok yok. Sepetini güncelle.',
        );
      }
      num price = product['price'] as num;
      for (final id in line.selectedOptionIds) {
        final extra = extras[id];
        if (extra == null) {
          throw _CheckoutIssue(
            '${line.productName} seçenekleri değişti. Ürünü sepetine yeniden ekle.',
          );
        }
        price += extra;
      }
      if ((price * 100).round() != (line.unitPrice * 100).round()) {
        throw _CheckoutIssue(
          '${line.productName} fiyatı değişti. Ürünü sepetine yeniden ekle.',
        );
      }
    }
  }

  Future<void> _submit(_CheckoutData data) async {
    if (_saving || _validatingCoupon || _needsValidation) return;
    final address = _selectedAddress(data);
    final zone = _selectedZone(data);
    if (address == null || zone == null) return;
    FocusScope.of(context).unfocus();
    setState(() => _saving = true);
    try {
      await _checkMenu(data.lines);
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error is _CheckoutIssue ? error.message : 'Fiyatlar kontrol edilemedi. Sipariş gönderilmedi. Lütfen tekrar dene.',
          ),
        ),
      );
      if (error is _CheckoutIssue && Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      }
      return;
    }
    if (!mounted) return;
    if (Backend.client.auth.currentUser?.id != data.userId ||
        !identical(CartController.items.value, data.lines)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Hesabın veya sepetin değişti. Sepetini tekrar kontrol et.',
          ),
        ),
      );
      Navigator.of(context).pop();
      return;
    }

    final String orderId;
    try {
      // The server uses the saved address for contact details as well.
      final result = await Backend.client
          .rpc(
            'create_order_with_discounts',
            params: {
              'p_business_id': data.lines.first.businessId,
              'p_fulfillment_type': 'delivery',
              'p_customer_name': address['recipient_name'],
              'p_customer_phone': address['phone'],
              'p_delivery_city': zone.city,
              'p_delivery_district': zone.district,
              'p_delivery_address': address['address_line'],
              'p_address_id': address['id'],
              'p_customer_note': _note.text.trim().isEmpty
                  ? null
                  : _note.text.trim(),
              'p_redeem_points': 0,
              'p_coupon_code': _validatedCouponCode,
              'p_items': data.lines
                  .map(
                    (item) => {
                      'product_id': item.productId,
                      'quantity': item.quantity,
                      'option_ids': item.selectedOptionIds,
                    },
                  )
                  .toList(),
            },
          )
          .timeout(const Duration(seconds: 30));
      if (result is! String || result.isEmpty) throw const FormatException();
      orderId = result;
    } catch (error) {
      if (!mounted) return;
      if (error is PostgrestException && error.code == '22023') {
        setState(() {
          _saving = false;
          _clearCoupon();
        });
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      } else {
        // A timeout after commit is indistinguishable from a failed write.
        // Do not offer an immediate repeat of a potentially successful order.
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const _OrderCheckPage()),
        );
      }
      return;
    }

    if (identical(CartController.items.value, data.lines)) {
      CartController.clear();
    }
    unawaited(_notifyBusiness(orderId));
    Map<String, dynamic>? receipt;
    try {
      receipt = await Backend.client
          .from('orders')
          .select('order_number,coupon_code_snapshot,coupon_discount,total')
          .eq('id', orderId)
          .single()
          .timeout(const Duration(seconds: 4));
    } catch (_) {
      // Never show an error or enable resubmission after a confirmed write.
    }
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => OrderSuccessPage(
          orderId: orderId,
          orderNumber: receipt?['order_number']?.toString() ?? '',
          couponCode: receipt?['coupon_code_snapshot'] as String? ?? '',
          couponDiscount:
              (receipt?['coupon_discount'] as num?)?.toDouble() ?? 0,
          total: (receipt?['total'] as num?)?.toDouble(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_saving,
      child: FutureBuilder<_CheckoutData>(
        future: _dataFuture,
        builder: (context, snapshot) {
          final bar = AppBar(
            automaticallyImplyLeading: !_saving,
            title: const Text('Siparişi tamamla'),
          );
          if (snapshot.connectionState != ConnectionState.done) {
            return Scaffold(
              appBar: bar,
              body: const Center(child: CircularProgressIndicator()),
            );
          }
          if (snapshot.hasError) {
            final error = snapshot.error;
            return Scaffold(
              appBar: bar,
              body: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.error_outline_rounded, size: 40),
                      const SizedBox(height: 12),
                      Text(
                        error is _CheckoutIssue
                            ? error.message
                            : 'Sipariş bilgileri yüklenemedi.',
                        textAlign: TextAlign.center,
                      ),
                      TextButton(
                        onPressed: () => setState(() {
                          _dataFuture = _loadData();
                        }),
                        child: const Text('Yeniden dene'),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }
          final data = snapshot.requireData;
          final address = _selectedAddress(data);
          final zone = _selectedZone(data);
          final minimum = (zone?.minimumOrder ?? 0) > data.minimumOrder
              ? zone!.minimumOrder
              : data.minimumOrder;
          final subtotal = CartController.subtotal;
          final total = subtotal + (zone?.deliveryFee ?? 0) - _couponDiscount;
          final itemCount = data.lines.fold<int>(
            0,
            (sum, line) => sum + line.quantity,
          );
          final theme = Theme.of(context);
          final colors = theme.colorScheme;
          final heading = theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
          );
          final contactValid =
              address != null &&
              (address['recipient_name'] as String? ?? '').trim().isNotEmpty &&
              (address['address_line'] as String? ?? '').trim().isNotEmpty &&
              validContactPhone(address['phone'] as String?);

          String action;
          VoidCallback? onPressed;
          if (_saving || _validatingCoupon) {
            action = _saving ? 'Gönderiliyor…' : 'Kontrol ediliyor…';
          } else if (zone == null || !contactValid) {
            action = address == null ? 'Adres ekle' : 'Adresleri düzenle';
            onPressed = _openAddressBook;
          } else if (subtotal < minimum) {
            action = 'Sepete dön';
            onPressed = () => Navigator.of(context).pop();
          } else if (_needsValidation) {
            action = 'Kuponu uygula';
            onPressed = () => _validateCoupon(data);
          } else {
            action = 'Siparişi onayla · ${formatLira(total)}';
            onPressed = () => _submit(data);
          }

          return Scaffold(
            appBar: bar,
            body: AbsorbPointer(
              absorbing: _saving,
              child: SafeArea(
                bottom: false,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 640),
                    child: ListView(
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                      children: [
                        Card(
                          child: ExpansionTile(
                            shape: const Border(),
                            collapsedShape: const Border(),
                            leading: Icon(
                              Icons.storefront_outlined,
                              color: colors.primary,
                            ),
                            title: Text(data.businessName, style: heading),
                            subtitle: Text(
                              '$itemCount ürün · ${formatLira(subtotal)}',
                            ),
                            childrenPadding: const EdgeInsets.fromLTRB(
                              16,
                              0,
                              16,
                              8,
                            ),
                            children: [
                              for (final line in data.lines) ...[
                                _PriceRow(
                                  label:
                                      '${line.quantity} × ${line.productName}',
                                  value: line.total,
                                ),
                                if (line.selectedOptions.isNotEmpty)
                                  Align(
                                    alignment: Alignment.centerLeft,
                                    child: Text(
                                      line.selectedOptions.join(' · '),
                                      style: theme.textTheme.bodySmall,
                                    ),
                                  ),
                                const SizedBox(height: 8),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Teslimat adresi', style: heading),
                                const SizedBox(height: 12),
                                if (address == null)
                                  const Text(
                                    'Teslimat için haritada konumu belirlenmiş bir adres ekle.',
                                  )
                                else ...[
                                  DropdownButtonFormField<String>(
                                    initialValue: address['id'] as String,
                                    isExpanded: true,
                                    decoration: const InputDecoration(
                                      prefixIcon: Icon(
                                        Icons.location_on_outlined,
                                      ),
                                      labelText: 'Kayıtlı adres',
                                    ),
                                    items: data.addresses
                                        .map(
                                          (item) => DropdownMenuItem<String>(
                                            value: item['id'] as String,
                                            child: Text(
                                              '${item['label']} · ${item['district']}',
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                        )
                                        .toList(),
                                    onChanged: (id) =>
                                        setState(() => _selectedAddressId = id),
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    '${address['recipient_name']} · ${address['phone']}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '${address['address_line']}, ${address['neighborhood']}, ${address['district']} / ${address['city']}',
                                  ),
                                  const SizedBox(height: 10),
                                  if (!contactValid)
                                    Text(
                                      'Alıcı adı, telefon ve açık adresi kontrol et.',
                                      style: TextStyle(color: colors.error),
                                    )
                                  else if (address['latitude'] == null ||
                                      address['longitude'] == null)
                                    Text(
                                      'Adresi düzenleyip haritada konum seç.',
                                      style: TextStyle(color: colors.error),
                                    )
                                  else if (zone == null)
                                    Text(
                                      'Bu adres teslimat bölgesi dışında. Başka bir adres seç.',
                                      style: TextStyle(color: colors.error),
                                    )
                                  else
                                    Text(
                                      'Tahmini teslimat · ${zone.estimatedDeliveryMinutes} dk',
                                      style: TextStyle(
                                        color: colors.primary,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                ],
                                TextButton.icon(
                                  onPressed: _openAddressBook,
                                  icon: Icon(
                                    address == null
                                        ? Icons.add_location_alt_outlined
                                        : Icons.edit_outlined,
                                  ),
                                  label: Text(
                                    address == null
                                        ? 'Yeni adres ekle'
                                        : 'Adreslerimi yönet',
                                  ),
                                ),
                                TextField(
                                  controller: _note,
                                  minLines: 1,
                                  maxLines: 3,
                                  textCapitalization:
                                      TextCapitalization.sentences,
                                  decoration: const InputDecoration(
                                    labelText: 'Sipariş notu (isteğe bağlı)',
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        _couponSection(data),
                        const SizedBox(height: 14),
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Sipariş özeti', style: heading),
                                const SizedBox(height: 10),
                                _PriceRow(label: 'Ürünler', value: subtotal),
                                const SizedBox(height: 8),
                                if (zone != null)
                                  _PriceRow(
                                    label: 'Teslimat',
                                    value: zone.deliveryFee,
                                  )
                                else
                                  const Text(
                                    'Teslimat ücreti için uygun bir adres seç.',
                                  ),
                                if (_couponDiscount > 0) ...[
                                  const SizedBox(height: 8),
                                  _PriceRow(
                                    label: 'Kupon indirimi',
                                    value: -_couponDiscount,
                                  ),
                                ],
                                const Divider(height: 24),
                                _PriceRow(
                                  label: zone == null ? 'Ara toplam' : 'Toplam',
                                  value: total,
                                  emphasize: true,
                                ),
                                const SizedBox(height: 10),
                                const Row(
                                  children: [
                                    Icon(Icons.payments_outlined, size: 20),
                                    SizedBox(width: 8),
                                    Expanded(child: Text('Kapıda nakit ödeme')),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            bottomNavigationBar: Material(
              color: colors.surface,
              elevation: 6,
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (zone != null && subtotal < minimum)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Text(
                            'Minimum sipariş için ${formatLira(minimum - subtotal)} daha ekle.',
                            style: TextStyle(color: colors.error),
                          ),
                        ),
                      if (_needsValidation && _couponValidationMessage != null)
                        Text(
                          _couponValidationMessage!,
                          style: TextStyle(color: colors.error),
                        ),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(54),
                        ),
                        onPressed: onPressed,
                        child: Text(action, textAlign: TextAlign.center),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _couponSection(_CheckoutData data) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Kuponlar',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _couponCode,
              textCapitalization: TextCapitalization.characters,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _validateCoupon(data),
              onChanged: (_) => setState(_clearCoupon),
              decoration: InputDecoration(
                labelText: 'Kupon kodu',
                prefixIcon: const Icon(Icons.local_offer_outlined),
                suffixIcon: _code.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Kuponu kaldır',
                        onPressed: () {
                          _couponCode.clear();
                          setState(_clearCoupon);
                        },
                        icon: const Icon(Icons.close),
                      ),
              ),
            ),
            if (_validatedCouponCode != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  '$_validatedCouponCode uygulandı · ${formatLira(_couponDiscount)} indirim',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: theme.colorScheme.primary,
                  ),
                ),
              ),
            if (data.availableCoupons.isNotEmpty) ...[
              const SizedBox(height: 8),
              for (final coupon in data.availableCoupons)
                _couponTile(coupon, data),
            ],
          ],
        ),
      ),
    );
  }

  Widget _couponTile(Map<String, dynamic> coupon, _CheckoutData data) {
    final code = coupon['code'] as String;
    final value = coupon['discount_value'] as num;
    final minimum = coupon['minimum_order'] as num? ?? 0;
    final discount = coupon['discount_type'] == 'percentage'
        ? '%${value.toString().replaceFirst(RegExp(r'\.0+$'), '').replaceAll('.', ',')}'
        : formatLira(value);
    final endsAt = DateTime.tryParse(coupon['ends_at']?.toString() ?? '')
        ?.toLocal();
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(
        '$code · $discount indirim',
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      subtitle: Text(
        [
          if (minimum > 0) 'Min. ${formatLira(minimum)}',
          if (endsAt != null)
            'Son gün ${endsAt.day}.${endsAt.month}.${endsAt.year}',
        ].join(' · '),
      ),
      trailing: Icon(
        _validatedCouponCode == code.toUpperCase()
            ? Icons.check_circle_rounded
            : Icons.add_circle_outline,
      ),
      onTap: _validatingCoupon
          ? null
          : () {
              _couponCode.text = code;
              _validateCoupon(data);
            },
    );
  }
}

class _CheckoutIssue implements Exception {
  const _CheckoutIssue(this.message);
  final String message;
}

class _CheckoutData {
  const _CheckoutData({
    required this.businessName,
    required this.userId,
    required this.lines,
    required this.deliveryLatitude,
    required this.deliveryLongitude,
    required this.minimumOrder,
    required this.zones,
    required this.addresses,
    required this.availableCoupons,
  });
  final String businessName;
  final String userId;
  final List<CartLine> lines;
  final double deliveryLatitude;
  final double deliveryLongitude;
  final double minimumOrder;
  final List<_DeliveryZone> zones;
  final List<Map<String, dynamic>> addresses;
  final List<Map<String, dynamic>> availableCoupons;
}

class _DeliveryZone {
  const _DeliveryZone({
    required this.city,
    required this.district,
    required this.neighborhoods,
    required this.deliveryFee,
    required this.minimumOrder,
    required this.radiusKm,
    required this.estimatedDeliveryMinutes,
  });
  final String city;
  final String district;
  final List<String> neighborhoods;
  final double deliveryFee;
  final double minimumOrder;
  final double radiusKm;
  final int estimatedDeliveryMinutes;
  String get key =>
      '${city.trim().toLowerCase()}|${district.trim().toLowerCase()}';
  bool allowsNeighborhood(String? value) {
    if (value == null || value.trim().isEmpty) return false;
    // An empty neighborhood list means the business allows every
    // neighborhood in this city/district; the radius remains enforced.
    if (neighborhoods.isEmpty) return true;
    return neighborhoods.any(
      (item) => item.toLowerCase().trim() == value.toLowerCase().trim(),
    );
  }

  factory _DeliveryZone.fromJson(Map<String, dynamic> json) => _DeliveryZone(
    city: json['city'] as String,
    district: json['district'] as String,
    neighborhoods: (json['neighborhoods'] as List? ?? const [])
        .map((item) => item.toString())
        .toList(),
    deliveryFee: (json['delivery_fee'] as num).toDouble(),
    minimumOrder: (json['minimum_order'] as num).toDouble(),
    radiusKm: (json['radius_km'] as num).toDouble(),
    estimatedDeliveryMinutes: json['estimated_delivery_minutes'] as int,
  );
}

class _PriceRow extends StatelessWidget {
  const _PriceRow({
    required this.label,
    required this.value,
    this.emphasize = false,
  });
  final String label;
  final double value;
  final bool emphasize;

  @override
  Widget build(BuildContext context) {
    final style = emphasize
        ? Theme.of(context).textTheme.titleMedium
              ?.copyWith(fontWeight: FontWeight.w800)
        : Theme.of(context).textTheme.bodyMedium;
    return Row(
      children: [
        Expanded(child: Text(label, style: style)),
        const SizedBox(width: 10),
        Flexible(
          child: Align(
            alignment: Alignment.centerRight,
            child: Text(
              formatLira(value),
              textAlign: TextAlign.end,
              style: style?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ],
    );
  }
}

class _OrderCheckPage extends StatelessWidget {
  const _OrderCheckPage();

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Sipariş durumu')),
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.receipt_long_outlined,
                size: 56,
                color: Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(height: 16),
              Text(
                'Sipariş sonucunu doğrulayamadık',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              const Text(
                'Siparişin işletmeye ulaşmış olabilir. Tekrar sipariş vermeden önce son siparişlerini kontrol et.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: () => Navigator.of(context).pushReplacement(
                  MaterialPageRoute(
                    builder: (_) => Scaffold(
                      appBar: AppBar(title: const Text('Siparişlerim')),
                      body: const SafeArea(child: OrdersHomePage()),
                    ),
                  ),
                ),
                child: const Text('Siparişlerimi kontrol et'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class OrderSuccessPage extends StatelessWidget {
  const OrderSuccessPage({
    required this.orderNumber,
    this.orderId,
    this.total,
    this.couponCode = '',
    this.couponDiscount = 0,
    super.key,
  });
  final String? orderId;
  final String orderNumber;
  final String couponCode;
  final double couponDiscount;
  final double? total;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 430),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 28,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Center(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Color(0xFFE5F5EA),
                          ),
                          child: Padding(
                            padding: EdgeInsets.all(15),
                            child: Icon(
                              Icons.check_circle_rounded,
                              color: Color(0xFF18754D),
                              size: 52,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      Text(
                        'Siparişin alındı!',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (orderNumber.isNotEmpty)
                        Text(
                          'Sipariş numaran: #$orderNumber',
                          textAlign: TextAlign.center,
                        ),
                      if (total != null) ...[
                        const Divider(height: 36),
                        const Text(
                          'Kapıda nakit ödeme',
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          formatLira(total!),
                          textAlign: TextAlign.center,
                          style: theme.textTheme.headlineSmall?.copyWith(
                            color: theme.colorScheme.primary,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                      if (couponDiscount > 0) ...[
                        const SizedBox(height: 8),
                        Text(
                          '$couponCode kuponu ile ${formatLira(couponDiscount)} indirim kazandın.',
                          textAlign: TextAlign.center,
                        ),
                      ],
                      const SizedBox(height: 22),
                      if (orderId != null)
                        FilledButton(
                          onPressed: () => Navigator.of(context)
                              .pushReplacement(
                                MaterialPageRoute(
                                  builder: (_) =>
                                      OrderDetailPage(orderId: orderId!),
                                ),
                              ),
                          child: const Text('Siparişimi takip et'),
                        ),
                      TextButton(
                        onPressed: () =>
                            Navigator.of(context)
                                .popUntil((route) => route.isFirst),
                        child: const Text('Kapat'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
