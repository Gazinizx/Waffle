import 'package:material_ui/material_ui.dart';

import 'core/backend.dart';
import 'features/discover/nearby_businesses_section.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Backend.initialize();
  runApp(const WafflecimApp());
}

class WafflecimApp extends StatelessWidget {
  const WafflecimApp({super.key});

  static const _chocolate = Color(0xFF4A2B20);
  static const _caramel = Color(0xFFD58A3A);
  static const _cream = Color(0xFFFFF8ED);

  @override
  Widget build(BuildContext context) {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: _caramel,
      brightness: Brightness.light,
      surface: _cream,
    );

    return MaterialApp(
      title: 'Wafflecım',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: colorScheme,
        scaffoldBackgroundColor: _cream,
        appBarTheme: const AppBarTheme(
          backgroundColor: _cream,
          foregroundColor: _chocolate,
          elevation: 0,
          centerTitle: false,
        ),
        navigationBarTheme: NavigationBarThemeData(
          backgroundColor: Colors.white,
          indicatorColor: _caramel.withValues(alpha: 0.18),
          labelTextStyle: WidgetStateProperty.resolveWith(
            (states) => TextStyle(
              fontSize: 11,
              fontWeight: states.contains(WidgetState.selected)
                  ? FontWeight.w700
                  : FontWeight.w500,
              color: _chocolate,
            ),
          ),
        ),
        cardTheme: CardThemeData(
          color: Colors.white,
          elevation: 0,
          margin: EdgeInsets.zero,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: Color(0xFFF0E5D8)),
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

  static const _pages = <Widget>[
    DiscoverPage(),
    OrdersPage(),
    ClubPage(),
    ProfilePage(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(child: _pages[_selectedIndex]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) {
          setState(() => _selectedIndex = index);
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.explore_outlined),
            selectedIcon: Icon(Icons.explore),
            label: 'Keşfet',
          ),
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            selectedIcon: Icon(Icons.receipt_long),
            label: 'Siparişlerim',
          ),
          NavigationDestination(
            icon: Icon(Icons.stars_outlined),
            selectedIcon: Icon(Icons.stars),
            label: 'Wafflecım Club',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Profilim',
          ),
        ],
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

