import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'features/more/privacy_page.dart';
import 'features/auth/auth_page.dart';
import 'features/favorites/favorites_page.dart';
import 'core/backend.dart';
import 'core/presentation.dart';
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
  if (Backend.client.auth.currentUser == null) return;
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
  Backend.client.auth.onAuthStateChange.listen(
    (state) {
      if (state.event == AuthChangeEvent.signedIn ||
          state.event == AuthChangeEvent.tokenRefreshed) {
        unawaited(NotificationService.registerCurrentDevice());
      }
      if (state.event == AuthChangeEvent.passwordRecovery) {
        void openRecovery() => _appNavigatorKey.currentState?.push(
          MaterialPageRoute(builder: (_) => const PasswordRecoveryPage()),
        );
        if (_appNavigatorKey.currentState == null) {
          WidgetsBinding.instance.addPostFrameCallback((_) => openRecovery());
        } else {
          openRecovery();
        }
      }
    },
    onError: (Object error) {
      debugPrint('Oturum bağlantısı kesildi.');
    },
  );
  runApp(const TatliKrizimApp());
  // Permission prompts and push delivery must not delay the first frame.
  WidgetsBinding.instance.addPostFrameCallback(
    (_) => unawaited(_startNotifications()),
  );
}

Future<void> _startNotifications() async {
  await NotificationService.initialize();
  if (!NotificationService.isAvailable) return;
  NotificationService.openedMessages.listen(_openOrderNotification);
  NotificationService.foregroundMessages.listen((message) {
    final context = _appNavigatorKey.currentContext;
    final title = message.notification?.title ?? 'Tatlı Krizim';
    final body =
        message.notification?.body ?? 'Sipariş durumunda güncelleme var.';
    if (context != null &&
        context.mounted &&
        Backend.client.auth.currentUser != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('$title · $body')));
    }
  });
  try {
    final message = await NotificationService.getInitialMessage();
    if (message != null) _openOrderNotification(message);
  } catch (_) {
    debugPrint('Açılış bildirimi okunamadı.');
  }
}

class TatliKrizimApp extends StatelessWidget {
  const TatliKrizimApp({super.key});

  // Shared Tatlı Krizim palette: strawberry pink, cream and deep berry.
  static const _strawberry = Color(0xFFB62651);
  static const _raspberry = Color(0xFF943F66);
  static const _cream = Color(0xFFFFF8F5);
  static const _berry = Color(0xFF40202D);

  @override
  Widget build(BuildContext context) {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: _strawberry,
      brightness: Brightness.light,
      surface: const Color(0xFFFFFFFF),
      primary: _strawberry,
      secondary: _raspberry,
      tertiary: const Color(0xFF64263F),
      onPrimary: Colors.white,
    );

