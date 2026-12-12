import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/backend.dart';

class PasswordRecoveryPage extends StatefulWidget {
  const PasswordRecoveryPage({super.key});

  @override
  State<PasswordRecoveryPage> createState() => _PasswordRecoveryPageState();
}

class _PasswordRecoveryPageState extends State<PasswordRecoveryPage> {
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;
  bool _obscure = true;

  @override
  void dispose() {
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final password = _password.text;
    if (password.length < 8 || password != _confirm.text) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Şifreler eşleşmeli ve en az 8 karakter olmalı.')),
      );
      return;
    }
    setState(() => _busy = true);
    try {
      await Backend.client.auth.updateUser(UserAttributes(password: password));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Şifren başarıyla güncellendi.')),
      );
      Navigator.of(context).popUntil((route) => route.isFirst);
    } on AuthException catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_recoveryError(error))),
      );
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Şifre güncellenemedi. Bağlantıyı kontrol edip tekrar dene.')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Yeni şifre belirle')),
    body: Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Icon(Icons.lock_reset_rounded, size: 58, color: Color(0xFFD9AD65)),
            const SizedBox(height: 14),
            const Text(
              'Yeni şifreni oluştur',
              textAlign: TextAlign.center,
              style: TextStyle(color: Color(0xFF17131C), fontSize: 22, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 22),
            TextField(
              controller: _password,
              obscureText: _obscure,
              decoration: InputDecoration(
                labelText: 'Yeni şifre',
                border: const OutlineInputBorder(),
                suffixIcon: IconButton(
                  onPressed: () => setState(() => _obscure = !_obscure),
                  icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _confirm,
              obscureText: _obscure,
              decoration: const InputDecoration(labelText: 'Yeni şifre tekrar', border: OutlineInputBorder()),
              onSubmitted: (_) => _busy ? null : _save(),
            ),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: _busy ? null : _save,
              child: Text(_busy ? 'Kaydediliyor...' : 'Şifremi güncelle'),
            ),
          ],
        ),
      ),
    ),
  );
}

String _recoveryError(AuthException error) {
  final code = error.code?.toLowerCase() ?? '';
  final message = error.message.toLowerCase();
  if (code == 'otp_expired' || message.contains('expired') || message.contains('invalid token')) {
    return 'Şifre yenileme bağlantısı geçersiz veya süresi dolmuş. Giriş ekranından yeni bağlantı iste.';
  }
  if (code == 'weak_password' || message.contains('password should be at least')) {
    return 'Şifre en az 8 karakter olmalı.';
  }
  return 'Şifre güncellenemedi. Yeni bir bağlantı isteyip tekrar dene.';
}