  static const _products = [
    Product(
      name: 'Çilek Rüyası',
      description: 'Belçika waffle, çilek ve sütlü çikolata',
      price: '₺185',
      tag: 'Çok sevilen',
      icon: Icons.favorite_rounded,
    ),
    Product(
      name: 'Muzlu Çikolata',
      description: 'Muz dilimleri ve yoğun çikolata sosu',
      price: '₺175',
      tag: 'Favori',
      icon: Icons.bolt_rounded,
    ),
    Product(
      name: 'Lotus Keyfi',
      description: 'Lotus kreması ve çıtır bisküvi parçaları',
      price: '₺195',
      tag: 'Yeni',
      icon: Icons.auto_awesome_rounded,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
          sliver: SliverToBoxAdapter(
            child: Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: const Color(0xFF4A2B20),
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: const Icon(
                    Icons.icecream_rounded,
                    color: Color(0xFFFFD69B),
                    size: 26,
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Wafflecım',
                        style: TextStyle(
                          color: Color(0xFF4A2B20),
                          fontSize: 23,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -0.8,
                        ),
                      ),
                      Text(
                        'Tatlı keyfin, bir dokunuş uzağında.',
                        style: TextStyle(
                          color: Color(0xFF8D7667),
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton.filledTonal(
                  onPressed: () {},
                  icon: const Icon(Icons.search_rounded),
                  tooltip: 'İşletme veya ürün ara',
                ),
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
          sliver: SliverToBoxAdapter(
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                gradient: const LinearGradient(
                  colors: [Color(0xFF4A2B20), Color(0xFF75452E)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: const Row(
                children: [
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Bugün kendini\nşımart! 🧇',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 23,
                            height: 1.15,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        SizedBox(height: 8),
                        Text(
                          'Yakınındaki waffle lezzetlerini keşfet.',
                          style: TextStyle(
                            color: Color(0xFFF4DDC7),
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(
                    Icons.icecream_rounded,
                    color: Color(0xFFFFD69B),
                    size: 76,
                  ),
                ],
              ),
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          sliver: SliverToBoxAdapter(
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'Ne yemek istersin?',
                    style: TextStyle(
                      color: Color(0xFF4A2B20),
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () {},
                  child: const Text('Tümünü gör'),
                ),
              ],
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: SizedBox(
            height: 82,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              scrollDirection: Axis.horizontal,
              itemCount: _categories.length,
              separatorBuilder: (_, __) => const SizedBox(width: 9),
              itemBuilder: (context, index) {
                final category = _categories[index];
                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 15),
                  decoration: BoxDecoration(
                    color: index == 0
                        ? const Color(0xFF4A2B20)
                        : Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: const Color(0xFFF0E5D8),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        category.$2,
                        size: 18,
                        color: index == 0
                            ? Colors.white
                            : const Color(0xFF805B45),
                      ),
                      const SizedBox(width: 7),
                      Text(
                        category.$1,
                        style: TextStyle(
                          color: index == 0
                              ? Colors.white
                              : const Color(0xFF4A2B20),
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
        const SliverToBoxAdapter(child: NearbyBusinessesSection()),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
          sliver: SliverToBoxAdapter(
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'Öne çıkan lezzetler',
                    style: TextStyle(
                      color: Color(0xFF4A2B20),
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () {},
                  child: const Text('Menüyü keşfet'),
                ),
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          sliver: SliverList(
            delegate: SliverChildBuilderDelegate(
              (context, index) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: ProductCard(product: _products[index]),
              ),
              childCount: _products.length,
            ),
          ),
        ),
      ],
    );
  }
}

class Product {
  const Product({
    required this.name,
    required this.description,
    required this.price,
    required this.tag,
    required this.icon,
  });

  final String name;
  final String description;
  final String price;
  final String tag;
  final IconData icon;
}

class ProductCard extends StatelessWidget {
  const ProductCard({required this.product, super.key});

  final Product product;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Container(
              width: 88,
              height: 88,
              decoration: BoxDecoration(
                color: const Color(0xFFFFE8C8),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(
                product.icon,
                color: const Color(0xFF9A5C2D),
                size: 38,
              ),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    product.tag.toUpperCase(),
                    style: const TextStyle(
                      color: Color(0xFFC17B36),
                      fontSize: 9,
                      letterSpacing: 0.8,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    product.name,
                    style: const TextStyle(
                      color: Color(0xFF4A2B20),
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    product.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFF8D7667),
                      fontSize: 11,
                    ),
                  ),
                  const SizedBox(height: 7),
                  Text(
                    product.price,
                    style: const TextStyle(
                      color: Color(0xFF4A2B20),
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            ),
            IconButton.filled(
              onPressed: () {},
              icon: const Icon(Icons.add_rounded),
              tooltip: 'Sepete ekle',
            ),
          ],
        ),
      ),
    );
  }
}

class OrdersPage extends StatelessWidget {
  const OrdersPage({super.key});

  @override
  Widget build(BuildContext context) => const EmptyFeaturePage(
        icon: Icons.receipt_long_outlined,
        title: 'Siparişlerin burada',
        description:
            'Verdiğin siparişleri ve hazırlanma durumlarını buradan takip edebilirsin.',
      );
}

class ClubPage extends StatelessWidget {
  const ClubPage({super.key});

  @override
  Widget build(BuildContext context) => const EmptyFeaturePage(
        icon: Icons.stars_outlined,
        title: 'Wafflecım Club',
        description:
            'Favori işletmelerinden puan kazan, kuponlarını ve ödüllerini burada gör.',
      );
}

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context) => const EmptyFeaturePage(
        icon: Icons.person_outline,
        title: 'Profilim',
        description:
            'Hesap bilgilerin, adreslerin ve favori işletmelerin burada olacak.',
      );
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
            Icon(icon, size: 54, color: const Color(0xFFD58A3A)),
            const SizedBox(height: 16),
            Text(
              title,
              style: const TextStyle(
                color: Color(0xFF4A2B20),
                fontSize: 22,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              description,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Color(0xFF8D7667),
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
