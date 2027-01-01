import 'package:material_ui/material_ui.dart';

import '../../core/presentation.dart';

import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/backend.dart';
import '../loyalty/customer_stamps.dart';
import '../../core/image_storage.dart';
import '../../core/notification_service.dart';
import '../auth/auth_page.dart';
import '../auth/contact_validation.dart';
import '../more/privacy_page.dart';
import '../addresses/address_book_page.dart';
import '../business/business_application_page.dart';
import '../business/business_dashboard_page.dart';
import '../favorites/favorites_page.dart';
import '../more/more_page.dart';

class ProfileHomePage extends StatefulWidget {
  const ProfileHomePage({required this.onOrdersTap, super.key});

  final VoidCallback onOrdersTap;

  @override
  State<ProfileHomePage> createState() => _ProfileHomePageState();
}

class _ProfileHomePageState extends State<ProfileHomePage> {
  late Future<List<Map<String, dynamic>>> _businessesFuture;
  bool _uploading = false;
  bool _signingOut = false;

  @override
  void initState() {
    super.initState();
    _businessesFuture = _loadBusinesses();
  }

  Future<List<Map<String, dynamic>>> _loadBusinesses() async {
    final user = Backend.isInitialized ? Backend.client.auth.currentUser : null;
    if (user == null) return [];

    final ownedRows = await Backend.client
        .from('businesses')
        .select('id,name')
        .eq('owner_id', user.id)
        .eq('status', 'active')
        .order('created_at');
    final businesses = <String, Map<String, dynamic>>{};
    for (final row in ownedRows) {
      final business = Map<String, dynamic>.from(row);
      business['is_owner'] = true;
      businesses[business['id'] as String] = business;
    }

    return businesses.values.toList();
  }

  Future<void> _openAuth() async {
    await Navigator.of(context)
        .push<bool>(MaterialPageRoute(builder: (_) => const AuthPage()));
    if (mounted) {
      setState(() {
        _businessesFuture = _loadBusinesses();
      });
    }
  }

  Future<void> _pickProfilePhoto() async {
    final user = Backend.client.auth.currentUser;
    if (user == null || _uploading) return;
    setState(() => _uploading = true);
    try {
      final file = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 82,
        maxWidth: 1200,
      );
      if (file == null ||
          !mounted ||
          Backend.client.auth.currentUser?.id != user.id) {
        return;
      }
      final url = await ImageStorage.upload(
        file: file,
        path: 'profiles/${user.id}/avatar.jpg',
      );
      if (Backend.client.auth.currentUser?.id != user.id) return;
      final freshUrl = Uri.parse(url)
          .replace(
            queryParameters: {
              'v': DateTime.now().millisecondsSinceEpoch.toString(),
            },
          )
          .toString();
      await Backend.client
          .from('profiles')
          .update({'avatar_url': freshUrl})
          .eq('id', user.id);
      if (Backend.client.auth.currentUser?.id != user.id) return;
      await Backend.client.auth.updateUser(
        UserAttributes(data: {'avatar_url': freshUrl}),
      );
      if (mounted) {
        setState(() {});
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Profil fotoğrafın güncellendi.')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is FormatException ? error.message : 'Fotoğraf yüklenemedi. Bağlantını kontrol edip tekrar dene.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _editProfile() async {
    final user = Backend.client.auth.currentUser;
    if (user == null) return;
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _AccountDialog(user: user),
    );
    if (saved == true && mounted) {
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profil bilgilerin güncellendi.')),
      );
    }
  }

