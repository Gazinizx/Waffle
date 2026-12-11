import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/backend.dart';
import 'core/cart_controller.dart';
import 'core/user_access.dart';
import 'core/notification_service.dart';
import 'features/discover/nearby_businesses_section.dart';
import 'features/profile/profile_home_page.dart';
import 'features/admin/business_admin_page.dart';
import 'features/business/business_dashboard_page.dart';
import 'features/orders/orders_home_page.dart';
import 'features/discover/search_page.dart';
import 'features/cart/cart_page.dart';
import 'features/discover/active_promotions_section.dart';
import 'features/auth/password_recovery_page.dart';
import 'features/business/business_application_page.dart';
import 'features/addresses/delivery_address_banner.dart';
import 'features/orders/active_order_home_section.dart';

final _appNavigatorKey = GlobalKey<NavigatorState>();

void _openOrderNotification(RemoteMessage message) {
  final orderId = message.data['order_id'];
  final navigator = _appNavigatorKey.currentState;
  if (orderId is String && orderId.isNotEmpty && navigator != null) {
    navigator.push(
      MaterialPageRoute(builder: (_) => OrderDetailPage(orderId: orderId)),
    );
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await CartController.initialize();
  await Backend.initialize();
  await NotificationService.initialize();
  final initialNotification = NotificationService.isAvailable
      ? await NotificationService.getInitialMessage()
      : null;
  if (NotificationService.isAvailable) {
    NotificationService.openedMessages.listen(_openOrderNotification);
    NotificationService.foregroundMessages.listen((message) {
    final context = _appNavigatorKey.currentContext;
    final title = message.notification?.title ?? 'Wafflecım';
    final body = message.notification?.body ?? 'Sipariş durumunda güncelleme var.';
    if (context != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$title · $body')),
      );
    }
    });
  }
  Backend.client.auth.onAuthStateChange.listen((state) {
    if (state.event == AuthChangeEvent.initialSession ||
        state.event == AuthChangeEvent.signedIn ||
        state.event == AuthChangeEvent.tokenRefreshed) {
      unawaited(NotificationService.registerCurrentDevice());
    }
    if (state.event == AuthChangeEvent.passwordRecovery) {
      _appNavigatorKey.currentState?.push(
        MaterialPageRoute(builder: (_) => const PasswordRecoveryPage()),
      );
    }
  });
  runApp(const WafflecimApp());
  if (initialNotification != null) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _openOrderNotification(initialNotification);
    });
  }
}

class WafflecimApp extends StatelessWidget {
  const WafflecimApp({super.key});

  // Shared Wafflecım palette: ink, muted berry, champagne gold, porcelain, blush and plum.
  static const _berry = Color(0xFFB85A91);
  static const _caramel = Color(0xFFD9AD65);
  static const _cream = Color(0xFFFFF7F8);
  static const _cocoa = Color(0xFF17131C);

  @override
  Widget build(BuildContext context) {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: _berry,
      brightness: Brightness.light,
      surface: const Color(0xFFFFFFFF),
      primary: _berry,
      secondary: _caramel,
      tertiary: const Color(0xFF59345F),
    );

    return MaterialApp(
      navigatorKey: _appNavigatorKey,
      title: 'Wafflecım',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: colorScheme,
        scaffoldBackgroundColor: _cream,
        dividerColor: const Color(0xFFE9DDE7),
        textTheme: ThemeData.light().textTheme.apply(
          bodyColor: _cocoa,
          displayColor: _cocoa,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: _cream,
          foregroundColor: _cocoa,
          elevation: 0,
          centerTitle: false,
        ),
        navigationBarTheme: NavigationBarThemeData(
          backgroundColor: const Color(0xFFFFFFFF),
          indicatorColor: _berry.withValues(alpha: 0.14),
          labelTextStyle: WidgetStateProperty.resolveWith(
            (states) => TextStyle(
              fontSize: 11,
              fontWeight: states.contains(WidgetState.selected)
                  ? FontWeight.w700
                  : FontWeight.w500,
              color: states.contains(WidgetState.selected)
                  ? _berry
                  : const Color(0xFF766A78),
            ),
          ),
          iconTheme: WidgetStateProperty.resolveWith(
            (states) => IconThemeData(
              color: states.contains(WidgetState.selected)
                  ? _berry
                  : const Color(0xFF766A78),
            ),
          ),
        ),
        cardTheme: CardThemeData(
          color: const Color(0xFFFFFFFF),
          elevation: 0,
          margin: EdgeInsets.zero,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: Color(0xFFE9DDE7)),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFFFFFFFF),
          labelStyle: const TextStyle(color: Color(0xFF766A78)),
          hintStyle: const TextStyle(color: Color(0xFF9A8D9A)),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFFE9DDE7)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFFE9DDE7)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: _berry, width: 1.6),
          ),
        ),
      ),
      home: const MainNavigation(),
    );
  }
}

