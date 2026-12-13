import 'package:material_ui/material_ui.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/backend.dart';

class AuthPage extends StatefulWidget {
  const AuthPage({super.key});

  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _isRegister = false;
  String _accountType = 'customer';
  bool _busy = false;
  bool _obscurePassword = true;
  bool _confirmationPending = false;

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _busy = true);

    try {
      if (_isRegister) {
        final response = await Backend.client.auth.signUp(
          email: _emailController.text.trim(),
          password: _passwordController.text,
          emailRedirectTo: Backend.authRedirectUrl,
          data: {
            'full_name': _nameController.text.trim(),
            'phone': _phoneController.text.trim(),
            // UI onboarding preference only; authorization always comes from database membership.
            'account_type': _accountType,
          },
        );

        if (!mounted) return;
        if (response.session == null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(_accountType == 'business'
                  ? 'E-postanı doğrula. Giriş yaptığında işletme başvurunu tamamlayabileceksin.'
                  : 'Hesabını doğrulamak için e-postanı kontrol et.'),
            ),
          );
          setState(() {
            _isRegister = false;
            _confirmationPending = true;
          });
        } else {
          Navigator.of(context).pop(true);
        }
      } else {
        await Backend.client.auth.signInWithPassword(
          email: _emailController.text.trim(),
          password: _passwordController.text,
        );
        if (mounted) {
          setState(() => _confirmationPending = false);
          Navigator.of(context).pop(true);
        }
      }
    } on AuthException catch (error) {
      if (mounted) {
        if (error.code == 'email_not_confirmed' ||
            error.message.toLowerCase().contains('email not confirmed')) {
          setState(() => _confirmationPending = true);
        }
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(_localizedAuthError(error))),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('İşlem sırasında bir hata oluştu.')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _sendPasswordReset() async {
    final email = _emailController.text.trim();
    if (email.isEmpty || !email.contains('@')) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Önce kayıtlı e-posta adresini gir.')),
      );
      return;
    }

    setState(() => _busy = true);
    try {
      await Backend.client.auth.resetPasswordForEmail(
        email,
        redirectTo: Backend.authRedirectUrl,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Şifre yenileme bağlantısı e-posta adresine gönderildi.'),
        ),
      );
    } on AuthException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(_localizedAuthError(error))),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Şifre yenileme isteği gönderilemedi.')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resendConfirmation() async {
    final email = _emailController.text.trim();
    if (email.isEmpty || !email.contains('@')) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Geçerli e-posta adresini gir.')),
      );
      return;
    }

    setState(() => _busy = true);
    try {
      await Backend.client.auth.resend(
        type: OtpType.signup,
        email: email,
        emailRedirectTo: Backend.authRedirectUrl,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Doğrulama bağlantısını yeniden gönderdik. Gelen kutunu ve spam klasörünü kontrol et.')),
      );
    } on AuthException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(_localizedAuthError(error))),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Doğrulama e-postası gönderilemedi. Biraz sonra tekrar dene.')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_isRegister ? 'Hesap oluştur' : 'Giriş yap')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(22),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    height: 132,
                    child: SvgPicture.asset(
                      'assets/brand/tatli_krizim.svg',
                      fit: BoxFit.contain,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _isRegister ? 'Tatlı Krizim’e katıl' : 'Tekrar hoş geldin',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Color(0xFF17131C),
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 24),
                  if (_isRegister) ...[
                    const Text(
                      'Nasıl kayıt olmak istiyorsun?',
                      style: TextStyle(
                        color: Color(0xFF17131C),
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 10,
                      children: [
                        ChoiceChip(
                          avatar: const Icon(Icons.shopping_bag_outlined, size: 18),
                          label: const Text('Müşteri'),
                          selected: _accountType == 'customer',
                          onSelected: (selected) {
                            if (selected) setState(() => _accountType = 'customer');
                          },
                        ),
                        ChoiceChip(
                          avatar: const Icon(Icons.storefront_outlined, size: 18),
                          label: const Text('İşletme'),
                          selected: _accountType == 'business',
                          onSelected: (selected) {
                            if (selected) setState(() => _accountType = 'business');
                          },
                        ),
                      ],
                    ),
                    Text(
                      _accountType == 'business'
                          ? 'İşletme bilgilerini girişten sonra tamamlayacaksın. Mağazan ana yönetici onayından sonra açılır.'
                          : 'Ürünleri keşfet, sipariş ver ve siparişlerini takip et.',
                      style: const TextStyle(color: Color(0xFF766A78), fontSize: 12, height: 1.4),
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _nameController,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Ad soyad',
                        prefixIcon: Icon(Icons.person_outline),
                        border: OutlineInputBorder(),
                      ),
                      validator: (value) => value == null || value.trim().isEmpty
                          ? 'Ad soyad gerekli'
                          : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _phoneController,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(
                        labelText: 'Telefon',
                        prefixIcon: Icon(Icons.phone_outlined),
                        border: OutlineInputBorder(),
                      ),
                      validator: (value) => value == null || value.trim().length < 10
                          ? 'Geçerli bir telefon gir'
                          : null,
                    ),
                    const SizedBox(height: 12),
                  ],
                  TextFormField(
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: 'E-posta',
                      prefixIcon: Icon(Icons.email_outlined),
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) => value == null || !value.contains('@')
                        ? 'Geçerli bir e-posta gir'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _passwordController,
                    obscureText: _obscurePassword,
                    decoration: InputDecoration(
                      labelText: 'Şifre',
                      prefixIcon: const Icon(Icons.lock_outline),
                      border: const OutlineInputBorder(),
                      suffixIcon: IconButton(
                        onPressed: () => setState(
                          () => _obscurePassword = !_obscurePassword,
                        ),
                        icon: Icon(
                          _obscurePassword
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                        ),
                      ),
                    ),
                    validator: (value) => value == null || value.length < 8
                        ? 'Şifre en az 8 karakter olmalı'
                        : null,
                  ),
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: _busy ? null : _submit,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      child: Text(
                        _busy
                            ? 'Lütfen bekle...'
                            : _isRegister
                                ? 'Hesap oluştur'
                                : 'Giriş yap',
                      ),
                    ),
                  ),
                  if (!_isRegister)
                    TextButton(
                      onPressed: _busy ? null : _sendPasswordReset,
                      child: const Text('Şifremi unuttum'),
                    ),
                  if (!_isRegister && _confirmationPending)
                    TextButton.icon(
                      onPressed: _busy ? null : _resendConfirmation,
                      icon: const Icon(Icons.mark_email_unread_outlined),
                      label: const Text('Doğrulama e-postasını tekrar gönder'),
                    ),
                  TextButton(
                    onPressed: _busy
                        ? null
                        : () => setState(() => _isRegister = !_isRegister),
                    child: Text(
                      _isRegister
                          ? 'Zaten hesabın var mı? Giriş yap'
                          : 'Hesabın yok mu? Kayıt ol',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

String _localizedAuthError(AuthException error) {
  final code = error.code?.toLowerCase() ?? '';
  final message = error.message.toLowerCase();

  if (code == 'invalid_credentials' ||
      message.contains('invalid login credentials') ||
      message.contains('invalid email or password')) {
    return 'E-posta veya şifre hatalı. Bilgilerini kontrol edip tekrar dene.';
  }
  if (code == 'email_not_confirmed' ||
      message.contains('email not confirmed')) {
    return 'Giriş yapmadan önce e-posta adresini doğrulamalısın.';
  }
  if (message.contains('user already registered') ||
      message.contains('already registered')) {
    return 'Bu e-posta adresiyle zaten bir hesap var. Giriş yapmayı dene.';
  }
  if (message.contains('password should be at least') ||
      code == 'weak_password') {
    return 'Şifre en az 8 karakter olmalı.';
  }
  if (code == 'email_address_not_authorized' ||
      message.contains('email address not authorized')) {
    return 'E-posta gönderimi henüz yapılandırılmamış. Biraz sonra tekrar dene veya destekle iletişime geç.';
  }
  if (code == 'over_email_send_rate_limit' ||
      message.contains('rate limit') ||
      message.contains('email rate limit')) {
    return 'Çok sık e-posta isteği gönderildi. Birkaç dakika bekleyip tekrar dene.';
  }
  if (code == 'otp_expired' || message.contains('expired')) {
    return 'Bu bağlantının süresi dolmuş. Yeni bir doğrulama veya şifre yenileme bağlantısı iste.';
  }
  if (code == 'email_address_invalid' || message.contains('invalid email')) {
    return 'E-posta adresi geçersiz görünüyor. Kontrol edip tekrar dene.';
  }
  return 'Giriş veya kayıt işlemi tamamlanamadı. İnternet bağlantını kontrol edip tekrar dene.';
}
