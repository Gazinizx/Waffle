import 'package:material_ui/material_ui.dart';

import '../../core/presentation.dart';

import '../../core/backend.dart';
import '../auth/contact_validation.dart';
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
        .select(
          'id,label,recipient_name,phone,city,district,neighborhood,address_line,latitude,longitude,is_default',
        )
        .eq('user_id', user.id)
        .order('is_default', ascending: false)
        .order('created_at', ascending: false);
    return rows.map((row) => Map<String, dynamic>.from(row)).toList();
  }

  Future<void> _refresh() async {
    if (!mounted) return;
    setState(() {
      _addressesFuture = _loadAddresses();
    });
    await _addressesFuture.then<void>((_) {}, onError: (Object _) {});
  }

  Future<void> _editAddress([Map<String, dynamic>? address]) async {
    final user = Backend.client.auth.currentUser;
    if (user == null) return;
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _AddressEditor(address: address, userId: user.id),
    );
    if (saved != true) return;
    DeliveryAvailability.notifyAddressChanged();
    await _refresh();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Adres ve harita konumu kaydedildi.')),
      );
    }
  }

  Future<void> _makeDefault(String id) async {
    try {
      await Backend.client.rpc(
        'set_customer_default_address',
        params: {'p_address_id': id},
      );
      await _refresh();
      DeliveryAvailability.notifyAddressChanged();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Varsayılan adres değiştirilemedi. Lütfen tekrar dene.',
            ),
          ),
        );
      }
    }
  }

  Future<void> _deleteAddress(Map<String, dynamic> address) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        scrollable: true,
        title: const DialogHeading(
          Icons.wrong_location_outlined,
          Text('Adres silinsin mi?'),
          caution: true,
        ),
        content: Text(
          '${address['label']} adresini silmek istediğine emin misin?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Sil'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    try {
      await Backend.client
          .from('customer_addresses')
          .delete()
          .eq('id', address['id'] as String);
      if (address['is_default'] == true) {
        final user = Backend.client.auth.currentUser!;
        final remaining = await Backend.client
            .from('customer_addresses')
            .select('id')
            .eq('user_id', user.id)
            .order('created_at');
        if (remaining.isNotEmpty) {
          await Backend.client.rpc(
            'set_customer_default_address',
            params: {'p_address_id': remaining.first['id']},
          );
        }
      }
      await _refresh();
      DeliveryAvailability.notifyAddressChanged();
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Adres silindi.')));
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Adres silinemedi. Lütfen tekrar dene.'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      backgroundColor: const Color(0xFFFFF8F5),
      elevation: 0,
      scrolledUnderElevation: 0,
      title: const Text(
        'Adreslerim',
        style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: -.4),
      ),
      actions: [
        IconButton(
          tooltip: 'Yenile',
          onPressed: _refresh,
          icon: const Icon(Icons.refresh_rounded),
        ),
      ],
    ),
    floatingActionButton: FutureBuilder<List<Map<String, dynamic>>>(
      future: _addressesFuture,
      builder: (context, snapshot) => snapshot.data?.isNotEmpty == true
          ? FloatingActionButton.extended(
              onPressed: () => _editAddress(),
              backgroundColor: const Color(0xFFB62651),
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add_location_alt_outlined),
              label: const Text('Adres ekle'),
            )
          : const SizedBox.shrink(),
    ),
    body: Container(
      color: const Color(0xFFFFF8F5),
      child: FutureBuilder<List<Map<String, dynamic>>>(
        future: _addressesFuture,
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
                    Icons.cloud_off_rounded,
                    color: Color(0xFFB62651),
                    size: 42,
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Adresler yüklenemedi.',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                  TextButton(
                    onPressed: _refresh,
                    child: const Text('Yeniden dene'),
                  ),
                ],
              ),
            );
          }
          final addresses = snapshot.data ?? [];
          if (addresses.isEmpty) {
            return Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 92,
                      height: 92,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFFF7EAF1), Color(0xFFFCF1F6)],
                        ),
                        borderRadius: BorderRadius.circular(30),
                      ),
                      child: const Icon(
                        Icons.location_on_rounded,
                        size: 48,
                        color: Color(0xFFB62651),
                      ),
                    ),
                    const SizedBox(height: 18),
                    const Text(
                      'Teslimat adresin henüz yok',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Color(0xFF40202D),
                        fontSize: 19,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 7),
                    const Text(
                      'İlk adresini ekle, haritada konumunu işaretle ve siparişlerini kolayca teslim al.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Color(0xFF766A78), height: 1.45),
                    ),
                    const SizedBox(height: 18),
                    FilledButton.icon(
                      onPressed: () => _editAddress(),
                      icon: const Icon(Icons.add_location_alt_rounded),
                      label: const Text('İlk adresimi ekle'),
                    ),
                  ],
                ),
              ),
            );
          }
          return ListView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 110),
            children: [
              Container(
                padding: const EdgeInsets.all(17),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(22),
                  gradient: const LinearGradient(
                    colors: [Color(0xFF64263F), Color(0xFFB62651)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: Row(
                  children: [
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'TESLİMAT NOKTALARIN',
                            style: TextStyle(
                              color: Color(0xFFF7EAF1),
                              fontSize: 11,
                              letterSpacing: 1.1,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          SizedBox(height: 6),
                          Text(
                            'Yakınındaki işletmeler varsayılan adresine göre listelenir.',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              height: 1.2,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      width: 54,
                      height: 54,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: .15),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.map_rounded,
                        color: Colors.white,
                        size: 28,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Kayıtlı adreslerin',
                      style: TextStyle(
                        color: Color(0xFF40202D),
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  Text(
                    '${addresses.length} adres',
                    style: const TextStyle(
                      color: Color(0xFFB62651),
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              for (final address in addresses)
                Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(15),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: address['is_default'] == true
                          ? const Color(0xFFB62651)
                          : const Color(0xFFE9DDE7),
                    ),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x1017131C),
                        blurRadius: 20,
                        offset: Offset(0, 7),
                      ),
                    ],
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
                              color: const Color(0xFFFCF1F6),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Icon(
                              (address['label'] as String)
                                      .toLowerCase()
                                      .contains('iş')
                                  ? Icons.work_rounded
                                  : Icons.home_rounded,
                              color: const Color(0xFFB62651),
                              size: 21,
                            ),
                          ),
                          const SizedBox(width: 11),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  address['label'] as String,
                                  style: const TextStyle(
                                    color: Color(0xFF40202D),
                                    fontSize: 15,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                                Text(
                                  '${address['recipient_name']} · ${address['phone']}',
                                  style: const TextStyle(
                                    color: Color(0xFF766A78),
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (address['is_default'] == true)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFEEE7F2),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.check_circle_rounded,
                                    size: 13,
                                    color: Color(0xFF64263F),
                                  ),
                                  SizedBox(width: 4),
                                  Text(
                                    'Varsayılan',
                                    style: TextStyle(
                                      color: Color(0xFF64263F),
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 13),
                      Text(
                        '${address['city']} · ${address['district']} · ${address['neighborhood']}',
                        style: const TextStyle(
                          color: Color(0xFF443448),
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        address['address_line'] as String,
                        style: const TextStyle(
                          color: Color(0xFF766A78),
                          fontSize: 12,
                          height: 1.35,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Icon(
                            address['latitude'] == null
                                ? Icons.location_off_outlined
                                : Icons.gps_fixed_rounded,
                            size: 15,
                            color: address['latitude'] == null
                                ? const Color(0xFFB62651)
                                : const Color(0xFF64263F),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              address['latitude'] == null
                                  ? 'Harita konumu eksik · düzenleyip seç'
                                  : 'Harita konumu kayıtlı',
                              style: const TextStyle(
                                fontSize: 12,
                                color: Color(0xFF766A78),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 10),
                        child: Divider(height: 1, color: Color(0xFFE9DDE7)),
                      ),
                      Wrap(
                        spacing: 4,
                        runSpacing: 4,
                        children: [
                          TextButton.icon(
                            onPressed: () => _editAddress(address),
                            icon: const Icon(Icons.edit_outlined, size: 17),
                            label: const Text('Düzenle'),
                          ),
                          if (address['is_default'] != true)
                            TextButton.icon(
                              onPressed: () =>
                                  _makeDefault(address['id'] as String),
                              icon: const Icon(
                                Icons.check_circle_outline_rounded,
                                size: 17,
                              ),
                              label: const Text('Varsayılan yap'),
                            ),
                          TextButton.icon(
                            onPressed: () => _deleteAddress(address),
                            style: TextButton.styleFrom(
                              foregroundColor: const Color(0xFFB62651),
                            ),
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              size: 17,
                            ),
                            label: const Text('Sil'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    ),
  );
}

class _AddressEditor extends StatefulWidget {
  const _AddressEditor({required this.address, required this.userId});

  final Map<String, dynamic>? address;
  final String userId;

  @override
  State<_AddressEditor> createState() => _AddressEditorState();
}

class _AddressEditorState extends State<_AddressEditor> {
  final _form = GlobalKey<FormState>();
  final _draft = <String, dynamic>{};
  late double? _latitude = (widget.address?['latitude'] as num?)?.toDouble();
  late double? _longitude = (widget.address?['longitude'] as num?)?.toDouble();
  bool _saving = false;
  String? _error;

  bool get _hasLocation => _latitude != null && _longitude != null;

  Future<void> _pickLocation() async {
    FocusScope.of(context).unfocus();
    final point = await MapLocationPicker.pick(
      context,
      latitude: _latitude,
      longitude: _longitude,
    );
    if (point == null || !mounted) return;
    setState(() {
      _latitude = point.latitude;
      _longitude = point.longitude;
      _error = null;
    });
  }

  Future<void> _save() async {
    if (_saving) return;
    FocusScope.of(context).unfocus();
    final invalid = _form.currentState!.validateGranularly();
    if (invalid.isNotEmpty) {
      final first = invalid.first;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (first.mounted) {
          Scrollable.ensureVisible(
            first.context,
            alignment: .25,
            duration: const Duration(milliseconds: 200),
          );
        }
      });
      return;
    }
    if (!_hasLocation) {
      await _pickLocation();
      return;
    }
    _form.currentState!.save();
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final client = Backend.client;
      if (client.auth.currentUser?.id != widget.userId) {
        throw StateError('Oturum değişti.');
      }
      final payload = {
        ..._draft,
        'latitude': _latitude,
        'longitude': _longitude,
      };
      final table = client.from('customer_addresses');
      if (widget.address == null) {
        final existing = await table
            .select('id')
            .eq('user_id', widget.userId)
            .eq('is_default', true)
            .limit(1);
        await table.insert({
          ...payload,
          'user_id': widget.userId,
          'is_default': existing.isEmpty,
        });
      } else {
        await table
            .update(payload)
            .eq('user_id', widget.userId)
            .eq('id', widget.address!['id'] as String)
            .select('id')
            .single();
      }
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = 'Adres kaydı doğrulanamadı. Bilgilerini ve bağlantını kontrol et.';
        });
      }
    }
  }

  Widget _field(
    String key,
    String label,
    IconData icon, {
    int? limit,
    String? hint,
    String? autofill,
  }) {
    final phone = key == 'phone';
    final street = key == 'address_line';
    return Padding(
      padding: const EdgeInsets.only(bottom: 13),
      child: TextFormField(
        initialValue:
            widget.address?[key] as String? ?? (key == 'label' ? 'Ev' : null),
        textCapitalization: street
            ? TextCapitalization.sentences
            : TextCapitalization.words,
        autofillHints: autofill == null ? null : [autofill],
        enabled: !_saving,
        maxLines: street ? 3 : 1,
        textInputAction: street ? TextInputAction.done : TextInputAction.next,
        keyboardType: phone
            ? TextInputType.phone
            : street
            ? TextInputType.streetAddress
            : TextInputType.text,
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          hintMaxLines: 2,
          errorMaxLines: 3,
          alignLabelWithHint: street,
          prefixIcon: Icon(icon),
        ),
        validator: (value) {
          final text = value?.trim() ?? '';
          if (text.isEmpty) return '$label gerekli';
          if (limit != null && text.runes.length > limit) {
            return 'En fazla $limit karakter gir.';
          }
          if (phone && !validContactPhone(text)) {
            return 'Geçerli bir telefon numarası gir.';
          }
          if (street && text.length < 5) {
            return 'Sokak, bina ve daire numarasını yaz.';
          }
          return null;
        },
        onSaved: (value) => _draft[key] = value!.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving,
    child: AlertDialog(
      scrollable: true,
      insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      title: DialogHeading(
        Icons.location_on_outlined,
        Text(widget.address == null ? 'Yeni adres ekle' : 'Adresi düzenle'),
      ),
      content: SizedBox(
        width: 454,
        child: AutofillGroup(
          child: Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Material(
                  color: _hasLocation
                      ? const Color(0xFFEAF6ED)
                      : const Color(0xFFFFE8EF),
                  borderRadius: BorderRadius.circular(18),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: _saving ? null : _pickLocation,
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          Icon(
                            _hasLocation
                                ? Icons.check_circle_outline_rounded
                                : Icons.add_location_alt_outlined,
                            color: _hasLocation
                                ? const Color(0xFF25613A)
                                : const Color(0xFFB62651),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _hasLocation
                                      ? 'Konumu değiştir'
                                      : 'Haritadan konum seç',
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  _hasLocation
                                      ? '${_latitude!.toStringAsFixed(5)}, ${_longitude!.toStringAsFixed(5)}'
                                      : 'Teslimat yapılacak bina girişini işaretle.',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    height: 1.3,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Icon(Icons.chevron_right_rounded),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                const Text(
                  'Alıcı bilgileri',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 12),
                _field(
                  'label',
                  'Adres adı',
                  Icons.bookmark_outline_rounded,
                  limit: 40,
                  hint: 'Ev, iş veya diğer',
                ),
                _field(
                  'recipient_name',
                  'Teslim alacak kişi',
                  Icons.person_outline,
                  limit: 100,
                  autofill: AutofillHints.name,
                ),
                _field(
                  'phone',
                  'Telefon',
                  Icons.phone_outlined,
                  limit: 24,
                  autofill: AutofillHints.telephoneNumber,
                ),
                const SizedBox(height: 6),
                const Text(
                  'Teslimat adresi',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 12),
                _field('city', 'İl', Icons.location_city_outlined, limit: 80),
                _field('district', 'İlçe', Icons.map_outlined, limit: 80),
                _field('neighborhood', 'Mahalle', Icons.near_me_outlined),
                _field(
                  'address_line',
                  'Açık adres',
                  Icons.signpost_outlined,
                  limit: 500,
                  hint: 'Cadde, sokak, bina ve daire no',
                ),
                if (_error != null)
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      _error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context, false),
          child: const Text('Vazgeç'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(
            _saving
                ? 'Kaydediliyor…'
                : _hasLocation
                ? 'Kaydet'
                : 'Konum seç',
          ),
        ),
      ],
    ),
  );
}