class MainNavigation extends StatefulWidget {
  const MainNavigation({super.key});

  @override
  State<MainNavigation> createState() => _MainNavigationState();
}

class _MainNavigationState extends State<MainNavigation> {
  int _selectedIndex = 0;
  late Future<UserAccess> _accessFuture;
  StreamSubscription<AuthState>? _authSubscription;

  List<Widget> get _pages => [
    const DiscoverPage(),
    const SearchPage(),
    const CartPage(),
    const OrdersPage(),
    ProfilePage(onOrdersTap: () {
      setState(() => _selectedIndex = 3);
    }),
  ];

  @override
  void initState() {
    super.initState();
    _accessFuture = Backend.isInitialized
        ? UserAccess.resolve()
        : Future.value(const UserAccess.customer());

    if (Backend.isInitialized) {
      _authSubscription = Backend.client.auth.onAuthStateChange.listen((state) {
        if (state.event == AuthChangeEvent.signedOut) {
          CartController.clear();
          _refreshAccess();
        } else if (state.event == AuthChangeEvent.initialSession ||
            state.event == AuthChangeEvent.signedIn ||
            state.event == AuthChangeEvent.userUpdated) {
          _refreshAccess();
        }
      });
    }
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }

  void _refreshAccess() {
    if (!mounted) return;
    setState(() {
      _selectedIndex = 0;
      _accessFuture = UserAccess.resolve();
    });
  }

  Widget _customerNavigation() {
    return Scaffold(
      body: SafeArea(child: _pages[_selectedIndex]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) {
          setState(() => _selectedIndex = index);
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Ana Sayfa',
          ),
          NavigationDestination(
            icon: Icon(Icons.search_rounded),
            selectedIcon: Icon(Icons.search_rounded),
            label: 'Ara',
          ),
          NavigationDestination(
            icon: Icon(Icons.shopping_bag_outlined),
            selectedIcon: Icon(Icons.shopping_bag_rounded),
            label: 'Sepetim',
          ),
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            selectedIcon: Icon(Icons.receipt_long),
            label: 'Siparişler',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Profil',
          ),
        ],
      ),
    );
  }

  Future<void> _openBusinessApplication() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => const BusinessApplicationPage()),
    );
    _refreshAccess();
  }

  Widget _accessDestination(UserAccess access) {
    switch (access.role) {
      case AppRole.platformAdmin:
        return const BusinessAdminPage();
      case AppRole.businessOwner:
        if (access.businesses.length > 1) {
          return _BusinessSelectionPage(
            businesses: access.businesses,
            isOwner: true,
          );
        }
        return BusinessDashboardPage(
          businessId: access.businessId!,
          businessName: access.businessName ?? 'İşletmem',
          isOwner: true,
        );
      case AppRole.pendingBusiness:
        return _AccountAccessPage(
          onRefresh: _refreshAccess,
          onApply: access.needsBusinessApplication ? _openBusinessApplication : null,
          title: access.needsBusinessApplication
              ? 'İşletme kaydını tamamla'
              : 'İşletme başvurun inceleniyor',
          message: access.needsBusinessApplication
              ? 'İşletme bilgilerini gönder. Mağazan ana yönetici onayından sonra açılır.'
              : '${access.businessName ?? 'İşletmen'} başvurusu onaylandığında işletme panelin açılacak.',
        );
      case AppRole.suspendedBusiness:
        return _AccountAccessPage(
          onRefresh: _refreshAccess,
          title: 'İşletme hesabına erişilemiyor',
          message: '${access.businessName ?? 'İşletmen'} şu anda askıya alınmış. Ayrıntı için platform yönetimiyle iletişime geç.',
        );
      case AppRole.customer:
        return _customerNavigation();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!Backend.isInitialized) return _customerNavigation();

    return FutureBuilder<UserAccess>(
      future: _accessFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.hasError) {
          return Scaffold(
            appBar: AppBar(title: const Text('Hesap bilgileri')),
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Hesap rolün doğrulanamadı. Güvenliğin için yanlış panele yönlendirilmedin.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: _refreshAccess,
                      child: const Text('Yeniden dene'),
                    ),
                  ],
                ),
              ),
            ),
          );
        }
        return _accessDestination(
          snapshot.data ?? const UserAccess.customer(),
        );
      },
    );
  }
}

