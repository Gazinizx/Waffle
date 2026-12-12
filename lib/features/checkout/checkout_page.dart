import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/backend.dart';
import '../addresses/address_book_page.dart';
import '../../core/cart_controller.dart';
import '../../core/delivery_availability.dart';

class CheckoutPage extends StatefulWidget {
  const CheckoutPage({super.key});

  @override
  State<CheckoutPage> createState() => _CheckoutPageState();
}

class _CheckoutPageState extends State<CheckoutPage> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _address = TextEditingController();
  final _note = TextEditingController();
  final _couponCode = TextEditingController();

  late Future<_CheckoutData> _dataFuture;
  final String _fulfillment = 'delivery';
  bool _saving = false;
  bool _validatingCoupon = false;
  double _couponDiscount = 0;
  String? _couponValidationMessage;
  String? _validatedCouponCode;
  String? _selectedAddressId;

  @override
  void initState() {
    super.initState();
    _dataFuture = _loadData();
    _dataFuture.then((data) {
      if (!mounted) return;
      _name.text = data.profileName;
      _phone.text = data.profilePhone;
      final saved = data.defaultAddress ?? (data.addresses.isEmpty ? null : data.addresses.first);
      _selectedAddressId = saved?['id'] as String?;
      if (saved != null) {
        _name.text = saved['recipient_name'] as String;
        _phone.text = saved['phone'] as String;
        _address.text = saved['address_line'] as String;
      }
      setState(() {});
    });
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _address.dispose();
    _note.dispose();
    _couponCode.dispose();
    super.dispose();
  }

  Future<_CheckoutData> _loadData() async {
    final user = Backend.client.auth.currentUser;
    final businessId = CartController.businessId;
    if (user == null || businessId == null) {
      throw StateError('Sipariş için giriş yapmalı ve sepetinde ürün bulunmalı.');
    }

    final results = await Future.wait([
      Backend.client
          .from('profiles')
          .select('full_name,phone')
          .eq('id', user.id)
          .maybeSingle(),
      Backend.client
          .from('businesses')
          .select('name,delivery_enabled,delivery_latitude,delivery_longitude,minimum_order')
          .eq('id', businessId)
          .single(),
      Backend.client
          .from('delivery_zones')
          .select('city,district,neighborhoods,radius_km,estimated_delivery_minutes,delivery_fee,minimum_order')
          .eq('business_id', businessId)
          .eq('is_active', true)
          .order('city'),
      Backend.client
          .from('customer_addresses')
          .select('id,label,recipient_name,phone,city,district,neighborhood,address_line,latitude,longitude,is_default')
          .eq('user_id', user.id)
          .order('is_default', ascending: false)
          .order('created_at', ascending: false),
      Backend.client
          .from('coupons')
          .select('code,discount_type,discount_value,minimum_order,usage_limit,usage_count,starts_at,ends_at')
          .eq('business_id', businessId)
          .eq('is_active', true),
    ]);

    final profile = results[0] as Map<String, dynamic>?;
    final business = Map<String, dynamic>.from(results[1] as Map);
    final zones = (results[2] as List)
        .map((row) => _DeliveryZone.fromJson(
            Map<String, dynamic>.from(row as Map)))
        .toList();
    final addresses = (results[3] as List)
        .map((row) => Map<String, dynamic>.from(row as Map))
        .toList();
    final defaultRows = addresses.where((row) => row['is_default'] == true);
    final defaultAddress = defaultRows.isEmpty ? null : defaultRows.first;

    final deliveryEnabled = business['delivery_enabled'] as bool? ?? false;
    final deliveryLatitude = (business['delivery_latitude'] as num?)?.toDouble();
    final deliveryLongitude = (business['delivery_longitude'] as num?)?.toDouble();
    if (!deliveryEnabled) {
      throw StateError('Bu işletme şu anda adrese teslim sipariş kabul etmiyor.');
    }
    if (deliveryLatitude == null || deliveryLongitude == null) {
      throw StateError('İşletme teslimat merkezini haritada henüz belirlememiş.');
    }

    return _CheckoutData(
      businessName: business['name'] as String,
      deliveryEnabled: deliveryEnabled,
      deliveryLatitude: deliveryLatitude,
      deliveryLongitude: deliveryLongitude,
      minimumOrder: (business['minimum_order'] as num).toDouble(),
      profileName: profile?['full_name'] as String? ?? '',
      profilePhone: profile?['phone'] as String? ?? '',
      zones: zones,
      addresses: addresses,
      defaultAddress: defaultAddress,
      availableCoupons: (results[4] as List)
          .map((row) => Map<String, dynamic>.from(row as Map))
          .where((coupon) {
            final now = DateTime.now();
            final startsAt = DateTime.tryParse(coupon['starts_at']?.toString() ?? '')?.toLocal();
            final endsAt = DateTime.tryParse(coupon['ends_at']?.toString() ?? '')?.toLocal();
            final limit = (coupon['usage_limit'] as num?)?.toInt();
            final used = (coupon['usage_count'] as num?)?.toInt() ?? 0;
            return (startsAt == null || !startsAt.isAfter(now)) &&
                (endsAt == null || endsAt.isAfter(now)) &&
                (limit == null || used < limit);
          }).toList(),
    );
  }

  Map<String, dynamic>? _selectedAddress(_CheckoutData data) {
    for (final address in data.addresses) {
      if (address['id'] == _selectedAddressId) return address;
    }
    return null;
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
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AddressBookPage()));
    if (!mounted) return;
    final fresh = await _loadData();
    final selected = fresh.addresses.firstWhere(
      (address) => address['id'] == _selectedAddressId,
      orElse: () => fresh.addresses.firstWhere(
        (address) => address['is_default'] == true,
        orElse: () => fresh.addresses.isEmpty ? <String, dynamic>{} : fresh.addresses.first,
      ),
    );
    setState(() {
      _dataFuture = Future.value(fresh);
      _selectedAddressId = selected.isEmpty ? null : selected['id'] as String?;
      if (selected.isNotEmpty) {
        _name.text = selected['recipient_name'] as String? ?? '';
        _phone.text = selected['phone'] as String? ?? '';
        _address.text = selected['address_line'] as String? ?? '';
      }
    });
  }

  double _minimumOrder(_CheckoutData data) {
    final zoneMinimum = _selectedZone(data)?.minimumOrder ?? 0.0;
    return data.minimumOrder > zoneMinimum ? data.minimumOrder : zoneMinimum;
  }

  Future<bool> _validateCoupon(_CheckoutData data) async {
    final code = _couponCode.text.trim().toUpperCase();
    if (code.isEmpty) {
      setState(() {
        _couponDiscount = 0;
        _couponValidationMessage = null;
        _validatedCouponCode = null;
      });
      return true;
    }

    setState(() => _validatingCoupon = true);
    try {
      final result = await Backend.client.rpc('validate_customer_coupon', params: {
        'p_business_id': CartController.businessId,
        'p_coupon_code': code,
        'p_subtotal': CartController.subtotal,
        'p_loyalty_discount': 0,
      });
      final validation = Map<String, dynamic>.from(result as Map);
      final valid = validation['valid'] as bool? ?? false;
      if (!mounted) return false;
      setState(() {
        _couponDiscount = valid
            ? (validation['discount'] as num? ?? 0).toDouble()
            : 0;
        _couponValidationMessage =
            validation['message'] as String? ?? 'Kupon doğrulanamadı.';
        _validatedCouponCode = valid ? code : null;
      });
      return valid;
    } catch (_) {
      if (mounted) {
        setState(() {
          _couponDiscount = 0;
          _validatedCouponCode = null;
          _couponValidationMessage =
              'Kupon şu anda doğrulanamıyor. Bağlantını kontrol edip tekrar dene.';
        });
      }
      return false;
    } finally {
      if (mounted) setState(() => _validatingCoupon = false);
    }
  }

  Future<void> _submit(_CheckoutData data) async {
    if (!_formKey.currentState!.validate()) return;
    final user = Backend.client.auth.currentUser;
    if (user == null) return;

    final selectedAddress = _fulfillment == 'delivery' ? _selectedAddress(data) : null;
    final zone = _fulfillment == 'delivery' ? _selectedZone(data) : null;
    if (_fulfillment == 'delivery' && (selectedAddress == null || selectedAddress['latitude'] == null || selectedAddress['longitude'] == null)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sipariş vermeden önce harita konumlu kayıtlı bir adres seçmelisin.')),
      );
      return;
    }
    if (_fulfillment == 'delivery' && zone == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Bu adres işletmenin mahalle ve kilometre sınırları içinde teslimata uygun değil. Başka bir adres seçebilirsin.')),
      );
      return;
    }
    if (_fulfillment == 'delivery' && _address.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Açık adresini yazmalısın.')),
      );
      return;
    }
    final couponCode = _couponCode.text.trim().toUpperCase();
    if (couponCode.isNotEmpty && _validatedCouponCode != couponCode) {
      final valid = await _validateCoupon(data);
      if (!valid || !mounted) return;
    }
    if (CartController.subtotal < _minimumOrder(data)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
              'Minimum sipariş tutarı ${_minimumOrder(data).toStringAsFixed(2)} ₺.'),
        ),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      final result = await Backend.client.rpc('create_order_with_discounts', params: {
        'p_business_id': CartController.businessId,
        'p_fulfillment_type': _fulfillment,
        'p_customer_name': _name.text.trim(),
        'p_customer_phone': _phone.text.trim(),
        'p_delivery_city': zone?.city,
        'p_delivery_district': zone?.district,
        'p_delivery_address':
            _fulfillment == 'delivery' ? _address.text.trim() : null,
        'p_address_id': _fulfillment == 'delivery' ? _selectedAddressId : null,
        'p_customer_note': _note.text.trim().isEmpty ? null : _note.text.trim(),
        'p_redeem_points': 0,
        'p_coupon_code': _couponCode.text.trim().isEmpty ? null : _couponCode.text.trim(),
        'p_items': CartController.items.value
            .map((item) => {
                  'product_id': item.productId,
                  'quantity': item.quantity,
                  'option_ids': item.selectedOptionIds,
                })
            .toList(),
      });

      final orderId = result.toString();
      try {
        final push = await Backend.client.functions.invoke('send-order-notification', body: {
          'order_id': orderId,
          'event': 'created',
        });
        if (push.status >= 400 || push.data is! Map || (push.data as Map)['sent'] == 0) {
          debugPrint('Wafflecim order created; business push was not delivered: ${push.data}');
        }
      } catch (error) {
        // Order creation remains successful; record push failure for diagnostics.
        debugPrint('Wafflecim order created; business push invocation failed: $error');
      }
      var orderNumber = '';
      var couponCode = '';
      var couponDiscount = 0.0;
      try {
        final order = await Backend.client
            .from('orders')
            .select('order_number,coupon_code_snapshot,coupon_discount')
            .eq('id', orderId)
            .single();
        orderNumber = order['order_number'].toString();
        couponCode = order['coupon_code_snapshot'] as String? ?? '';
        couponDiscount = (order['coupon_discount'] as num? ?? 0).toDouble();
      } catch (_) {
        orderNumber = '';
      }

      CartController.clear();
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
            builder: (_) => OrderSuccessPage(
              orderNumber: orderNumber,
              couponCode: couponCode,
              couponDiscount: couponDiscount,
            )),
      );
    } on PostgrestException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.message)),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Sipariş oluşturulamadı. Lütfen tekrar dene.')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F1F8),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF7F1F8),
        foregroundColor: const Color(0xFF281A30),
        elevation: 0,
        scrolledUnderElevation: 0,
        title: const Text('Siparişi tamamla', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: -.3)),
      ),
      body: FutureBuilder<_CheckoutData>(
        future: _dataFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Sipariş bilgileri yüklenemedi.'),
                    TextButton(
                      onPressed: () => setState(() => _dataFuture = _loadData()),
                      child: const Text('Yeniden dene'),
                    ),
                  ],
                ),
              ),
            );
          }

          final data = snapshot.data!;
          final zone = _fulfillment == 'delivery' ? _selectedZone(data) : null;
          final deliveryFee = zone?.deliveryFee ?? 0;
          final appliedCouponDiscount =
              _validatedCouponCode == _couponCode.text.trim().toUpperCase()
                  ? _couponDiscount
                  : 0.0;
          final total = CartController.subtotal + deliveryFee - appliedCouponDiscount;
          final minimum = _minimumOrder(data);

          return Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 30),
              children: [
                Container(
                  padding: const EdgeInsets.all(19),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF59345F), Color(0xFF8A477D), Color(0xFFB85A91)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: const [BoxShadow(color: Color(0x268A477D), blurRadius: 20, offset: Offset(0, 9))],
                  ),
                  child: Row(children: [
                    Container(
                      width: 50, height: 50,
                      decoration: BoxDecoration(color: Colors.white.withValues(alpha: .16), borderRadius: BorderRadius.circular(16)),
                      child: const Icon(Icons.shopping_bag_rounded, color: Colors.white, size: 26),
                    ),
                    const SizedBox(width: 13),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Text('Son bir adım kaldı', style: TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w900)),
                      const SizedBox(height: 4),
                      Text('${CartController.items.value.length} ürün · ${CartController.subtotal.toStringAsFixed(2)} ₺', style: const TextStyle(color: Color(0xFFF7EAF4), fontSize: 12, fontWeight: FontWeight.w600)),
                    ])),
                    const Icon(Icons.verified_rounded, color: Color(0xFFFFDDAA), size: 25),
                  ]),
                ),
                const SizedBox(height: 14),
                Card(
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                    side: const BorderSide(color: Color(0xFFE6D9EB)),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
                    child: Row(
                      children: [
                        _CheckoutStep(number: '1', label: 'Adres', active: true),
                        Expanded(child: Container(height: 2, color: const Color(0xFF8A477D))),
                        _CheckoutStep(number: '2', label: 'Ödeme', active: true),
                        Expanded(child: Container(height: 2, color: const Color(0xFFE6D9EB))),
                        _CheckoutStep(number: '3', label: 'Onay', active: false),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.storefront_outlined,
                        color: Color(0xFF8A477D)),
                    title: Text(data.businessName,
                        style: const TextStyle(
                            color: Color(0xFF281A30),
                            fontWeight: FontWeight.w800)),
                    subtitle: const Text('Tek işletmeden sipariş'),
                  ),
                ),
                const SizedBox(height: 14),
                const Card(
                  child: ListTile(
                    leading: Icon(Icons.delivery_dining, color: Color(0xFF8A477D)),
                    title: Text('Adrese teslim'),
                    subtitle: Text('Siparişin seçtiğin kayıtlı adrese gönderilir.'),
                  ),
                ),
                const SizedBox(height: 18),
                const Text('İletişim bilgileri',
                    style: TextStyle(
                        color: Color(0xFF281A30),
                        fontWeight: FontWeight.w800)),
                const SizedBox(height: 9),
                TextFormField(
                  controller: _name,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                      labelText: 'Ad soyad',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.person_outline)),
                  validator: (value) =>
                      value == null || value.trim().isEmpty
                          ? 'Ad soyad gerekli'
                          : null,
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _phone,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                      labelText: 'Telefon',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.phone_outlined)),
                  validator: (value) =>
                      value == null || value.trim().length < 10
                          ? 'Geçerli telefon numarası gerekli'
                          : null,
                ),
                if (_fulfillment == 'delivery') ...[
                  const SizedBox(height: 18),
                  const Text('Teslimat adresi',
                      style: TextStyle(
                          color: Color(0xFF281A30),
                          fontWeight: FontWeight.w800)),
                  const SizedBox(height: 9),
                  if (data.addresses.isNotEmpty) ...[
                    DropdownButtonFormField<String>(
                      initialValue: _selectedAddressId,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Kayıtlı adres seç', border: OutlineInputBorder(), prefixIcon: Icon(Icons.bookmark_outline)),
                      items: data.addresses.map((item) => DropdownMenuItem<String>(
                        value: item['id'] as String,
                        child: Text('${item['label']} · ${item['city']}/${item['district']}/${item['neighborhood']}', overflow: TextOverflow.ellipsis),
                      )).toList(),
                      onChanged: (id) {
                        final selectedRows = data.addresses.where((item) => item['id'] == id);
                        final selected = selectedRows.isEmpty ? null : selectedRows.first;
                        setState(() {
                          _selectedAddressId = id;
                          if (selected != null) {
                            _name.text = selected['recipient_name'] as String;
                            _phone.text = selected['phone'] as String;
                            _address.text = selected['address_line'] as String;
                          }
                        });
                      },
                    ),
                    const SizedBox(height: 10),
                  ],
                  if (data.addresses.isEmpty)
                    const Text('Henüz kayıtlı adresin yok. Sipariş için önce adres eklemelisin.', style: TextStyle(color: Color(0xFF8A477D)))
                  else if (_selectedAddress(data) != null) ...[
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _address,
                      readOnly: true,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Kayıtlı teslimat adresi',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.location_on_outlined),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${_selectedAddress(data)!['city']} / ${_selectedAddress(data)!['district']} / ${_selectedAddress(data)!['neighborhood']}',
                      style: const TextStyle(color: Color(0xFF796D82), fontSize: 12),
                    ),
                    if (_selectedAddress(data)!['latitude'] == null)
                      const Text('Bu adresin harita konumu eksik. Adreslerini düzenleyip konum seç.', style: TextStyle(color: Color(0xFF8A477D), fontSize: 12)),
                    if (zone == null)
                      const Text('Bu işletme seçili adrese teslimat yapamıyor. Başka bir adres seç veya konumunu güncelle.', style: TextStyle(color: Color(0xFF8A477D), fontSize: 12)),
                    if (zone != null)
                      Text('Bu adrese teslimat yapılabilir · Tahmini ${zone.estimatedDeliveryMinutes} dakika',
                          style: const TextStyle(color: Color(0xFF5C3768), fontSize: 12, fontWeight: FontWeight.w700)),
                  ],
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: _openAddressBook,
                    icon: const Icon(Icons.edit_location_alt_outlined),
                    label: Text(data.addresses.isEmpty ? 'Teslimat adresi ekle' : 'Adreslerimi yönet / değiştir'),
                  ),
                ],
                const SizedBox(height: 18),
                TextFormField(
                  controller: _note,
                  maxLines: 2,
                  decoration: const InputDecoration(
                      labelText: 'Sipariş notu (isteğe bağlı)',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.notes_outlined)),
                ),
                const SizedBox(height: 18),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          Container(width: 38, height: 38, decoration: BoxDecoration(color: const Color(0xFFF0E7F4), borderRadius: BorderRadius.circular(12)), child: const Icon(Icons.local_offer_rounded, color: Color(0xFF8A477D))),
                          const SizedBox(width: 10),
                          const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('Kupon ve kampanya', style: TextStyle(color: Color(0xFF281A30), fontWeight: FontWeight.w900, fontSize: 15)),
                            SizedBox(height: 3),
                            Text('Kodunu gir, indirimini sipariş toplamında gör.', style: TextStyle(color: Color(0xFF796D82), fontSize: 11)),
                          ])),
                        ]),
                        const SizedBox(height: 14),
                        if (data.availableCoupons.isNotEmpty) ...[
                          const Text('Bu işletmenin aktif kuponları', style: TextStyle(
                            color: Color(0xFF281A30), fontSize: 12, fontWeight: FontWeight.w900)),
                          const SizedBox(height: 8),
                          ...data.availableCoupons.map((coupon) {
                            final code = coupon['code']?.toString() ?? '';
                            final type = coupon['discount_type']?.toString();
                            final value = (coupon['discount_value'] as num?)?.toDouble() ?? 0;
                            final minimum = (coupon['minimum_order'] as num?)?.toDouble() ?? 0;
                            final startsAt = DateTime.tryParse(coupon['starts_at']?.toString() ?? '');
                            final endsAt = DateTime.tryParse(coupon['ends_at']?.toString() ?? '');
                            String shortDate(DateTime? date) => date == null
                                ? 'Süresiz'
                                : '${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}.${date.year}';
                            final discountText = type == 'percentage'
                                ? '%${value.toStringAsFixed(0)} indirim'
                                : '${value.toStringAsFixed(0)} ₺ indirim';
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 7),
                              child: Material(
                                color: const Color(0xFFF7F1F8),
                                borderRadius: BorderRadius.circular(13),
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(13),
                                  onTap: () {
                                    _couponCode.text = code;
                                    setState(() {
                                      _couponDiscount = 0;
                                      _validatedCouponCode = null;
                                      _couponValidationMessage = null;
                                    });
                                    _validateCoupon(data);
                                  },
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                    child: Row(children: [
                                      const Icon(Icons.local_offer_rounded, color: Color(0xFF8A477D), size: 19),
                                      const SizedBox(width: 9),
                                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                        Text(code, style: const TextStyle(color: Color(0xFF5C3768), fontWeight: FontWeight.w900)),
                                        Text('$discountText · Min. sepet ${minimum.toStringAsFixed(0)} ₺',
                                          style: const TextStyle(color: Color(0xFF796D82), fontSize: 10)),
                                        Text('Geçerlilik: ${shortDate(startsAt)} – ${shortDate(endsAt)}',
                                          style: const TextStyle(color: Color(0xFF9A8AA1), fontSize: 9)),
                                      ])),
                                      const Text('Kullan', style: TextStyle(color: Color(0xFF8A477D), fontSize: 11, fontWeight: FontWeight.w900)),
                                    ]),
                                  ),
                                ),
                              ),
                            );
                          }),
                          const SizedBox(height: 5),
                        ],
                const Text('Kupon kodun var mı?',
                    style: TextStyle(
                        color: Color(0xFF281A30),
                        fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _couponCode,
                        textCapitalization: TextCapitalization.characters,
                        onChanged: (_) => setState(() {
                          _couponDiscount = 0;
                          _validatedCouponCode = null;
                          _couponValidationMessage = null;
                        }),
                        decoration: const InputDecoration(
                          labelText: 'Kupon kodu (isteğe bağlı)',
                          border: OutlineInputBorder(),
                          prefixIcon: Icon(Icons.confirmation_number_outlined),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.tonal(
                      onPressed: _validatingCoupon
                          ? null
                          : () => _validateCoupon(data),
                      child: _validatingCoupon
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Uygula'),
                    ),
                  ],
                ),
                if (_couponValidationMessage != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 7),
                    child: Text(
                      _couponValidationMessage!,
                      style: TextStyle(
                        color: _validatedCouponCode ==
                                _couponCode.text.trim().toUpperCase()
                            ? const Color(0xFF5C3768)
                            : const Color(0xFF8A477D),
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),

                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        _PriceRow(label: 'Ürünler ara toplamı', value: CartController.subtotal),
                        const SizedBox(height: 8),
                        _PriceRow(label: 'Teslimat', value: deliveryFee),
                        if (appliedCouponDiscount > 0)
                          _PriceRow(label: 'Kupon indirimi', value: -appliedCouponDiscount),
                        const Divider(height: 20),
                        _PriceRow(
                          label: _couponCode.text.trim().isEmpty
                              ? 'Toplam'
                              : 'Tahmini toplam',
                          value: total,
                          emphasize: true,
                        ),
                        if (minimum > 0) ...[
                          const SizedBox(height: 8),
                          Text(
                            'Minimum sipariş: ${minimum.toStringAsFixed(2)} ₺',
                            style: const TextStyle(
                                color: Color(0xFF796D82), fontSize: 11),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                const Card(
                  child: ListTile(
                    leading: Icon(Icons.payments_outlined,
                        color: Color(0xFF8A477D)),
                    title: Text('Kapıda / teslim alırken nakit ödeme'),
                    subtitle: Text('İlk sürümde yalnızca nakit ödeme kabul edilir.'),
                  ),
                ),
              ],
            ),
          );
        },
      ),
      bottomNavigationBar: FutureBuilder<_CheckoutData>(
        future: _dataFuture,
        builder: (context, footerSnapshot) {
          if (!footerSnapshot.hasData) return const SizedBox.shrink();
          final footerData = footerSnapshot.data!;
          final footerZone = _selectedZone(footerData);
          final discount = _validatedCouponCode ==
                  _couponCode.text.trim().toUpperCase()
              ? _couponDiscount
              : 0.0;
          final amount = CartController.subtotal +
              (footerZone?.deliveryFee ?? 0) - discount;
          return SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(top: BorderSide(color: Color(0xFFE6D9EB))),
                boxShadow: [
                  BoxShadow(
                    color: Color(0x12000000),
                    blurRadius: 18,
                    offset: Offset(0, -5),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Genel toplam',
                            style: TextStyle(color: Color(0xFF796D82), fontSize: 12)),
                        const SizedBox(height: 2),
                        Text('${amount.toStringAsFixed(2)} ₺',
                            style: const TextStyle(
                              color: Color(0xFF281A30),
                              fontSize: 19,
                              fontWeight: FontWeight.w900,
                            )),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: FilledButton(
                      onPressed: _saving ? null : () => _submit(footerData),
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF5C3768),
                        foregroundColor: Colors.white,
                        minimumSize: const Size.fromHeight(54),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(15),
                        ),
                      ),
                      child: Text(_saving ? 'Sipariş hazırlanıyor...' : 'Siparişi onayla'),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _CheckoutStep extends StatelessWidget {
  const _CheckoutStep({
    required this.number,
    required this.label,
    required this.active,
  });

  final String number;
  final String label;
  final bool active;

  @override
  Widget build(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 29,
            height: 29,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: active ? const Color(0xFF8A477D) : const Color(0xFFE6D9EB),
              shape: BoxShape.circle,
            ),
            child: Text(number, style: TextStyle(
              color: active ? Colors.white : const Color(0xFF796D82),
              fontWeight: FontWeight.w800,
            )),
          ),
          const SizedBox(height: 5),
          Text(label, style: TextStyle(
            color: active ? const Color(0xFF281A30) : const Color(0xFF9A8AA1),
            fontSize: 11,
            fontWeight: FontWeight.w700,
          )),
        ],
      );
}

