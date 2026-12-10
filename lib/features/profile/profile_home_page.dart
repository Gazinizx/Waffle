import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/backend.dart';
import '../../core/image_storage.dart';
import '../../core/notification_service.dart';
import '../auth/auth_page.dart';
import '../addresses/address_book_page.dart';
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

    final memberRows = await Backend.client
        .from('business_members')
        .select('business_id')
        .eq('user_id', user.id)
        .eq('role', 'staff');
    final memberIds = memberRows
        .map((row) => row['business_id'] as String)
        .where((id) => !businesses.containsKey(id))
        .toSet()
        .toList();
    if (memberIds.isNotEmpty) {
      final memberBusinesses = await Backend.client
          .from('businesses')
          .select('id,name')
          .inFilter('id', memberIds);
      for (final row in memberBusinesses) {
        final business = Map<String, dynamic>.from(row);
        business['is_owner'] = false;
        businesses[business['id'] as String] = business;
      }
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
        backgroundColor: const Color(0xFF17110D),
        builder: (sheetContext) => SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(18),
            children: [
              const Text('Değerlendirmelerim',
                  style: TextStyle(color: Color(0xFFFFF4E8),
                      fontSize: 20, fontWeight: FontWeight.w900)),
              const SizedBox(height: 12),
              if (rows.isEmpty)
                const Text('Henüz değerlendirme yapmadın.',
                    style: TextStyle(color: Color(0xFFB8A99B))),
              for (final row in rows)
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.star_rounded,
                        color: Color(0xFFFF9818)),
                    title: Text((row['businesses'] as Map?)?['name'] as String? ?? 'İşletme'),
                    subtitle: Text(row['comment'] as String? ?? 'Yorum eklenmedi'),
                    trailing: Text('${row['rating']}/5',
                        style: const TextStyle(color: Color(0xFFFF9818),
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
        backgroundColor: const Color(0xFF17110D),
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

    if (user == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.person_outline,
                      color: Color(0xFFD58A3A), size: 54),
                  const SizedBox(height: 14),
                  const Text(
                    'Wafflecım’a hoş geldin',
                    style: TextStyle(
                      color: Color(0xFFF7F0E8),
                      fontSize: 21,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Siparişlerini takip etmek ve puan kazanmak için hesabına giriş yap.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Color(0xFFB8A99B), height: 1.4),
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _openAuth,
                      child: const Text('Giriş yap / Kayıt ol'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 27,
                  backgroundColor: const Color(0xFF21130B),
                  backgroundImage: avatarUrl == null || avatarUrl.isEmpty
                      ? null
                      : NetworkImage(avatarUrl),
                  child: avatarUrl == null || avatarUrl.isEmpty
                      ? const Icon(Icons.person, color: Color(0xFFFFA12B), size: 28)
                      : null,
                ),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user.userMetadata?['full_name'] as String? ?? 'Wafflecım üyesi',
                        style: const TextStyle(
                          color: Color(0xFFF7F0E8),
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        user.email ?? '',
                        style: const TextStyle(
                          color: Color(0xFFB8A99B),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Profil fotoğrafını değiştir',
                  onPressed: _pickProfilePhoto,
                  icon: const Icon(Icons.photo_camera_outlined),
                ),
                IconButton(
                  tooltip: 'Profili düzenle',
                  onPressed: _editProfile,
                  icon: const Icon(Icons.edit_outlined),
                ),
              ],
            ),
          ),
        ),
        FutureBuilder<List<Map<String, dynamic>>>(
          future: _businessesFuture,
          builder: (context, snapshot) {
            final businesses = snapshot.data ?? const <Map<String, dynamic>>[];
            if (businesses.isEmpty) return const SizedBox.shrink();
            return Column(
              children: [
                for (final business in businesses)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Card(
                      child: ListTile(
                        leading: const Icon(Icons.store_mall_directory_outlined,
                            color: Color(0xFFD58A3A)),
                        title: Text(business['name'] as String),
                        subtitle: Text(business['is_owner'] == true ? 'Siparişler, ürünler ve işletme ayarları' : 'Çalışan paneli · Sipariş yönetimi'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => BusinessDashboardPage(
                              businessId: business['id'] as String,
                              businessName: business['name'] as String,
                              isOwner: business['is_owner'] == true,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 16),
        const Padding(
          padding: EdgeInsets.only(left: 4, bottom: 9),
          child: Text('HESABIM',
              style: TextStyle(
                  color: Color(0xFFFF9818),
                  fontSize: 11,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.2)),
        ),
        _ProfileMenuTile(
          icon: Icons.receipt_long_rounded,
          title: 'Siparişlerim',
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const OrdersHomePage()),
          ),
        ),
        _ProfileMenuTile(
          icon: Icons.location_on_outlined,
          title: 'Adreslerim',
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const AddressBookPage()),
          ),
        ),
        _ProfileMenuTile(
          icon: Icons.favorite_rounded,
          title: 'Favorilerim',
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const FavoritesPage()),
          ),
        ),
        _ProfileMenuTile(
          icon: Icons.card_giftcard_rounded,
          title: 'Kampanyalar ve daha fazlası',
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const MorePage()),
          ),
        ),
        _ProfileMenuTile(
          icon: Icons.star_outline_rounded,
          title: 'Değerlendirmelerim',
          onTap: () => _showMyReviews(),
        ),
        _ProfileMenuTile(
          icon: Icons.notifications_none_rounded,
          title: 'Bildirim ayarları',
          onTap: () => _showNotificationInfo(),
        ),
        _ProfileMenuTile(
          icon: Icons.support_agent_rounded,
          title: 'Yardım ve destek',
          onTap: _createSupportTicket,
        ),
        const SizedBox(height: 14),
        Card(
          child: ListTile(
            leading: const Icon(Icons.storefront_outlined),
            title: const Text('İşletmeni Wafflecım’a ekle'),
            subtitle: const Text('İşletme başvurusu oluştur'),
            trailing: const Icon(Icons.chevron_right),
            onTap: _openBusinessApplication,
          ),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: _signOut,
          icon: const Icon(Icons.logout),
          label: const Text('Çıkış yap'),
        ),
      ],
    );
  }
}

class _ProfileMenuTile extends StatelessWidget {
  const _ProfileMenuTile({
    required this.icon,
    required this.title,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Card(
          child: ListTile(
            leading: Icon(icon, color: const Color(0xFFFF9818)),
            title: Text(title,
                style: const TextStyle(
                    color: Color(0xFFFFF4E8),
                    fontWeight: FontWeight.w700)),
            trailing: const Icon(Icons.chevron_right_rounded,
                color: Color(0xFFB8A99B)),
            onTap: onTap,
          ),
        ),
      );
}