    return MaterialApp(
      navigatorKey: _appNavigatorKey,
      title: 'Tatlı Krizim',
      debugShowCheckedModeBanner: false,
      locale: const Locale('tr', 'TR'),
      supportedLocales: const [Locale('tr', 'TR')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: ThemeData(
        useMaterial3: true,
        fontFamily: 'Manrope',
        dialogTheme: const DialogThemeData(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          barrierColor: Color(0x8A2E1020),
          elevation: 8,
          shadowColor: Color(0x54421A2C),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(26)),
          ),
          insetPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 18),
          constraints: BoxConstraints(minWidth: 320, maxWidth: 480),
          clipBehavior: Clip.antiAlias,
          titleTextStyle: TextStyle(
            fontFamily: 'Manrope',
            fontSize: 19,
            color: _berry,
            fontWeight: FontWeight.w800,
            height: 1.28,
            letterSpacing: -.4,
          ),
          contentTextStyle: TextStyle(
            fontFamily: 'Manrope',
            fontSize: 15,
            height: 1.45,
            color: Color(0xFF664454),
          ),
          actionsPadding: EdgeInsets.fromLTRB(16, 4, 16, 18),
        ),
        popupMenuTheme: const PopupMenuThemeData(
          color: Colors.white,
          surfaceTintColor: Colors.transparent,
          elevation: 6,
          shadowColor: Color(0x4840202D),
          position: PopupMenuPosition.under,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(18)),
            side: BorderSide(color: Color(0xFFF1DCE2)),
          ),
          textStyle: TextStyle(
            color: _berry,
            fontFamily: 'Manrope',
            fontWeight: FontWeight.w600,
            fontSize: 14,
          ),
        ),
        bottomSheetTheme: const BottomSheetThemeData(
          backgroundColor: Colors.white,
          modalBarrierColor: Color(0x8A2E1020),
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
        ),
        datePickerTheme: const DatePickerThemeData(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          headerBackgroundColor: Color(0xFFFFE7EF),
          headerForegroundColor: _berry,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(24)),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(48, 46),
            side: const BorderSide(color: Color(0xFFD8ACBB)),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
            textStyle: const TextStyle(
              fontFamily: 'Manrope',
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
        tooltipTheme: TooltipThemeData(
          decoration: BoxDecoration(
            color: _berry,
            borderRadius: BorderRadius.circular(10),
          ),
          textStyle: const TextStyle(
            fontFamily: 'Manrope',
            color: Colors.white,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
        chipTheme: ChipThemeData(
          backgroundColor: Colors.white,
          selectedColor: const Color(0xFFFFE4EC),
          checkmarkColor: _strawberry,
          side: const BorderSide(color: Color(0xFFEDD3DC)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          labelStyle: const TextStyle(
            fontFamily: 'Manrope',
            color: _berry,
            fontWeight: FontWeight.w600,
          ),
        ),

        colorScheme: colorScheme,
        scaffoldBackgroundColor: const Color(0xFFFFF8F5),
        dividerColor: const Color(0xFFF2D5DE),
        textTheme: ThemeData.light().textTheme.apply(
          fontFamily: 'Manrope',
          bodyColor: _berry,
          displayColor: _berry,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: _cream,
          foregroundColor: _berry,
          elevation: 0,
          centerTitle: false,
          scrolledUnderElevation: 0,
          titleTextStyle: TextStyle(
            fontFamily: 'Manrope',
            color: _berry,
            fontWeight: FontWeight.w800,
            fontSize: 21,
            letterSpacing: -.4,
          ),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            minimumSize: const Size(64, 48),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(15),
            ),
            textStyle: const TextStyle(
              fontFamily: 'Manrope',
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        snackBarTheme: const SnackBarThemeData(
          backgroundColor: _berry,
          actionTextColor: Color(0xFFFFCCDA),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(16)),
          ),
          contentTextStyle: TextStyle(
            fontFamily: 'Manrope',
            color: Colors.white,
            height: 1.4,
            fontSize: 14,
          ),
          insetPadding: EdgeInsets.fromLTRB(14, 6, 14, 12),
        ),
        navigationBarTheme: NavigationBarThemeData(
          backgroundColor: const Color(0xFFFFFFFF),
          indicatorColor: _strawberry.withValues(alpha: 0.16),
          labelTextStyle: WidgetStateProperty.resolveWith(
            (states) => TextStyle(
              fontSize: 11,
              fontWeight: states.contains(WidgetState.selected)
                  ? FontWeight.w700
                  : FontWeight.w500,
              color: states.contains(WidgetState.selected)
                  ? _strawberry
                  : const Color(0xFF765160),
            ),
          ),
          iconTheme: WidgetStateProperty.resolveWith(
            (states) => IconThemeData(
              color: states.contains(WidgetState.selected)
                  ? _strawberry
                  : const Color(0xFF765160),
            ),
          ),
        ),
        cardTheme: CardThemeData(
          color: const Color(0xFFFFFFFF),
          elevation: 0,
          margin: EdgeInsets.zero,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: Color(0xFFF2D5DE)),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFFFFFFFF),
          errorMaxLines: 3,
          prefixIconColor: const Color(0xFF90596E),
          labelStyle: const TextStyle(color: Color(0xFF765160)),
          hintStyle: const TextStyle(color: Color(0xFF805B68)),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFFF2D5DE)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFFF2D5DE)),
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

