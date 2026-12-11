import 'package:material_ui/material_ui.dart';

import '../../core/backend.dart';
import '../../core/delivery_availability.dart';
import 'map_location_picker.dart';

class AddressBookPage extends StatefulWidget {
  const AddressBookPage({super.key});

  @override
  State<AddressBookPage> createState() => _AddressBookPageState();
}

class _AddressBookPageState extends State<AddressBookPage> {
  late Future<List<Map<String, dynamic>>> _addressesFuture;

  @override
  void initState() {
    super.initState();
    _addressesFuture = _loadAddresses();
  }

  Future<List<Map<String, dynamic>>> _loadAddresses() async {
    final user = Backend.client.auth.currentUser;
    if (user == null) return [];
    final rows = await Backend.client
        .from('customer_addresses')
        .select('id,label,recipient_name,phone,city,district,neighborhood,address_line,latitude,longitude,is_default')
        .eq('user_id', user.id)
        .order('is_default', ascending: false)
        .order('created_at', ascending: false);
    return rows.map((row) => Map<String, dynamic>.from(row)).toList();
  }

  Future<void> _refresh() async {
    setState(() => _addressesFuture = _loadAddresses());
    await _addressesFuture;
  }

  Future<void> _editAddress([Map<String, dynamic>? address]) async {
    final label = TextEditingController(text: address?['label'] as String? ?? 'Ev');
    final name = TextEditingController(text: address?['recipient_name'] as String? ?? '');
    final phone = TextEditingController(text: address?['phone'] as String? ?? '');
    final city = TextEditingController(text: address?['city'] as String? ?? '');
    final district = TextEditingController(text: address?['district'] as String? ?? '');
    final neighborhood = TextEditingController(text: address?['neighborhood'] as String? ?? '');
    final line = TextEditingController(text: address?['address_line'] as String? ?? '');
    final formKey = GlobalKey<FormState>();
    double? latitude = (address?['latitude'] as num?)?.toDouble();
    double? longitude = (address?['longitude'] as num?)?.toDouble();

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFFFFFBFD),
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
          titlePadding: const EdgeInsets.fromLTRB(22, 22, 22, 8),
          contentPadding: const EdgeInsets.fromLTRB(22, 8, 22, 4),
          actionsPadding: const EdgeInsets.fromLTRB(18, 4, 18, 16),
          title: Row(children: [
            Container(width: 42, height: 42, decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFF59345F), Color(0xFFB85A91)]),
              borderRadius: BorderRadius.circular(14)),
              child: const Icon(Icons.location_on_rounded, color: Colors.white, size: 22)),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(address == null ? 'Yeni adres ekle' : 'Adresi düzenle',
                style: const TextStyle(color: Color(0xFF241B28), fontSize: 19, fontWeight: FontWeight.w900)),
              const SizedBox(height: 2),
              const Text('Teslimat bilgilerini eksiksiz doldur.',
                style: TextStyle(color: Color(0xFF887B89), fontSize: 11, fontWeight: FontWeight.w500)),
            ])),
          ]),
          content: Theme(
            data: Theme.of(dialogContext).copyWith(
              inputDecorationTheme: InputDecorationTheme(
                filled: true,
                fillColor: const Color(0xFFFCF7FA),
                contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 16),
                labelStyle: const TextStyle(color: Color(0xFF766A78), fontSize: 12, fontWeight: FontWeight.w600),
                prefixIconColor: const Color(0xFFB85A91),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: Color(0xFFE9DDE7))),
                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: Color(0xFFB85A91), width: 1.6)),
              ),
            ),
            child: SizedBox(
              width: 460,
              child: Form(
                key: formKey,
                child: SingleChildScrollView(
                  child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(colors: [Color(0xFF59345F), Color(0xFFB85A91)]),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Row(children: [
                        Container(width: 42, height: 42,
                          decoration: BoxDecoration(color: Colors.white.withValues(alpha: .16), borderRadius: BorderRadius.circular(14)),
                          child: const Icon(Icons.location_on_rounded, color: Colors.white)),
                        const SizedBox(width: 11),
                        const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('Teslimat konumun', style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w900)),
                          SizedBox(height: 3),
                          Text('Siparişinin doğru adrese ulaşması için haritada işaretle.',
                            style: TextStyle(color: Color(0xFFF8EAF2), fontSize: 10, height: 1.3)),
                        ])),
                      ]),
                    ),
                    const SizedBox(height: 16),
                    const Text('ADRES BİLGİLERİ', style: TextStyle(color: Color(0xFF59345F), fontSize: 10, letterSpacing: 1.1, fontWeight: FontWeight.w900)),
                    const SizedBox(height: 9),
                    TextFormField(controller: label, textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(labelText: 'Adres adı · Ev, İş, Diğer', prefixIcon: Icon(Icons.bookmark_outline_rounded)),
                      validator: (v) => v == null || v.trim().isEmpty ? 'Başlık gerekli' : null),
                    const SizedBox(height: 10),
                    TextFormField(controller: name, textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(labelText: 'Teslim alacak kişi', prefixIcon: Icon(Icons.person_outline_rounded)),
                      validator: (v) => v == null || v.trim().isEmpty ? 'Ad soyad gerekli' : null),
                    const SizedBox(height: 10),
                    TextFormField(controller: phone, keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(labelText: 'Telefon numarası', prefixIcon: Icon(Icons.phone_outlined)),
                      validator: (v) => v == null || v.trim().length < 10 ? 'Geçerli telefon gerekli' : null),
                    const SizedBox(height: 17),
                    const Text('AÇIK ADRES', style: TextStyle(color: Color(0xFF59345F), fontSize: 10, letterSpacing: 1.1, fontWeight: FontWeight.w900)),
                    const SizedBox(height: 9),
                    TextFormField(controller: city, textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(labelText: 'İl', prefixIcon: Icon(Icons.location_city_outlined)),
                      validator: (v) => v == null || v.trim().isEmpty ? 'İl gerekli' : null),
                    const SizedBox(height: 10),
                    TextFormField(controller: district, textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(labelText: 'İlçe', prefixIcon: Icon(Icons.map_outlined)),
                      validator: (v) => v == null || v.trim().isEmpty ? 'İlçe gerekli' : null),
                    const SizedBox(height: 10),
                    TextFormField(controller: neighborhood, textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(labelText: 'Mahalle', prefixIcon: Icon(Icons.near_me_outlined)),
                      validator: (v) => v == null || v.trim().isEmpty ? 'Mahalle gerekli' : null),
                    const SizedBox(height: 10),
                    TextFormField(controller: line, maxLines: 2, textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(labelText: 'Cadde, sokak, bina ve daire no', prefixIcon: Icon(Icons.signpost_outlined), alignLabelWithHint: true),
                      validator: (v) => v == null || v.trim().length < 5 ? 'Açık adres gerekli' : null),
                    const SizedBox(height: 14),
                    InkWell(
                      borderRadius: BorderRadius.circular(17),
                      onTap: () async {
                        final point = await MapLocationPicker.pick(dialogContext, latitude: latitude, longitude: longitude);
                        if (point != null) setDialogState(() { latitude = point.latitude; longitude = point.longitude; });
                      },
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: latitude == null ? const Color(0xFFFCF1F6) : const Color(0xFFF1F7F1),
                          borderRadius: BorderRadius.circular(17),
                          border: Border.all(color: latitude == null ? const Color(0xFFE9DDE7) : const Color(0xFFB8D9BF)),
                        ),
                        child: Row(children: [
                          Container(width: 42, height: 42,
                            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(13)),
                            child: Icon(latitude == null ? Icons.add_location_alt_rounded : Icons.check_circle_rounded,
                              color: latitude == null ? const Color(0xFFB85A91) : const Color(0xFF438A54))),
                          const SizedBox(width: 11),
                          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(latitude == null ? 'Haritadan konum seç' : 'Konum başarıyla seçildi',
                              style: const TextStyle(color: Color(0xFF241B28), fontSize: 12, fontWeight: FontWeight.w900)),
                            const SizedBox(height: 3),
                            Text(latitude == null ? 'Teslimat için tam konum zorunludur.' : '${latitude!.toStringAsFixed(5)}, ${longitude!.toStringAsFixed(5)}',
                              style: const TextStyle(color: Color(0xFF766A78), fontSize: 10)),
                          ])),
                          const Icon(Icons.chevron_right_rounded, color: Color(0xFF766A78)),
                        ]),
                      ),
                    ),
                    if (latitude == null)
                      const Padding(padding: EdgeInsets.only(top: 7), child: Text('Sipariş verebilmek için harita konumunu seçmelisin.',
                        style: TextStyle(color: Color(0xFFB85A91), fontSize: 10, fontWeight: FontWeight.w600))),
                  ]),
                ),
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Vazgeç')),
            FilledButton(onPressed: () {
              if (formKey.currentState!.validate() && latitude != null && longitude != null) {
                Navigator.pop(dialogContext, true);
              }
            }, child: const Text('Kaydet')),
          ],
        ),
      ),
    );

    if (saved == true) {
      try {
        final payload = {
          'label': label.text.trim(),
          'recipient_name': name.text.trim(),
          'phone': phone.text.trim(),
          'city': city.text.trim(),
          'district': district.text.trim(),
          'neighborhood': neighborhood.text.trim(),
          'address_line': line.text.trim(),
          'latitude': latitude,
          'longitude': longitude,
        };
        if (address == null) {
          final user = Backend.client.auth.currentUser!;
          final rows = await Backend.client.from('customer_addresses')
              .select('id').eq('user_id', user.id);
          final isFirst = rows.isEmpty;
          final inserted = await Backend.client.from('customer_addresses')
              .insert({...payload, 'user_id': user.id, 'is_default': isFirst})
              .select('id').single();
          if (isFirst) {
            await Backend.client.rpc('set_customer_default_address',
                params: {'p_address_id': inserted['id']});
          }
        } else {
          await Backend.client.from('customer_addresses')
              .update(payload).eq('id', address['id'] as String);
        }
        await _refresh();
      DeliveryAvailability.notifyAddressChanged();
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Adres ve harita konumu kaydedildi.')),
        );
      } catch (error) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Adres kaydedilemedi: $error')),
        );
      }
    }
    label.dispose();
    name.dispose();
    phone.dispose();
    city.dispose();
    district.dispose();
    neighborhood.dispose();
    line.dispose();
  }

  Future<void> _makeDefault(String id) async {
    try {
      await Backend.client.rpc('set_customer_default_address', params: {'p_address_id': id});
      await _refresh();
      DeliveryAvailability.notifyAddressChanged();
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Varsayılan adres değiştirilemedi: $error')),
      );
    }
  }

  Future<void> _deleteAddress(Map<String, dynamic> address) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Adresi sil?'),
        content: Text('${address['label']} adresini silmek istediğine emin misin?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Sil')),
        ],
      ),
    );
    if (confirm != true) return;
    try {
      await Backend.client.from('customer_addresses').delete().eq('id', address['id'] as String);
      if (address['is_default'] == true) {
        final user = Backend.client.auth.currentUser!;
        final remaining = await Backend.client.from('customer_addresses')
            .select('id').eq('user_id', user.id).order('created_at');
        if (remaining.isNotEmpty) {
          await Backend.client.rpc('set_customer_default_address',
              params: {'p_address_id': remaining.first['id']});
        }
      }
      await _refresh();
      DeliveryAvailability.notifyAddressChanged();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Adres silindi.')),
      );
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Adres silinemedi: $error')),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      backgroundColor: const Color(0xFFFFF9FC),
      elevation: 0,
      scrolledUnderElevation: 0,
      title: const Text('Adreslerim', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: -.4)), 
      actions: [
        IconButton(tooltip: 'Yenile', onPressed: _refresh, icon: const Icon(Icons.refresh_rounded)),
      ],
    ),
    floatingActionButton: FloatingActionButton.extended(
      onPressed: () => _editAddress(),
      backgroundColor: const Color(0xFFB85A91),
      foregroundColor: Colors.white,
      icon: const Icon(Icons.add_location_alt_outlined),
      label: const Text('Adres ekle'),
    ),
    body: Container(
      color: const Color(0xFFFFF9FC),
      child: FutureBuilder<List<Map<String, dynamic>>>(
      future: _addressesFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.cloud_off_rounded, color: Color(0xFFB85A91), size: 42),
            const SizedBox(height: 10),
            const Text('Adresler yüklenemedi.', style: TextStyle(fontWeight: FontWeight.w800)),
            TextButton(onPressed: _refresh, child: const Text('Yeniden dene')),
          ]));
        }
        final addresses = snapshot.data ?? [];
        if (addresses.isEmpty) {
          return Center(child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Container(width: 92, height: 92,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [Color(0xFFF7EAF1), Color(0xFFFCF1F6)]),
                  borderRadius: BorderRadius.circular(30)),
                child: const Icon(Icons.location_on_rounded, size: 48, color: Color(0xFFB85A91))),
              const SizedBox(height: 18),
              const Text('Teslimat adresin henüz yok', textAlign: TextAlign.center,
                style: TextStyle(color: Color(0xFF17131C), fontSize: 19, fontWeight: FontWeight.w900)),
              const SizedBox(height: 7),
              const Text('İlk adresini ekle, haritada konumunu işaretle ve siparişlerini kolayca teslim al.',
                textAlign: TextAlign.center, style: TextStyle(color: Color(0xFF766A78), height: 1.45)),
              const SizedBox(height: 18),
              FilledButton.icon(onPressed: () => _editAddress(), icon: const Icon(Icons.add_location_alt_rounded),
                label: const Text('İlk adresimi ekle')),
            ]),
          ));
        }
        return ListView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 110),
          children: [
            Container(
              padding: const EdgeInsets.all(17),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                gradient: const LinearGradient(colors: [Color(0xFF59345F), Color(0xFFB85A91)],
                  begin: Alignment.topLeft, end: Alignment.bottomRight),
              ),
              child: Row(children: [
                const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('TESLİMAT NOKTALARIN', style: TextStyle(color: Color(0xFFF7EAF1),
                    fontSize: 9, letterSpacing: 1.3, fontWeight: FontWeight.w900)),
                  SizedBox(height: 6),
                  Text('Adreslerin tek yerde,\nsiparişin bir dokunuş uzağında.',
                    style: TextStyle(color: Colors.white, fontSize: 16, height: 1.2, fontWeight: FontWeight.w900)),
                ])),
                Container(width: 54, height: 54, decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: .15), shape: BoxShape.circle),
                  child: const Icon(Icons.map_rounded, color: Colors.white, size: 28)),
              ]),
            ),
            const SizedBox(height: 16),
            Row(children: [
              const Expanded(child: Text('Kayıtlı adreslerin', style: TextStyle(
                color: Color(0xFF17131C), fontSize: 17, fontWeight: FontWeight.w900))),
              Text('${addresses.length} adres', style: const TextStyle(
                color: Color(0xFFB85A91), fontSize: 11, fontWeight: FontWeight.w800)),
            ]),
            const SizedBox(height: 10),
            for (final address in addresses)
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(15),
                decoration: BoxDecoration(
                  color: Colors.white, borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: address['is_default'] == true
                    ? const Color(0xFFB85A91) : const Color(0xFFE9DDE7)),
                  boxShadow: const [BoxShadow(color: Color(0x1017131C), blurRadius: 20, offset: Offset(0, 7))],
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Container(width: 42, height: 42, decoration: BoxDecoration(
                      color: const Color(0xFFFCF1F6), borderRadius: BorderRadius.circular(14)),
                      child: Icon(
                        (address['label'] as String).toLowerCase().contains('iş')
                          ? Icons.work_rounded : Icons.home_rounded,
                        color: const Color(0xFFB85A91), size: 21)),
                    const SizedBox(width: 11),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(address['label'] as String, style: const TextStyle(
                        color: Color(0xFF17131C), fontSize: 15, fontWeight: FontWeight.w900)),
                      Text(address['recipient_name'] as String, style: const TextStyle(
                        color: Color(0xFF766A78), fontSize: 11)),
                    ])),
                    if (address['is_default'] == true)
                      Container(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                        decoration: BoxDecoration(color: const Color(0xFFEEE7F2), borderRadius: BorderRadius.circular(20)),
                        child: const Row(mainAxisSize: MainAxisSize.min, children: [
                          Icon(Icons.check_circle_rounded, size: 13, color: Color(0xFF59345F)),
                          SizedBox(width: 4),
                          Text('Varsayılan', style: TextStyle(color: Color(0xFF59345F), fontSize: 10, fontWeight: FontWeight.w800)),
                        ])),
                  ]),
                  const SizedBox(height: 13),
                  Text('${address['city']} · ${address['district']} · ${address['neighborhood']}',
                    style: const TextStyle(color: Color(0xFF443448), fontSize: 11, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 4),
                  Text(address['address_line'] as String,
                    style: const TextStyle(color: Color(0xFF766A78), fontSize: 12, height: 1.35)),
                  const SizedBox(height: 10),
                  Row(children: [
                    Icon(address['latitude'] == null ? Icons.location_off_outlined : Icons.gps_fixed_rounded,
                      size: 15, color: address['latitude'] == null ? const Color(0xFFB85A91) : const Color(0xFF59345F)),
                    const SizedBox(width: 6),
                    Expanded(child: Text(
                      address['latitude'] == null ? 'Harita konumu eksik · düzenleyip seç' : 'Harita konumu kayıtlı',
                      style: const TextStyle(fontSize: 10, color: Color(0xFF766A78), fontWeight: FontWeight.w600))),
                  ]),
                  const Padding(padding: EdgeInsets.symmetric(vertical: 10), child: Divider(height: 1, color: Color(0xFFE9DDE7))),
                  Wrap(spacing: 4, runSpacing: 4, children: [
                    TextButton.icon(onPressed: () => _editAddress(address),
                      icon: const Icon(Icons.edit_outlined, size: 17), label: const Text('Düzenle')),
                    if (address['is_default'] != true)
                      TextButton.icon(onPressed: () => _makeDefault(address['id'] as String),
                        icon: const Icon(Icons.check_circle_outline_rounded, size: 17), label: const Text('Varsayılan yap')),
                    TextButton.icon(onPressed: () => _deleteAddress(address),
                      style: TextButton.styleFrom(foregroundColor: const Color(0xFFB85A91)),
                      icon: const Icon(Icons.delete_outline_rounded, size: 17), label: const Text('Sil')),
                  ]),
                ]),
              ),
          ],
        );
      },
    ),
    ),
  );
}