class _BusinessSelectionPage extends StatelessWidget {
  const _BusinessSelectionPage({
    required this.businesses,
    required this.isOwner,
  });

  final List<UserBusiness> businesses;
  final bool isOwner;

  Future<void> _signOut() async {
    await NotificationService.unregisterCurrentDevice();
    await Backend.client.auth.signOut();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('İşletmeni seç'),
        actions: [
          IconButton(
            tooltip: 'Çıkış yap',
            onPressed: _signOut,
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          const Text(
            'Yönetmek istediğin işletmeyi seç.',
            style: TextStyle(color: Color(0xFF766A78)),
          ),
          const SizedBox(height: 12),
          ...businesses.map(
            (business) => Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Color(0xFFF7EAF1),
                  child: Icon(Icons.storefront, color: Color(0xFFB85A91)),
                ),
                title: Text(
                  business.name,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => BusinessDashboardPage(
                      businessId: business.id,
                      businessName: business.name,
                      isOwner: isOwner,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AccountAccessPage extends StatelessWidget {
  const _AccountAccessPage({
    required this.title,
    required this.message,
    required this.onRefresh,
    this.onApply,
  });

  final String title;
  final String message;
  final VoidCallback onRefresh;
  final VoidCallback? onApply;

  Future<void> _signOut() async {
    await NotificationService.unregisterCurrentDevice();
    await Backend.client.auth.signOut();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Wafflecım'),
        actions: [
          IconButton(
            tooltip: 'Çıkış yap',
            onPressed: _signOut,
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.storefront_outlined,
                size: 58,
                color: Color(0xFFB85A91),
              ),
              const SizedBox(height: 16),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Color(0xFF17131C),
                  fontSize: 21,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 9),
              Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Color(0xFF766A78),
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 20),
              if (onApply != null) ...[
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: onApply,
                    icon: const Icon(Icons.storefront_outlined),
                    label: const Text('İşletme başvurusu yap'),
                  ),
                ),
                const SizedBox(height: 8),
              ],
              FilledButton.icon(
                onPressed: onRefresh,
                icon: const Icon(Icons.refresh),
                label: const Text('Durumu yenile'),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _signOut,
                icon: const Icon(Icons.logout),
                label: const Text('Çıkış yap'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class DiscoverPage extends StatelessWidget {
  const DiscoverPage({super.key});

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return CustomScrollView(
      physics: const BouncingScrollPhysics(),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 10),
          sliver: SliverToBoxAdapter(
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFFD9AD65), Color(0xFF59345F)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFFB85A91).withValues(alpha: .22),
                        blurRadius: 18,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: const Icon(Icons.icecream_rounded, color: Color(0xFFFFFFFF), size: 28),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Wafflecım', style: TextStyle(
                        color: Color(0xFF17131C), fontSize: 23,
                        fontWeight: FontWeight.w900, letterSpacing: -.7,
                      )),
                      SizedBox(height: 2),
                      Text('Bugün kendini tatlıyla şımart.', style: TextStyle(
                        color: Color(0xFF766A78), fontSize: 11,
                      )),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Bildirimler',
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const OrdersHomePage()),
                  ),
                  icon: const Icon(Icons.notifications_none_rounded, color: Color(0xFF17131C)),
                ),
              ],
            ),
          ),
        ),
        const SliverToBoxAdapter(child: DeliveryAddressBanner()),
        const SliverToBoxAdapter(child: ActiveOrderHomeSection()),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 8),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Canın ne çekti?', style: TextStyle(
                  color: Color(0xFF17131C), fontSize: 21,
                  fontWeight: FontWeight.w900, letterSpacing: -.45,
                )),
                const SizedBox(height: 4),
                const Text('Favori tatlı kategorini seç, sana hazırlayan işletmeleri keşfet.',
                  style: TextStyle(color: Color(0xFF766A78), fontSize: 11)),
                const SizedBox(height: 13),
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 9,
                  crossAxisSpacing: 9,
                  childAspectRatio: 2.65,
                  children: const [
                    _DessertCategoryCard(title: 'Waffle', icon: Icons.breakfast_dining_rounded, color: Color(0xFFB85A91)),
                    _DessertCategoryCard(title: 'Dondurma', icon: Icons.icecream_rounded, color: Color(0xFFB85A91)),
                    _DessertCategoryCard(title: 'Ekler', icon: Icons.bakery_dining_rounded, color: Color(0xFFD9AD65)),
                    _DessertCategoryCard(title: 'Pancake', icon: Icons.circle_rounded, color: Color(0xFFB85A91)),
                    _DessertCategoryCard(title: 'Brownie', icon: Icons.cake_rounded, color: Color(0xFF59345F)),
                    _DessertCategoryCard(title: 'Milkshake', icon: Icons.local_cafe_rounded, color: Color(0xFFB85A91)),
                  ],
                ),
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 14),
          sliver: SliverToBoxAdapter(
            child: Material(
              color: const Color(0xFFFCF1F6),
              borderRadius: BorderRadius.circular(17),
              child: InkWell(
                borderRadius: BorderRadius.circular(17),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const SearchPage()),
                ),
                child: Container(
                  height: 56,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(17),
                    border: Border.all(color: const Color(0xFFE9DDE7)),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.search_rounded, color: Color(0xFFD9AD65), size: 23),
                      SizedBox(width: 11),
                      Expanded(child: Text('Waffle, çikolata veya işletme ara', style: TextStyle(
                        color: Color(0xFF766A78), fontSize: 13,
                      ))),
                      Icon(Icons.tune_rounded, color: Color(0xFF766A78), size: 19),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(18, 2, 18, 14),
          sliver: SliverToBoxAdapter(
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(19, 18, 14, 18),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(23),
                gradient: const LinearGradient(
                  colors: [Color(0xFF59345F), Color(0xFF754A72), Color(0xFFB85A91)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                border: Border.all(color: const Color(0xFFB85A91).withValues(alpha: .65)),
              ),
              child: Row(
                children: [
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('TATLI BİR MOLA VER', style: TextStyle(
                          color: Color(0xFFD9AD65), fontSize: 10,
                          letterSpacing: 1.25, fontWeight: FontWeight.w900,
                        )),
                        SizedBox(height: 8),
                        Text('Mutluluk\nbir waffle uzağında.', style: TextStyle(
                          color: Colors.white, fontSize: 22, height: 1.12,
                          fontWeight: FontWeight.w900, letterSpacing: -.4,
                        )),
                        SizedBox(height: 8),
                        Text('Favori lezzetini keşfet, kolayca sipariş ver.', style: TextStyle(
                          color: Color(0xFFEEE7F2), fontSize: 11, height: 1.4,
                        )),
                      ],
                    ),
                  ),
                  const SizedBox(width: 4),
                  Container(
                    width: width < 370 ? 82 : 104,
                    height: 104,
                    decoration: BoxDecoration(
                      color: const Color(0xFFB85A91).withValues(alpha: .12),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.icecream_rounded, color: Color(0xFFD9AD65), size: 65),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SliverToBoxAdapter(child: ActivePromotionsSection()),
        const SliverToBoxAdapter(child: NearbyBusinessesSection()),
        const SliverToBoxAdapter(child: FeaturedProductsSection()),
        const SliverToBoxAdapter(child: SizedBox(height: 18)),
      ],
    );
  }
}