class _CartIcon extends StatelessWidget {
  const _CartIcon(this.icon);
  final IconData icon;
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<List<CartLine>>(
    valueListenable: CartController.items,
    builder: (context, lines, _) => Badge.count(
      count: lines.fold<int>(0, (sum, line) => sum + line.quantity),
      isLabelVisible: lines.isNotEmpty,
      child: Icon(icon),
    ),
  );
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
    DiscoverPage(onSearch: () => setState(() => _selectedIndex = 1)),
    const SearchPage(),
    CartPage(onExplore: () => setState(() => _selectedIndex = 0)),
    const OrdersPage(),
    ProfilePage(
      onOrdersTap: () {
        setState(() => _selectedIndex = 3);
      },
    ),
  ];

  @override
  void initState() {
    super.initState();
    _accessFuture = Backend.isInitialized
        ? UserAccess.resolve()
        : Future.value(const UserAccess.customer());

    if (Backend.isInitialized) {
      _authSubscription = Backend.client.auth.onAuthStateChange.listen(
        (state) {
          if (state.event == AuthChangeEvent.signedOut) {
            CartController.clear();
            _refreshAccess();
          } else if (state.event == AuthChangeEvent.signedIn) {
            _refreshAccess(resetTab: false);
          }
        },
        onError: (Object error) {
          if (mounted) _refreshAccess(resetTab: false);
        },
      );
    }
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }

  void _refreshAccess({bool resetTab = true}) {
    if (!mounted) return;
    setState(() {
      if (resetTab) _selectedIndex = 0;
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
            icon: _CartIcon(Icons.shopping_bag_outlined),
            selectedIcon: _CartIcon(Icons.shopping_bag_rounded),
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
          onApply: access.needsBusinessApplication
              ? _openBusinessApplication
              : null,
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
          message:
              '${access.businessName ?? 'İşletmen'} şu anda askıya alınmış. Ayrıntı için platform yönetimiyle iletişime geç.',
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
            body: PageNotice(
              icon: Icons.manage_accounts_outlined,
              title: 'Hesabına erişilemiyor',
              body: 'Hesap bilgilerini doğrulayamadık. Bağlantını kontrol edip tekrar dene.',
              action: FilledButton.icon(
                onPressed: _refreshAccess,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Yeniden dene'),
              ),
            ),
          );
        }
        return _accessDestination(snapshot.data ?? const UserAccess.customer());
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
            style: TextStyle(color: Color(0xFF765160)),
          ),
          const SizedBox(height: 12),
          ...businesses.map(
            (business) => Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Color(0xFFFFE4EB),
                  child: Icon(Icons.storefront, color: Color(0xFFB62651)),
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
        title: const Text('Tatlı Krizim'),
        actions: [
          IconButton(
            tooltip: 'Çıkış yap',
            onPressed: _signOut,
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.storefront_outlined,
                size: 58,
                color: Color(0xFFB62651),
              ),
              const SizedBox(height: 16),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Color(0xFF40202D),
                  fontSize: 21,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 9),
              Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Color(0xFF765160), height: 1.45),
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
              TextButton(
                onPressed: () => openPrivacyPage(context),
                child: const Text('Gizlilik ve hesap silme'),
              ),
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

class DiscoverPage extends StatefulWidget {
  const DiscoverPage({super.key, this.onSearch});
  final VoidCallback? onSearch;

  @override
  State<DiscoverPage> createState() => _DiscoverPageState();
}

class _DiscoverPageState extends State<DiscoverPage> {
  final _productsKey = GlobalKey();
  String? _category;