class _CheckoutData {
  const _CheckoutData({
    required this.businessName,
    required this.deliveryEnabled,
    required this.deliveryLatitude,
    required this.deliveryLongitude,
    required this.minimumOrder,
    required this.profileName,
    required this.profilePhone,
    required this.zones,
    required this.addresses,
    required this.defaultAddress,
    required this.availableCoupons,
  });
  final String businessName;
  final bool deliveryEnabled;
  final double deliveryLatitude;
  final double deliveryLongitude;
  final double minimumOrder;
  final String profileName;
  final String profilePhone;
  final List<_DeliveryZone> zones;
  final List<Map<String, dynamic>> addresses;
  final Map<String, dynamic>? defaultAddress;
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
  String get key => '${city.trim().toLowerCase()}|${district.trim().toLowerCase()}';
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
        neighborhoods: (json['neighborhoods'] as List? ?? const []).map((item) => item.toString()).toList(),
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
  Widget build(BuildContext context) => Row(
        children: [
          Text(label,
              style: TextStyle(
                  color: emphasize
                      ? const Color(0xFF281A30)
                      : const Color(0xFF796D82),
                  fontWeight: emphasize ? FontWeight.w900 : FontWeight.w500)),
          const Spacer(),
          Text(
            '${value.toStringAsFixed(2)} ₺',
            style: TextStyle(
                color: const Color(0xFF281A30),
                fontSize: emphasize ? 20 : 14,
                fontWeight: emphasize ? FontWeight.w900 : FontWeight.w700),
          ),
        ],
      );
}

