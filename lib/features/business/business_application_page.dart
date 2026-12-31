import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/backend.dart';
import '../auth/contact_validation.dart';

class BusinessApplicationPage extends StatefulWidget {
  const BusinessApplicationPage({super.key});

  @override
  State<BusinessApplicationPage> createState() =>
      _BusinessApplicationPageState();
}

class _BusinessApplicationPageState extends State<BusinessApplicationPage> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _city = TextEditingController(text: 'Kayseri');
  final _district = TextEditingController();
  final _address = TextEditingController();
  final _note = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _city.dispose();
    _district.dispose();
    _address.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !_formKey.currentState!.validate()) return;
    final user = Backend.client.auth.currentUser;
    if (user == null) return;

    setState(() => _busy = true);
    try {
      await Backend.client.from('business_applications').insert({
        'applicant_id': user.id,
        'business_name': _name.text.trim(),
        'contact_phone': _phone.text.trim(),
        'city': _city.text.trim(),
        'district': _district.text.trim(),
        'address': _address.text.trim(),
        'application_note': _note.text.trim().isEmpty
            ? null
            : _note.text.trim(),
      });

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Başvurun alındı. İnceleme sonrası bilgilendirileceksin.',
          ),
        ),
      );
      Navigator.of(context).pop();
    } on PostgrestException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error.code == '23505'
                  ? 'Zaten bir başvurun var.'
                  : 'Başvuru gönderilemedi. Bilgilerini kontrol et.',
            ),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Başvuru gönderilemedi. Tekrar dene.')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('İşletme başvurusu')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Text(
              'Tatlı Krizim’e katıl',
              style: TextStyle(
                color: Color(0xFF40202D),
                fontSize: 23,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Başvurun platform ekibi tarafından incelenir. Onaylandıktan sonra mağazan yayına alınır.',
              style: TextStyle(color: Color(0xFF766A78), height: 1.5),
            ),
            const SizedBox(height: 20),
            _field(_name, 'İşletme adı', Icons.storefront_outlined),
            _field(
              _phone,
              'İşletme telefonu',
              Icons.phone_outlined,
              keyboard: TextInputType.phone,
            ),
            _field(_city, 'İl', Icons.location_city_outlined),
            _field(_district, 'İlçe', Icons.map_outlined),
            _field(
              _address,
              'Açık adres',
              Icons.location_on_outlined,
              maxLines: 2,
            ),
            _field(
              _note,
              'Ek bilgi (isteğe bağlı)',
              Icons.notes_outlined,
              maxLines: 3,
              required: false,
            ),
            const SizedBox(height: 10),
            FilledButton(
              onPressed: _busy ? null : _submit,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Text(_busy ? 'Gönderiliyor...' : 'Başvuruyu gönder'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _field(
    TextEditingController controller,
    String label,
    IconData icon, {
    TextInputType? keyboard,
    int maxLines = 1,
    bool required = true,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: controller,
        keyboardType: keyboard,
        maxLines: maxLines,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon),
          border: const OutlineInputBorder(),
        ),
        validator: (value) =>
            required && (value == null || value.trim().isEmpty)
            ? '$label gerekli'
            : keyboard == TextInputType.phone && !validContactPhone(value)
            ? 'Geçerli bir telefon numarası gir.'
            : null,
      ),
    );
  }
}