  Future<void> _createSupportTicket() async {
    final user = Backend.client.auth.currentUser;
    if (user == null) return;
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _AccountDialog(user: user, support: true),
    );
    if (saved == true && mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Destek talebin iletildi.')));
    }
  }

  Future<void> _openBusinessApplication() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => const BusinessApplicationPage()),
    );
  }

  Future<void> _signOut() async {
    if (!Backend.isInitialized || _signingOut) return;
    setState(() => _signingOut = true);
    try {
      await NotificationService.unregisterCurrentDevice();
      await Backend.client.auth.signOut();
      if (mounted) {
        setState(() {
          _businessesFuture = _loadBusinesses();
        });
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Çıkış yapılamadı. Bağlantını kontrol edip tekrar dene.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _signingOut = false);
    }
  }

  Future<void> _showNotificationInfo() async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFFFFFFFF),
        scrollable: true,
        title: const DialogHeading(
          Icons.notifications_none_rounded,
          Text('Bildirim ayarları'),
        ),
        content: const Text(
          'Sipariş durumuyla ilgili bildirimler cihazında açık olduğu sürece gönderilir. Bildirim iznini telefonunun uygulama ayarlarından yönetebilirsin.',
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
    final user = Backend.isInitialized ? Backend.client.auth.currentUser : null;
    final avatarUrl = user?.userMetadata?['avatar_url'] as String?;
    final displayName =
        user?.userMetadata?['full_name'] as String? ?? 'Tatlı Krizim üyesi';

    if (user == null) {
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 490),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: const Color(0xFFFFFFFF),
                borderRadius: BorderRadius.circular(25),
                border: Border.all(color: const Color(0xFFF2D5DE)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 76,
                    height: 76,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFFB62651), Color(0xFF842044)],
                      ),
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: const Icon(
                      Icons.person_rounded,
                      color: Colors.white,
                      size: 40,
                    ),
                  ),
                  const SizedBox(height: 15),
                  const Text(
                    'Tatlı Krizim’e hoş geldin',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Color(0xFF40202D),
                      fontSize: 21,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 7),
                  const Text(
                    'Hesabına giriş yap, siparişlerini ve adreslerini tek yerden yönet.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Color(0xFF775563), height: 1.45),
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _openAuth,
                      child: const Text('Giriş yap / Kayıt ol'),
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextButton(
                    onPressed: () => openPrivacyPage(context),
                    child: const Text('Gizlilik ve hesap silme'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(25),
            gradient: const LinearGradient(
              colors: [Color(0xFF842044), Color(0xFFB62651)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x22E94B70),
                blurRadius: 18,
                offset: Offset(0, 7),
              ),
            ],
          ),
          child: Column(
            children: [
              Row(
                children: [
                  Container(
                    width: 68,
                    height: 68,
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFEAF0),
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: .55),
                        width: 2,
                      ),
                    ),
                    child: avatarUrl == null || avatarUrl.isEmpty
                        ? const Icon(
                            Icons.person_rounded,
                            color: Color(0xFFB62651),
                            size: 36,
                          )
                        : Image.network(
                            avatarUrl,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => const Icon(
                              Icons.person_rounded,
                              color: Color(0xFFB62651),
                              size: 36,
                            ),
                          ),
                  ),
                  const SizedBox(width: 13),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'HESABIM',
                          style: TextStyle(
                            color: Color(0xFFFFF0F4),
                            fontSize: 9,
                            letterSpacing: 1.3,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          displayName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          user.email ?? '',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xFFFFF0F4),
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 15),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _editProfile,
                      icon: const Icon(Icons.edit_outlined, size: 17),
                      label: const Text('Profili düzenle'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: BorderSide(
                          color: Colors.white.withValues(alpha: .55),
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(13),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 9),
                  OutlinedButton(
                    onPressed: _uploading ? null : _pickProfilePhoto,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: BorderSide(
                        color: Colors.white.withValues(alpha: .55),
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(13),
                      ),
                      minimumSize: const Size(48, 44),
                      padding: EdgeInsets.zero,
                    ),
                    child: _uploading
                        ? const SizedBox.square(
                            dimension: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(
                            Icons.photo_library_outlined,
                            size: 19,
                            semanticLabel: 'Profil fotoğrafı seç',
                          ),
                  ),
                ],
              ),
            ],
          ),
        ),
        FutureBuilder<List<Map<String, dynamic>>>(
          future: _businessesFuture,
          builder: (context, snapshot) {
            final businesses = snapshot.data ?? const <Map<String, dynamic>>[];
            if (businesses.isEmpty) return const SizedBox.shrink();
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 22),
                const _ProfileSectionTitle(
                  title: 'İŞLETMELERİM',
                  subtitle: 'Yönetmek istediğin mağazayı aç',
                ),
                const SizedBox(height: 9),
                for (final business in businesses)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _ProfileMenuTile(
                      icon: Icons.storefront_rounded,
                      title: business['name'] as String,
                      subtitle: 'Siparişler, ürünler ve işletme ayarları',
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => BusinessDashboardPage(
                            businessId: business['id'] as String,
                            businessName: business['name'] as String,
                            isOwner: true,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 22),
        const _ProfileSectionTitle(
          title: 'HESABIM',
          subtitle: 'Sipariş ve kişisel bilgilerin',
        ),
        const SizedBox(height: 9),
        _ProfileMenuTile(
          icon: Icons.receipt_long_rounded,
          title: 'Siparişlerim',
          subtitle: 'Aktif siparişler ve geçmişin',
          onTap: widget.onOrdersTap,
        ),
        _ProfileMenuTile(
          icon: Icons.loyalty_rounded,
          title: 'Sadakat kartlarım',
          subtitle: 'Damgalarını ve ödüllerini gör',
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const CustomerStampsPage()),
          ),
        ),
        _ProfileMenuTile(
          icon: Icons.location_on_rounded,
          title: 'Adreslerim',
          subtitle: 'Teslimat adreslerini yönet',
          onTap: () => Navigator.of(context)
              .push(MaterialPageRoute(builder: (_) => const AddressBookPage())),
        ),
        _ProfileMenuTile(
          icon: Icons.favorite_rounded,
          title: 'Favorilerim',
          subtitle: 'Kaydettiğin tatlılar',
          onTap: () => Navigator.of(context)
              .push(MaterialPageRoute(builder: (_) => const FavoritesPage())),
        ),
        const SizedBox(height: 14),
        const _ProfileSectionTitle(
          title: 'DESTEK VE BİLGİ',
          subtitle: 'Kampanyalar, yardım ve gizlilik',
        ),
        const SizedBox(height: 9),
        _ProfileMenuTile(
          icon: Icons.local_offer_rounded,
          title: 'Kampanyalar',
          subtitle: 'Aktif fırsatları keşfet',
          onTap: () =>
              Navigator.of(context)
                  .push(MaterialPageRoute(builder: (_) => const MorePage())),
        ),
        _ProfileMenuTile(
          icon: Icons.notifications_active_outlined,
          title: 'Bildirim ayarları',
          subtitle: 'Sipariş bildirimleri hakkında',
          onTap: _showNotificationInfo,
        ),
        _ProfileMenuTile(
          icon: Icons.support_agent_rounded,
          title: 'Yardım ve destek',
          subtitle: 'Bize destek talebi gönder',
          onTap: _createSupportTicket,
        ),
        _ProfileMenuTile(
          icon: Icons.privacy_tip_outlined,
          title: 'Gizlilik ve hesap silme',
          subtitle: 'Haklarını incele veya silme talebi oluştur',
          onTap: () => openPrivacyPage(context),
        ),
        const SizedBox(height: 13),
        Material(
          color: const Color(0xFFFFEAF0),
          clipBehavior: Clip.antiAlias,
          borderRadius: BorderRadius.circular(18),
          child: ListTile(
            contentPadding: const EdgeInsets.all(14),
            leading: const Icon(
              Icons.storefront_rounded,
              color: Color(0xFFB62651),
              size: 25,
            ),
            title: const Text(
              'İşletmeni Tatlı Krizim’e ekle',
              style: TextStyle(
                color: Color(0xFF40202D),
                fontWeight: FontWeight.w900,
              ),
            ),
            subtitle: const Text(
              'İşletme başvurusu oluştur',
              style: TextStyle(color: Color(0xFF775563), fontSize: 13),
            ),
            trailing: const Icon(
              Icons.chevron_right_rounded,
              color: Color(0xFFB62651),
            ),
            onTap: _openBusinessApplication,
          ),
        ),
        const SizedBox(height: 13),
        OutlinedButton.icon(
          onPressed: _signingOut ? null : _signOut,
          icon: const Icon(Icons.logout_rounded),
          label: const Text('Güvenli çıkış yap'),
          style: OutlinedButton.styleFrom(
            foregroundColor: const Color(0xFFB62651),
            side: const BorderSide(color: Color(0xFFF2D5DE)),
            minimumSize: const Size.fromHeight(48),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(15),
            ),
          ),
        ),
      ],
    );
  }
}

