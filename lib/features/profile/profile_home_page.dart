import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/backend.dart';
import '../../core/image_storage.dart';
import '../../core/notification_service.dart';
import '../auth/auth_page.dart';
import '../addresses/address_book_page.dart';
import '../business/business_application_page.dart';
import '../business/business_dashboard_page.dart';
import '../favorites/favorites_page.dart';
import '../more/more_page.dart';
import '../orders/orders_home_page.dart';

class ProfileHomePage extends StatefulWidget {
  const ProfileHomePage({super.key});

  @override
  State<ProfileHomePage> createState() => _ProfileHomePageState();
}

class _ProfileHomePageState extends State<ProfileHomePage> {
  late Future<List<Map<String, dynamic>>> _businessesFuture;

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
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const AuthPage()),
    );
    if (mounted) setState(() => _businessesFuture = _loadBusinesses());
  }

  Future<void> _pickProfilePhoto() async {
    final user = Backend.client.auth.currentUser;
    if (user == null) return;
    try {
      final file = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 82,
        maxWidth: 1200,
      );
      if (file == null) return;
      final url = await ImageStorage.upload(
        file: file,
        path: 'profiles/${user.id}/avatar.jpg',
      );
      await Backend.client.from('profiles').update({
        'avatar_url': url,
      }).eq('id', user.id);
      await Backend.client.auth.updateUser(UserAttributes(data: {
        'avatar_url': url,
      }));
      if (mounted) {
        setState(() {});
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Profil fotoğrafın güncellendi.')),
        );
      }
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Fotoğraf yüklenemedi: $error')),
      );
    }
  }

  Future<void> _editProfile() async {
    final user = Backend.client.auth.currentUser;
    if (user == null) return;
    final name = TextEditingController(
      text: user.userMetadata?['full_name'] as String? ?? '',
    );
    final phone = TextEditingController(
      text: user.userMetadata?['phone'] as String? ?? '',
    );
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Profil bilgilerini düzenle'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: name, textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Ad soyad')),
            TextField(controller: phone, keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'Telefon')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Kaydet')),
        ],
      ),
    );
    if (saved == true) {
      if (name.text.trim().isEmpty || phone.text.trim().length < 10) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Ad soyad ve geçerli telefon gerekli.')),
        );
      } else {
        try {
          await Backend.client.from('profiles').update({
            'full_name': name.text.trim(),
            'phone': phone.text.trim(),
          }).eq('id', user.id);
          await Backend.client.auth.updateUser(UserAttributes(data: {
            'full_name': name.text.trim(),
            'phone': phone.text.trim(),
          }));
          if (mounted) {
            setState(() {});
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Profil bilgilerin güncellendi.')),
            );
          }
        } catch (error) {
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Profil güncellenemedi: $error')),
          );
        }
      }
    }
    name.dispose();
    phone.dispose();
  }

  Future<void> _createSupportTicket() async {
    final subject = TextEditingController();
    final message = TextEditingController();
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Destek talebi oluştur'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: subject, decoration: const InputDecoration(labelText: 'Konu')),
          TextField(controller: message, maxLines: 4, decoration: const InputDecoration(labelText: 'Mesaj')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Gönder')),
        ],
      ),
    );
    if (saved == true) {
      if (subject.text.trim().isEmpty || message.text.trim().length < 10) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Konu ve en az 10 karakterlik mesaj gerekli.')),
        );
      } else {
        try {
          await Backend.client.from('support_tickets').insert({
            'user_id': Backend.client.auth.currentUser!.id,
            'subject': subject.text.trim(),
            'message': message.text.trim(),
            'status': 'open',
          });
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Destek talebin iletildi.')),
          );
        } catch (error) {
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Talep gönderilemedi: $error')),
          );
        }
      }
    }
    subject.dispose();
    message.dispose();
  }

  Future<void> _openBusinessApplication() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => const BusinessApplicationPage()),
    );
  }

  Future<void> _signOut() async {
    if (!Backend.isInitialized) return;
    await NotificationService.unregisterCurrentDevice();
    await Backend.client.auth.signOut();
    if (mounted) setState(() => _businessesFuture = _loadBusinesses());
  }


  Future<void> _showMyReviews() async {
    final user = Backend.client.auth.currentUser;
    if (user == null) return;
    try {
      final rows = await Backend.client
          .from('business_reviews')
          .select('rating,comment,created_at,businesses(name)')
          .eq('customer_id', user.id)
          .order('created_at', ascending: false);
      if (!mounted) return;
      await showModalBottomSheet<void>(
        context: context,
        backgroundColor: const Color(0xFFFFFFFF),
        builder: (sheetContext) => SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(18),
            children: [
              const Text('Değerlendirmelerim',
                  style: TextStyle(color: Color(0xFF25213A),
                      fontSize: 20, fontWeight: FontWeight.w900)),
              const SizedBox(height: 12),
              if (rows.isEmpty)
                const Text('Henüz değerlendirme yapmadın.',
                    style: TextStyle(color: Color(0xFF766F7E))),
              for (final row in rows)
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.star_rounded,
                        color: Color(0xFFF05A5F)),
                    title: Text((row['businesses'] as Map?)?['name'] as String? ?? 'İşletme'),
                    subtitle: Text(row['comment'] as String? ?? 'Yorum eklenmedi'),
                    trailing: Text('${row['rating']}/5',
                        style: const TextStyle(color: Color(0xFFF05A5F),
                            fontWeight: FontWeight.w900)),
                  ),
                ),
            ],
          ),
        ),
      );
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Değerlendirmeler yüklenemedi: $error')),
      );
    }
  }

  Future<void> _showNotificationInfo() async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFFFFFFFF),
        title: const Text('Bildirim ayarları'),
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
    final displayName = user?.userMetadata?['full_name'] as String? ?? 'Wafflecım üyesi';

    if (user == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Container(
            padding: const EdgeInsets.all(25),
            decoration: BoxDecoration(
              color: const Color(0xFFFFFFFF),
              borderRadius: BorderRadius.circular(25),
              border: Border.all(color: const Color(0xFFF1DFD5)),
            ),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Container(width: 76, height: 76,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [Color(0xFFFFB547), Color(0xFFF05A5F)]),
                  borderRadius: BorderRadius.circular(24),
                ),
                child: const Icon(Icons.person_rounded, color: Colors.white, size: 40)),
              const SizedBox(height: 15),
              const Text('Wafflecım’a hoş geldin', style: TextStyle(
                color: Color(0xFF25213A), fontSize: 21, fontWeight: FontWeight.w900)),
              const SizedBox(height: 7),
              const Text('Hesabına giriş yap, siparişlerini ve adreslerini tek yerden yönet.',
                textAlign: TextAlign.center, style: TextStyle(color: Color(0xFF766F7E), height: 1.45)),
              const SizedBox(height: 18),
              SizedBox(width: double.infinity, child: FilledButton(
                onPressed: _openAuth, child: const Text('Giriş yap / Kayıt ol'))),
            ]),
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
              colors: [Color(0xFFD94C68), Color(0xFFF05A5F)],
              begin: Alignment.topLeft, end: Alignment.bottomRight,
            ),
            boxShadow: const [BoxShadow(color: Color(0x228D5A45), blurRadius: 18, offset: Offset(0, 7))],
          ),
          child: Column(children: [
            Row(children: [
              Container(
                width: 68, height: 68, clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: const Color(0xFFFFEDE2),
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: Colors.white.withValues(alpha: .55), width: 2),
                ),
                child: avatarUrl == null || avatarUrl.isEmpty
                  ? const Icon(Icons.person_rounded, color: Color(0xFFF05A5F), size: 36)
                  : Image.network(avatarUrl, fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const Icon(Icons.person_rounded, color: Color(0xFFF05A5F), size: 36)),
              ),
              const SizedBox(width: 13),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('HESABIM', style: TextStyle(color: Color(0xFFF2E5EE), fontSize: 9, letterSpacing: 1.3, fontWeight: FontWeight.w900)),
                const SizedBox(height: 4),
                Text(displayName, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900)),
                const SizedBox(height: 4),
                Text(user.email ?? '', maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Color(0xFFF2E5EE), fontSize: 11)),
              ])),
            ]),
            const SizedBox(height: 15),
            Row(children: [
              Expanded(child: OutlinedButton.icon(
                onPressed: _editProfile,
                icon: const Icon(Icons.edit_outlined, size: 17),
                label: const Text('Profili düzenle'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: BorderSide(color: Colors.white.withValues(alpha: .55)),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                ),
              )),
              const SizedBox(width: 9),
              OutlinedButton(
                onPressed: _pickProfilePhoto,
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: BorderSide(color: Colors.white.withValues(alpha: .55)),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                  minimumSize: const Size(48, 44),
                  padding: EdgeInsets.zero,
                ),
                child: const Icon(Icons.camera_alt_outlined, size: 19),
              ),
            ]),
          ]),
        ),
        FutureBuilder<List<Map<String, dynamic>>>(
          future: _businessesFuture,
          builder: (context, snapshot) {
            final businesses = snapshot.data ?? const <Map<String, dynamic>>[];
            if (businesses.isEmpty) return const SizedBox.shrink();
            return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const SizedBox(height: 22),
              const _ProfileSectionTitle(title: 'İŞLETMELERİM', subtitle: 'Yönetmek istediğin mağazayı aç'),
              const SizedBox(height: 9),
              for (final business in businesses)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _ProfileMenuTile(
                    icon: Icons.storefront_rounded,
                    title: business['name'] as String,
                    subtitle: 'Siparişler, ürünler ve işletme ayarları',
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => BusinessDashboardPage(
                        businessId: business['id'] as String,
                        businessName: business['name'] as String,
                        isOwner: true,
                      ),
                    )),
                  ),
                ),
            ]);
          },
        ),
        const SizedBox(height: 22),
        const _ProfileSectionTitle(title: 'HESABIM', subtitle: 'Sipariş ve kişisel bilgilerin'),
        const SizedBox(height: 9),
        _ProfileMenuTile(
          icon: Icons.receipt_long_rounded,
          title: 'Siparişlerim',
          subtitle: 'Aktif siparişler ve geçmişin',
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const OrdersHomePage())),
        ),
        _ProfileMenuTile(
          icon: Icons.location_on_rounded,
          title: 'Adreslerim',
          subtitle: 'Teslimat adreslerini yönet',
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AddressBookPage())),
        ),
        _ProfileMenuTile(
          icon: Icons.favorite_rounded,
          title: 'Favorilerim',
          subtitle: 'Kaydettiğin işletmeler',
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const FavoritesPage())),
        ),
        _ProfileMenuTile(
          icon: Icons.star_rounded,
          title: 'Değerlendirmelerim',
          subtitle: 'İşletmelere verdiğin puanlar',
          onTap: _showMyReviews,
        ),
        const SizedBox(height: 14),
        const _ProfileSectionTitle(title: 'DESTEK VE BİLGİ', subtitle: 'Wafflecım hakkında ve yardım'),
        const SizedBox(height: 9),
        _ProfileMenuTile(
          icon: Icons.local_offer_rounded,
          title: 'Kampanyalar',
          subtitle: 'Aktif fırsatları keşfet',
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MorePage())),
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
        const SizedBox(height: 13),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: const Color(0xFFFFEDE2), borderRadius: BorderRadius.circular(18)),
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.storefront_rounded, color: Color(0xFFF05A5F), size: 25),
            title: const Text('İşletmeni Wafflecım’a ekle', style: TextStyle(color: Color(0xFF25213A), fontWeight: FontWeight.w900)),
            subtitle: const Text('İşletme başvurusu oluştur', style: TextStyle(color: Color(0xFF766F7E), fontSize: 11)),
            trailing: const Icon(Icons.chevron_right_rounded, color: Color(0xFFF05A5F)),
            onTap: _openBusinessApplication,
          ),
        ),
        const SizedBox(height: 13),
        OutlinedButton.icon(
          onPressed: _signOut,
          icon: const Icon(Icons.logout_rounded),
          label: const Text('Güvenli çıkış yap'),
          style: OutlinedButton.styleFrom(
            foregroundColor: const Color(0xFFF05A5F),
            side: const BorderSide(color: Color(0xFFF1DFD5)),
            minimumSize: const Size.fromHeight(48),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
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
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Text(title, style: const TextStyle(color: Color(0xFFF05A5F), fontSize: 10, letterSpacing: 1.2, fontWeight: FontWeight.w900)),
    const SizedBox(height: 3),
    Text(subtitle, style: const TextStyle(color: Color(0xFF766F7E), fontSize: 11)),
  ]);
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
            border: Border.all(color: const Color(0xFFF1DFD5)),
          ),
          child: Row(children: [
            Container(
              width: 42, height: 42,
              decoration: BoxDecoration(color: const Color(0xFFFFEDE2), borderRadius: BorderRadius.circular(13)),
              child: Icon(icon, color: const Color(0xFFF05A5F), size: 21),
            ),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(color: Color(0xFF25213A), fontWeight: FontWeight.w800, fontSize: 13)),
              if (subtitle != null) ...[
                const SizedBox(height: 3),
                Text(subtitle!, style: const TextStyle(color: Color(0xFF766F7E), fontSize: 10)),
              ],
            ])),
            const Icon(Icons.chevron_right_rounded, color: Color(0xFFA99AA7), size: 21),
          ]),
        ),
      ),
    ),
  );
}
