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
import 'features/club/club_home_page.dart';
import 'features/discover/search_page.dart';
import 'features/cart/cart_page.dart';
import 'features/discover/active_promotions_section.dart';
import 'features/auth/password_recovery_page.dart';
import 'features/business/business_application_page.dart';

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

  // Shared dessert palette: strawberry, caramel, vanilla cream and cocoa.
  static const _strawberry = Color(0xFFC85A4A);
  static const _caramel = Color(0xFFE3A04B);
  static const _cream = Color(0xFFFFF8F1);
  static const _cocoa = Color(0xFF3A251F);

  @override
  Widget build(BuildContext context) {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: _strawberry,
      brightness: Brightness.light,
      surface: const Color(0xFFFFFDF9),
      primary: _strawberry,
      secondary: _caramel,
      tertiary: const Color(0xFF8D5A45),
    );

    return MaterialApp(
      navigatorKey: _appNavigatorKey,
      title: 'Wafflecım',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: colorScheme,
        scaffoldBackgroundColor: _cream,
        dividerColor: const Color(0xFFEADBD0),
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
          backgroundColor: const Color(0xFFFFFDF9),
          indicatorColor: _strawberry.withValues(alpha: 0.14),
          labelTextStyle: WidgetStateProperty.resolveWith(
            (states) => TextStyle(
              fontSize: 11,
              fontWeight: states.contains(WidgetState.selected)
                  ? FontWeight.w700
                  : FontWeight.w500,
              color: states.contains(WidgetState.selected)
                  ? _strawberry
                  : const Color(0xFF806A60),
            ),
          ),
          iconTheme: WidgetStateProperty.resolveWith(
            (states) => IconThemeData(
              color: states.contains(WidgetState.selected)
                  ? _strawberry
                  : const Color(0xFF806A60),
            ),
          ),
        ),
        cardTheme: CardThemeData(
          color: const Color(0xFFFFFDF9),
          elevation: 0,
          margin: EdgeInsets.zero,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: Color(0xFFEEDFD4)),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFFFFFDF9),
          labelStyle: const TextStyle(color: Color(0xFF806A60)),
          hintStyle: const TextStyle(color: Color(0xFFAA958A)),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFFEADBD0)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFFEADBD0)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: _strawberry, width: 1.6),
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

  static const _pages = <Widget>[
    DiscoverPage(),
    SearchPage(),
    CartPage(),
    OrdersPage(),
    ProfilePage(),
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
      case AppRole.staff:
        if (access.businesses.length > 1) {
          return _BusinessSelectionPage(
            businesses: access.businesses,
            isOwner: false,
          );
        }
        return BusinessDashboardPage(
          businessId: access.businessId!,
          businessName: access.businessName ?? 'İşletme',
          isOwner: false,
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
            style: TextStyle(color: Color(0xFF806A60)),
          ),
          const SizedBox(height: 12),
          ...businesses.map(
            (business) => Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Color(0xFFF7E4D2),
                  child: Icon(Icons.storefront, color: Color(0xFF8D5A45)),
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
                color: Color(0xFFC85A4A),
              ),
              const SizedBox(height: 16),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Color(0xFF3A251F),
                  fontSize: 21,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 9),
              Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Color(0xFF806A60),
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

  static const _categories = [
    ('Hepsi', Icons.grid_view_rounded),
    ('Klasik', Icons.cookie_outlined),
    ('Meyveli', Icons.local_florist_outlined),
    ('Çikolatalı', Icons.bakery_dining_outlined),
    ('İçecek', Icons.local_cafe_outlined),
  ];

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
                      colors: [Color(0xFFE3A04B), Color(0xFFC85A4A)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFFC85A4A).withValues(alpha: .22),
                        blurRadius: 18,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: const Icon(Icons.icecream_rounded, color: Color(0xFFFFFDF9), size: 28),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Wafflecım', style: TextStyle(
                        color: Color(0xFF3A251F), fontSize: 23,
                        fontWeight: FontWeight.w900, letterSpacing: -.7,
                      )),
                      SizedBox(height: 2),
                      Text('Bugün kendini tatlıyla şımart.', style: TextStyle(
                        color: Color(0xFF806A60), fontSize: 11,
                      )),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Bildirimler',
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const OrdersHomePage()),
                  ),
                  icon: const Icon(Icons.notifications_none_rounded, color: Color(0xFF3A251F)),
                ),
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 14),
          sliver: SliverToBoxAdapter(
            child: Material(
              color: const Color(0xFFFFF1E7),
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
                    border: Border.all(color: const Color(0xFFEADBD0)),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.search_rounded, color: Color(0xFFE3A04B), size: 23),
                      SizedBox(width: 11),
                      Expanded(child: Text('Waffle, çikolata veya işletme ara', style: TextStyle(
                        color: Color(0xFF806A60), fontSize: 13,
                      ))),
                      Icon(Icons.tune_rounded, color: Color(0xFF806A60), size: 19),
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
                  colors: [Color(0xFF8D5A45), Color(0xFFFFF1E7), Color(0xFFFFF1E7)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                border: Border.all(color: const Color(0xFF8D5A45).withValues(alpha: .65)),
              ),
              child: Row(
                children: [
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('TATLI BİR MOLA VER', style: TextStyle(
                          color: Color(0xFFE3A04B), fontSize: 10,
                          letterSpacing: 1.25, fontWeight: FontWeight.w900,
                        )),
                        SizedBox(height: 8),
                        Text('Mutluluk\nbir waffle uzağında.', style: TextStyle(
                          color: Colors.white, fontSize: 22, height: 1.12,
                          fontWeight: FontWeight.w900, letterSpacing: -.4,
                        )),
                        SizedBox(height: 8),
                        Text('Favori lezzetini keşfet, kolayca sipariş ver.', style: TextStyle(
                          color: Color(0xFFEED0B7), fontSize: 11, height: 1.4,
                        )),
                      ],
                    ),
                  ),
                  const SizedBox(width: 4),
                  Container(
                    width: width < 370 ? 82 : 104,
                    height: 104,
                    decoration: BoxDecoration(
                      color: const Color(0xFFC85A4A).withValues(alpha: .12),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.icecream_rounded, color: Color(0xFFE3A04B), size: 65),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SliverToBoxAdapter(child: ActivePromotionsSection()),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 5),
          sliver: SliverToBoxAdapter(
            child: Row(
              children: [
                const Expanded(child: Text('Ne canın çekti?', style: TextStyle(
                  color: Color(0xFF3A251F), fontSize: 18, fontWeight: FontWeight.w900,
                ))),
                TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const SearchPage()),
                  ),
                  child: const Text('Tümünü gör'),
                ),
              ],
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: SizedBox(
            height: 94,
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(18, 5, 18, 10),
              scrollDirection: Axis.horizontal,
              itemCount: _categories.length,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (context, index) {
                final category = _categories[index];
                final selected = index == 0;
                return InkWell(
                  borderRadius: BorderRadius.circular(17),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => SearchPage(
                      initialQuery: selected ? '' : category.$1,
                    )),
                  ),
                  child: Container(
                    width: 78,
                    padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 7),
                    decoration: BoxDecoration(
                      color: selected ? const Color(0xFFEEDFD4) : const Color(0xFFFFFDF9),
                      borderRadius: BorderRadius.circular(17),
                      border: Border.all(color: selected ? const Color(0xFFC85A4A) : const Color(0xFFEEDFD4)),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(category.$2, color: const Color(0xFFE3A04B), size: 23),
                        const SizedBox(height: 6),
                        Text(category.$1, maxLines: 1, overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Color(0xFF3A251F), fontSize: 10, fontWeight: FontWeight.w700)),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        const SliverToBoxAdapter(child: FeaturedProductsSection()),
        const SliverToBoxAdapter(child: NearbyBusinessesSection()),
        const SliverToBoxAdapter(child: SizedBox(height: 18)),
      ],
    );
  }
}

class OrdersPage extends StatelessWidget {
  const OrdersPage({super.key});

  @override
  Widget build(BuildContext context) => const OrdersHomePage();
}

class ClubPage extends StatelessWidget {
  const ClubPage({super.key});

  @override
  Widget build(BuildContext context) => const ClubHomePage();
}

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context) => const ProfileHomePage();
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
            Icon(icon, size: 54, color: const Color(0xFFC85A4A)),
            const SizedBox(height: 16),
            Text(
              title,
              style: const TextStyle(
                color: Color(0xFF3A251F),
                fontSize: 22,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              description,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Color(0xFF806A60),
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