class _ProfileSectionTitle extends StatelessWidget {
  const _ProfileSectionTitle({required this.title, required this.subtitle});
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        title,
        style: const TextStyle(
          color: Color(0xFFB62651),
          fontSize: 12,
          letterSpacing: 1.2,
          fontWeight: FontWeight.w900,
        ),
      ),
      const SizedBox(height: 3),
      Text(
        subtitle,
        style: const TextStyle(color: Color(0xFF775563), fontSize: 13),
      ),
    ],
  );
}

class _ProfileMenuTile extends StatelessWidget {
  const _ProfileMenuTile({
    required this.icon,
    required this.title,
    required this.onTap,
    this.subtitle,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Material(
      color: const Color(0xFFFFFFFF),
      borderRadius: BorderRadius.circular(17),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(17),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(17),
            border: Border.all(color: const Color(0xFFF2D5DE)),
          ),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: const Color(0xFFFFEAF0),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(icon, color: const Color(0xFFB62651), size: 21),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: Color(0xFF40202D),
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 3),
                      Text(
                        subtitle!,
                        style: const TextStyle(
                          color: Color(0xFF775563),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: Color(0xFFB48D99),
                size: 21,
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _AccountDialog extends StatefulWidget {
  const _AccountDialog({required this.user, this.support = false});

  final User user;
  final bool support;

  @override
  State<_AccountDialog> createState() => _AccountDialogState();
}

class _AccountDialogState extends State<_AccountDialog> {
  final _form = GlobalKey<FormState>();
  late String _first;
  late String _second;
  bool _busy = false;
  String? _error;

  Future<void> _save() async {
    if (_busy || !_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    _form.currentState!.save();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final id = widget.user.id;
      final client = Backend.client;
      if (client.auth.currentUser?.id != id) {
        throw StateError('Oturum değişti.');
      }
      if (widget.support) {
        await client.from('support_tickets').insert({
          'user_id': id,
          'subject': _first,
          'message': _second,
          'status': 'open',
        });
      } else {
        final data = {'full_name': _first, 'phone': _second};
        await client.from('profiles').update(data).eq('id', id);
        if (client.auth.currentUser?.id != id) {
          throw StateError('Oturum değişti.');
        }
        await client.auth.updateUser(UserAttributes(data: data));
      }
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = 'İşlem tamamlanamadı. Bağlantını kontrol edip tekrar dene.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final support = widget.support;
    final metadata = widget.user.userMetadata;
    return PopScope(
      canPop: !_busy,
      child: AlertDialog(
        scrollable: true,
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        title: DialogHeading(
          support ? Icons.support_agent_rounded : Icons.person_outline_rounded,
          Text(support ? 'Destek talebi oluştur' : 'Profili düzenle'),
        ),
        content: SizedBox(
          width: 420,
          child: Form(
            key: _form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (support) ...[
                  const Text(
                    'Siparişle ilgili bir konuda sipariş numaranı ekle. Şifreni paylaşma.',
                    style: TextStyle(fontSize: 14, height: 1.4),
                  ),
                  const SizedBox(height: 16),
                ],
                TextFormField(
                  enabled: !_busy,
                  initialValue: support
                      ? null
                      : metadata?['full_name'] as String?,
                  textCapitalization: support
                      ? TextCapitalization.sentences
                      : TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(
                    labelText: support ? 'Konu' : 'Ad soyad',
                    errorMaxLines: 3,
                    prefixIcon: Icon(
                      support ? Icons.subject_rounded : Icons.person_outline,
                    ),
                  ),
                  validator: (text) => (text ?? '').trim().isEmpty
                      ? (support ? 'Konuyu yaz' : 'Adını ve soyadını yaz')
                      : null,
                  onSaved: (text) => _first = text!.trim(),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  enabled: !_busy,
                  initialValue: support ? null : metadata?['phone'] as String?,
                  maxLines: support ? 4 : 1,
                  keyboardType: support
                      ? TextInputType.multiline
                      : TextInputType.phone,
                  decoration: InputDecoration(
                    labelText: support ? 'Mesaj' : 'Telefon',
                    alignLabelWithHint: support,
                    helperText: support ? 'En az 10 karakter' : null,
                    prefixIcon: support
                        ? null
                        : const Icon(Icons.phone_outlined),
                    errorMaxLines: 3,
                  ),
                  validator: (text) {
                    if (support) {
                      return (text ?? '').trim().length < 10
                          ? 'En az 10 karakter yaz'
                          : null;
                    }
                    return validContactPhone(text)
                        ? null
                        : 'Geçerli bir telefon gir';
                  },
                  onSaved: (text) => _second = text!.trim(),
                ),
                if (_error != null)
                  Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: _busy ? null : () => Navigator.pop(context),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: _busy ? null : _save,
            child: Text(
              _busy
                  ? 'Bekle…'
                  : support
                  ? 'Gönder'
                  : 'Kaydet',
            ),
          ),
        ],
      ),
    );
  }
}