class _DessertCategoryCard extends StatelessWidget {
  const _DessertCategoryCard({
    required this.title,
    required this.icon,
    required this.color,
  });

  final String title;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => Material(
    color: const Color(0xFFFFFFFF),
    borderRadius: BorderRadius.circular(16),
    child: InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => SearchPage(initialQuery: title, categorySearch: true),
      )),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE9DDE7)),
          boxShadow: const [BoxShadow(color: Color(0x1417131C), blurRadius: 9, offset: Offset(0, 3))],
        ),
        child: Row(children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: color.withValues(alpha: .12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color, size: 21),
          ),
          const SizedBox(width: 8),
          Expanded(child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Color(0xFF17131C), fontSize: 12, fontWeight: FontWeight.w800))),
          const Icon(Icons.chevron_right_rounded, color: Color(0xFF9A8D9A), size: 18),
        ]),
      ),
    ),
  );
}

class OrdersPage extends StatelessWidget {
  const OrdersPage({super.key});

  @override
  Widget build(BuildContext context) => const OrdersHomePage();
}

class ProfilePage extends StatelessWidget {
  const ProfilePage({required this.onOrdersTap, super.key});

  final VoidCallback onOrdersTap;

  @override
  Widget build(BuildContext context) =>
      ProfileHomePage(onOrdersTap: onOrdersTap);
}

class EmptyFeaturePage extends StatelessWidget {
  const EmptyFeaturePage({
    required this.icon,
    required this.title,
    required this.description,
    super.key,
  });

  final IconData icon;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 54, color: const Color(0xFFB85A91)),
            const SizedBox(height: 16),
            Text(
              title,
              style: const TextStyle(
                color: Color(0xFF17131C),
                fontSize: 22,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              description,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Color(0xFF766A78),
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
