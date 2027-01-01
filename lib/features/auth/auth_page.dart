import 'package:material_ui/material_ui.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/backend.dart';
import '../more/privacy_page.dart';
import 'contact_validation.dart';
import 'registration_documents.dart';

class AuthPage extends StatefulWidget {
  const AuthPage({super.key});

  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> {
  var _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _isRegister = false;
  String _accountType = 'customer';
  final _confirmed = <RegistrationDoc>{};
  Iterable<RegistrationDoc> get _docs =>
      RegistrationDoc.requiredFor(_accountType);
  bool get _complete => _docs.every(_confirmed.contains);
  void _choose(String type) {
    if (_accountType == type) return;
    setState(() {
      _accountType = type;
      _confirmed.clear();
    });
  }

  void _resetDocuments(String _) {
    if (_confirmed.isNotEmpty) setState(_confirmed.clear);
  }

  Future<void> _review(RegistrationDoc doc) async {
    FocusScope.of(context).unfocus();
    if (_confirmed.contains(doc)) {
      setState(() {
        _confirmed.remove(doc);
      });
    }
    final accepted = await doc.open(context, review: true);
    if (mounted && accepted) {
      setState(() {
        _confirmed.add(doc);
      });
    }
  }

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
    if (_busy) return;
    FocusScope.of(context).unfocus();
    final invalid = _formKey.currentState!.validateGranularly();
    if (invalid.isNotEmpty) {
      final first = invalid.first;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (first.mounted) {
          Scrollable.ensureVisible(
            first.context,
            alignment: .2,
            duration: const Duration(milliseconds: 220),
          );
        }
      });
      return;
    }
    if (_isRegister && !_complete) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Önce kayıt belgelerini tamamla.')),
      );
      return;
    }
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
            'registration_documents': {
              'version': RegistrationDoc.version,
              'notice_read': true,
              'transfer_read': true,
              'terms_accepted': true,
              if (_accountType == 'business') 'business_accepted': true,
            },
          },
        );

        if (!mounted) return;
        if (response.session == null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                _accountType == 'business'
                    ? 'E-postanı doğrula. Giriş yaptığında işletme başvurunu tamamlayabileceksin.'
                    : 'Hesabını doğrulamak için e-postanı kontrol et.',
              ),
            ),
          );
          setState(() {
            _isRegister = false;
            _confirmed.clear();
            _obscurePassword = true;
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
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(_localizedAuthError(error))));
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
    if (_busy) return;
    if (!validEmailAddress(email)) {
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
          content: Text(
            'Şifre yenileme bağlantısı e-posta adresine gönderildi.',
          ),
        ),
      );
    } on AuthException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(_localizedAuthError(error))));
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
    if (_busy) return;
    if (!validEmailAddress(email)) {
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
        const SnackBar(
          content: Text(
            'Doğrulama bağlantısını yeniden gönderdik. Gelen kutunu ve spam klasörünü kontrol et.',
          ),
        ),
      );
    } on AuthException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(_localizedAuthError(error))));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Doğrulama e-postası gönderilemedi. Biraz sonra tekrar dene.',
            ),
          ),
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
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 22,
                    horizontal: 16,
                  ),
                  child: AutofillGroup(
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SizedBox(
                            height: MediaQuery.viewInsetsOf(context).bottom > 0
                                ? 64
                                : 114,
                            child: SvgPicture.asset(
                              'assets/brand/tatli_krizim.svg',
                              semanticsLabel: 'Tatlı Krizim',
                              fit: BoxFit.contain,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            _isRegister
                                ? 'Tatlı Krizim’e katıl'
                                : 'Tekrar hoş geldin',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Color(0xFF40202D),
                              fontSize: 24,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          if (_confirmationPending && !_isRegister) ...[
                            const SizedBox(height: 14),
                            Semantics(
                              liveRegion: true,
                              child: Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFFE8EF),
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: const Text(
                                  'E-postana gönderdiğimiz bağlantıyla hesabını doğrula. Ardından giriş yapabilirsin.',
                                  style: TextStyle(fontSize: 14, height: 1.4),
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(height: 24),
                          if (_isRegister) ...[
                            const Text(
                              'Nasıl kayıt olmak istiyorsun?',
                              style: TextStyle(
                                color: Color(0xFF40202D),
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 10,
                              children: [
                                ChoiceChip(
                                  avatar: const Icon(
                                    Icons.shopping_bag_outlined,
                                    size: 18,
                                  ),
                                  label: const Text('Müşteri'),
                                  selected: _accountType == 'customer',
                                  onSelected: (selected) {
                                    if (!_busy && selected) {
                                      _choose('customer');
                                    }
                                  },
                                ),
                                ChoiceChip(
                                  avatar: const Icon(
                                    Icons.storefront_outlined,
                                    size: 18,
                                  ),
                                  label: const Text('İşletme'),
                                  selected: _accountType == 'business',
                                  onSelected: (selected) {
                                    if (!_busy && selected) {
                                      _choose('business');
                                    }
                                  },
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              _accountType == 'business'
                                  ? 'İşletme bilgilerini girişten sonra tamamlayacaksın. Mağazan ana yönetici onayından sonra açılır.'
                                  : 'Ürünleri keşfet, sipariş ver ve siparişlerini takip et.',
                              style: const TextStyle(
                                color: Color(0xFF74505E),
                                fontSize: 12,
                                height: 1.4,
                              ),
                            ),
                            const SizedBox(height: 14),
                            TextFormField(
                              controller: _nameController,
                              onChanged: _resetDocuments,
                              enabled: !_busy,
                              autofillHints: const [AutofillHints.name],
                              textInputAction: TextInputAction.next,
                              textCapitalization: TextCapitalization.words,
                              decoration: const InputDecoration(
                                labelText: 'Ad soyad',
                                prefixIcon: Icon(Icons.person_outline),
                              ),
                              validator: (value) =>
                                  value == null || value.trim().isEmpty
                                  ? 'Ad soyad gerekli'
                                  : null,
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _phoneController,
                              onChanged: _resetDocuments,
                              enabled: !_busy,
                              autofillHints: const [
                                AutofillHints.telephoneNumber,
                              ],
                              textInputAction: TextInputAction.next,
                              keyboardType: TextInputType.phone,
                              decoration: const InputDecoration(
                                labelText: 'Telefon',
                                prefixIcon: Icon(Icons.phone_outlined),
                              ),
                              validator: (value) => !validContactPhone(value)
                                  ? 'Geçerli bir telefon gir'
                                  : null,
                            ),
                            const SizedBox(height: 12),
                          ],
                          TextFormField(
                            controller: _emailController,
                            enabled: !_busy,
                            autofillHints: const [AutofillHints.email],
                            textInputAction: TextInputAction.next,
                            autocorrect: false,
                            onChanged: (email) {
                              _resetDocuments(email);
                              if (_confirmationPending) {
                                setState(() => _confirmationPending = false);
                              }
                            },
                            keyboardType: TextInputType.emailAddress,
                            decoration: const InputDecoration(
                              labelText: 'E-posta',
                              prefixIcon: Icon(Icons.email_outlined),
                            ),
                            validator: (value) => !validEmailAddress(value)
                                ? 'Geçerli bir e-posta gir'
                                : null,
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _passwordController,
                            enabled: !_busy,
                            autofillHints: [
                              _isRegister
                                  ? AutofillHints.newPassword
                                  : AutofillHints.password,
                            ],
                            autocorrect: false,
                            enableSuggestions: false,
                            onFieldSubmitted: (_) => _submit(),
                            obscureText: _obscurePassword,
                            decoration: InputDecoration(
                              labelText: 'Şifre',
                              helperText: _isRegister
                                  ? 'En az 8 karakter'
                                  : null,
                              errorMaxLines: 2,
                              prefixIcon: const Icon(Icons.lock_outline),
                              suffixIcon: IconButton(
                                tooltip: _obscurePassword
                                    ? 'Şifreyi göster'
                                    : 'Şifreyi gizle',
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
                            validator: (value) {
                              if (_isRegister && (value?.length ?? 0) < 8) {
                                return 'Şifre en az 8 karakter olmalı';
                              }
                              return value == null || value.isEmpty
                                  ? 'Şifreni gir'
                                  : null;
                            },
                          ),
                          const SizedBox(height: 20),
                          if (_isRegister) ...[
                            RegistrationChecklist(
                              docs: _docs,
                              confirmed: _confirmed,
                              select: _busy ? null : _review,
                            ),
                            const SizedBox(height: 12),
                          ],
                          FilledButton(
                            onPressed: _busy || (_isRegister && !_complete)
                                ? null
                                : _submit,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 13),
                              child: Text(
                                _busy
                                    ? 'Lütfen bekle…'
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
                              icon: const Icon(
                                Icons.mark_email_unread_outlined,
                              ),
                              label: const Text(
                                'Doğrulama e-postasını tekrar gönder',
                              ),
                            ),
                          const Divider(height: 22),
                          TextButton(
                            onPressed: _busy
                                ? null
                                : () => setState(() {
                                    _isRegister = !_isRegister;
                                    _confirmed.clear();
                                    _confirmationPending = false;
                                    _formKey = GlobalKey<FormState>();
                                    _passwordController.clear();
                                    _obscurePassword = true;
                                  }),
                            child: Text(
                              _isRegister
                                  ? 'Zaten hesabın var mı? Giriş yap'
                                  : 'Hesabın yok mu? Kayıt ol',
                            ),
                          ),
                          TextButton(
                            onPressed: _busy
                                ? null
                                : () => openPrivacyPage(context),
                            child: const Text('Gizlilik ve hesap silme'),
                          ),
                        ],
                      ),
                    ),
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

String _localizedAuthError(AuthException error) {
  final code = error.code?.toLowerCase() ?? '';
  final message = error.message.toLowerCase();

  if (message.contains('database error saving new user')) {
    return 'Kayıt tamamlanamadı. Uygulamayı güncelleyip kayıt belgelerini tekrar incele.';
  }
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