  void _select(String title) {
    setState(() => _category = _category == title ? null : title);
    if (_category == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _productsKey.currentContext;
      if (target != null) {
        Scrollable.ensureVisible(
          target,
          duration: const Duration(milliseconds: 320),
          curve: Curves.easeOutCubic,
          alignment: .05,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final signedIn =
        Backend.isInitialized && Backend.client.auth.currentUser != null;
    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 16, 12),
            child: Row(
              children: [
                SvgPicture.asset(
                  'assets/brand/tatli_krizim.svg',
                  width: 50,
                  height: 50,
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Tatlı Krizim',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -.8,
                        ),
                      ),
                      Text(
                        'Bugün kendini tatlıyla şımart.',
                        style: TextStyle(
                          color: Color(0xFF765160),
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                if (signedIn)
                  IconButton.filledTonal(
                    tooltip: 'Favorilerim',
                    icon: const Icon(Icons.favorite_border_rounded),
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const FavoritesPage()),
                    ),
                  ),
              ],
            ),
          ),
          const DeliveryAddressBanner(),
          const ActiveOrderHomeSection(),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 6, 18, 18),
            child: Material(
              color: Colors.white,
              shape: RoundedRectangleBorder(
                side: const BorderSide(color: Color(0xFFE9CDD5)),
                borderRadius: BorderRadius.circular(18),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap:
                    widget.onSearch ??
                    () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const SearchPage()),
                    ),
                child: const Padding(
                  padding: EdgeInsets.all(15),
                  child: Row(
                    children: [
                      Icon(Icons.search_rounded, color: Color(0xFFB62651)),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Tatlı veya işletme ara',
                          style: TextStyle(
                            color: Color(0xFF765160),
                            fontSize: 15,
                          ),
                        ),
                      ),
                      Icon(
                        Icons.arrow_forward_rounded,
                        size: 18,
                        color: Color(0xFF765160),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const ActivePromotionsSection(),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Canın ne çekti?',
                  style: TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -.5,
                  ),
                ),
                const SizedBox(height: 12),
                _CategoryGrid(selected: _category, onSelect: _select),
              ],
            ),
          ),
          if (!signedIn && _category == null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
              child: Material(
                color: const Color(0xFF58213A),
                borderRadius: BorderRadius.circular(22),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => Navigator.of(
                    context,
                  ).push(MaterialPageRoute(builder: (_) => const AuthPage())),
                  child: const Padding(
                    padding: EdgeInsets.all(20),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Giriş yap veya üye ol',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 18,
                                ),
                              ),
                              SizedBox(height: 6),
                              Text(
                                'Favorilerini kaydet, siparişlerini anlık takip et.',
                                style: TextStyle(
                                  color: Color(0xFFFFE8EF),
                                  fontSize: 14,
                                  height: 1.4,
                                ),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(width: 14),
                        CircleAvatar(
                          backgroundColor: Color(0xFFFFE1EA),
                          child: Icon(
                            Icons.arrow_forward_rounded,
                            color: Color(0xFF58213A),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          if (_category == null) const NearbyBusinessesSection(),
          FeaturedProductsSection(
            key: _productsKey,
            categoryName: _category,
            onClearCategory: () => setState(() => _category = null),
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }
}

class _CategoryGrid extends StatelessWidget {
  const _CategoryGrid({required this.selected, required this.onSelect});
  final String? selected;
  final ValueChanged<String> onSelect;

  static const _categories = [
    ('Waffle', Color(0xFFFFECCD)),
    ('Dondurma', Color(0xFFFFE1EA)),
    ('Ekler', Color(0xFFF4E4D8)),
    ('Pancake', Color(0xFFFFE1D2)),
    ('Brownie', Color(0xFFF1E5FC)),
    ('Milkshake', Color(0xFFDDF3EA)),
  ];

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final minWidth = MediaQuery.textScalerOf(context).scale(76);
      final columns = constraints.maxWidth >= 6 * (minWidth + 12)
          ? 6
          : constraints.maxWidth >= 3 * (minWidth + 8)
          ? 3
          : 2;
      return Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          for (final (title, tint) in _categories)
            SizedBox(
              width: (constraints.maxWidth - (columns - 1) * 10) / columns,
              child: Semantics(
                button: true,
                selected: title == selected,
                child: Material(
                  color: tint,
                  clipBehavior: Clip.antiAlias,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(19),
                    side: title == selected
                        ? const BorderSide(color: Color(0xFFB62651), width: 2)
                        : BorderSide.none,
                  ),
                  child: InkWell(
                    onTap: () => onSelect(title),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(3, 7, 3, 11),
                      child: Column(
                        children: [
                          SvgPicture.asset(
                            'assets/desserts/${title.toLowerCase()}.svg',
                            height: 58,
                            width: 72,
                          ),
                          const SizedBox(height: 3),
                          Text(
                            title,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      );
    },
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
