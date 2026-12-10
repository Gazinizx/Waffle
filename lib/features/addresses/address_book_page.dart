import 'package:material_ui/material_ui.dart';

import '../../core/backend.dart';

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
        .select('id,label,recipient_name,phone,city,district,address_line,is_default')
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
    final line = TextEditingController(text: address?['address_line'] as String? ?? '');
    final formKey = GlobalKey<FormState>();
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(address == null ? 'Yeni adres ekle' : 'Adresi düzenle'),
        content: SizedBox(
          width: 440,
          child: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(controller: label, decoration: const InputDecoration(labelText: 'Adres başlığı (Ev, İş...)'),
                    validator: (v) => v == null || v.trim().isEmpty ? 'Başlık gerekli' : null),
                  TextFormField(controller: name, textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(labelText: 'Teslim alacak kişi'),
                    validator: (v) => v == null || v.trim().isEmpty ? 'Ad soyad gerekli' : null),
                  TextFormField(controller: phone, keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(labelText: 'Telefon'),
                    validator: (v) => v == null || v.trim().length < 10 ? 'Geçerli telefon gerekli' : null),
                  TextFormField(controller: city, textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(labelText: 'İl'),
                    validator: (v) => v == null || v.trim().isEmpty ? 'İl gerekli' : null),
                  TextFormField(controller: district, textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(labelText: 'İlçe'),
                    validator: (v) => v == null || v.trim().isEmpty ? 'İlçe gerekli' : null),
                  TextFormField(controller: line, maxLines: 3,
                    decoration: const InputDecoration(labelText: 'Mahalle, cadde, sokak, bina ve daire no'),
                    validator: (v) => v == null || v.trim().length < 5 ? 'Açık adres gerekli' : null),
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () {
            if (formKey.currentState!.validate()) Navigator.pop(dialogContext, true);
          }, child: const Text('Kaydet')),
        ],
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
          'address_line': line.text.trim(),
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
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Adres kaydedildi.')),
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
    line.dispose();
  }

  Future<void> _makeDefault(String id) async {
    try {
      await Backend.client.rpc('set_customer_default_address', params: {'p_address_id': id});
      await _refresh();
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
    appBar: AppBar(title: const Text('Adreslerim')),
    floatingActionButton: FloatingActionButton.extended(
      onPressed: () => _editAddress(),
      icon: const Icon(Icons.add_location_alt_outlined),
      label: const Text('Adres ekle'),
    ),
    body: FutureBuilder<List<Map<String, dynamic>>>(
      future: _addressesFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('Adresler yüklenemedi.'),
            TextButton(onPressed: _refresh, child: const Text('Yeniden dene')),
          ]));
        }
        final addresses = snapshot.data ?? [];
        if (addresses.isEmpty) {
          return Center(child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.location_on_outlined, size: 58, color: Color(0xFFFF9818)),
              const SizedBox(height: 14),
              const Text('Henüz kayıtlı adresin yok', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              const Text('Siparişlerini daha hızlı tamamlamak için ilk adresini ekle.', textAlign: TextAlign.center),
              const SizedBox(height: 14),
              FilledButton.icon(onPressed: () => _editAddress(), icon: const Icon(Icons.add), label: const Text('İlk adresimi ekle')),
            ]),
          ));
        }
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
          children: [
            const Text('Teslimat adreslerini burada yönetebilirsin.', style: TextStyle(color: Color(0xFFB8A99B))),
            const SizedBox(height: 12),
            for (final address in addresses)
              Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      const Icon(Icons.location_on_outlined, color: Color(0xFFFF9818)),
                      const SizedBox(width: 8),
                      Expanded(child: Text(address['label'] as String, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16))),
                      if (address['is_default'] == true)
                        const Chip(label: Text('Varsayılan'), visualDensity: VisualDensity.compact),
                    ]),
                    const SizedBox(height: 7),
                    Text(address['recipient_name'] as String, style: const TextStyle(fontWeight: FontWeight.w700)),
                    Text(address['phone'] as String),
                    Text('${address['city']} / ${address['district']}'),
                    const SizedBox(height: 4),
                    Text(address['address_line'] as String),
                    const Divider(height: 20),
                    Wrap(spacing: 8, children: [
                      TextButton.icon(onPressed: () => _editAddress(address), icon: const Icon(Icons.edit_outlined), label: const Text('Düzenle')),
                      if (address['is_default'] != true)
                        TextButton.icon(onPressed: () => _makeDefault(address['id'] as String), icon: const Icon(Icons.check_circle_outline), label: const Text('Varsayılan yap')),
                      TextButton.icon(onPressed: () => _deleteAddress(address), icon: const Icon(Icons.delete_outline), label: const Text('Sil')),
                    ]),
                  ]),
                ),
              ),
          ],
        );
      },
    ),
  );
}