class OrderSuccessPage extends StatelessWidget {
  const OrderSuccessPage({required this.orderNumber, this.couponCode = '', this.couponDiscount = 0, super.key});
  final String orderNumber;
  final String couponCode;
  final double couponDiscount;

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.check_circle_rounded,
                      color: Color(0xFF5C3768), size: 76),
                  const SizedBox(height: 18),
                  const Text('Siparişin alındı!',
                      style: TextStyle(
                          color: Color(0xFF281A30),
                          fontSize: 25,
                          fontWeight: FontWeight.w900)),
                  const SizedBox(height: 8),
                  Text(
                    orderNumber.isEmpty
                        ? 'İşletme siparişini onayladığında durumunu takip edebilirsin.'
                        : 'Sipariş numaran: #$orderNumber',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        color: Color(0xFF796D82), height: 1.5),
                  ),
                  if (couponDiscount > 0) ...[
                    const SizedBox(height: 8),
                    Text(
                      couponCode + ' kuponu ile ' + couponDiscount.toStringAsFixed(2) + ' ₺ indirim kazandın.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Color(0xFF5C3768), fontWeight: FontWeight.w700),
                    ),
                  ],
                  const SizedBox(height: 22),
                  FilledButton(
                    onPressed: () =>
                        Navigator.of(context).popUntil((route) => route.isFirst),
                    child: const Text('Ana sayfaya dön'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}
