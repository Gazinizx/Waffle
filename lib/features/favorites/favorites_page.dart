import 'package:material_ui/material_ui.dart';

import '../../core/dessert_art.dart';

import '../../core/backend.dart';
import '../../core/presentation.dart';
import '../../core/money.dart';
import '../../core/delivery_availability.dart';
import '../business/business_detail_page.dart';
import '../../data/models/business.dart';

class FavoritesPage extends StatefulWidget {
  const FavoritesPage({super.key});

  @override
  State<FavoritesPage> createState() => _FavoritesPageState();
}

class _FavoritesPageState extends State<FavoritesPage> {
  late Future<List<Map<String, dynamic>>> _favoritesFuture;

  @override
  void initState() {
    super.initState();
    DeliveryAvailability.revision.addListener(_onAddressChanged);
    _favoritesFuture = _loadFavorites();
  }

  @override
  void dispose() {
    DeliveryAvailability.revision.removeListener(_onAddressChanged);
    super.dispose();
  }

  void _onAddressChanged() {
    if (mounted) {
      setState(() {
        _favoritesFuture = _loadFavorites();
      });
    }
  }

  Future<List<Map<String, dynamic>>> _loadFavorites() async {
    final user = Backend.isInitialized ? Backend.client.auth.currentUser : null;
    if (user == null) return [];
    final saved = await Backend.client
        .from('customer_favorites')
        .select('product_id,created_at')
        .eq('user_id', user.id)
        .order('created_at', ascending: false);
    final ids = saved.map((row) => row['product_id'] as String).toList();
    if (ids.isEmpty) return [];
    final availableBusinessIds =
        await DeliveryAvailability.deliverableBusinessIdsForDefaultAddress();
    if (availableBusinessIds.isEmpty) return [];
    final products = await Backend.client
        .from('products')
        .select('id,name,description,image_url,price,business_id')
        .inFilter('id', ids)
        .inFilter('business_id', availableBusinessIds.toList())
        .eq('is_available', true)
        .or('stock_quantity.is.null,stock_quantity.gt.0');
    final businessIds = products
        .map((row) => row['business_id'] as String)
        .toSet()
        .toList();
    final businesses = businessIds.isEmpty
        ? <Map<String, dynamic>>[]
        : await Backend.client
              .from('businesses')
              .select(
                'id,name,description,logo_url,city,district,pickup_enabled,delivery_enabled,estimated_prep_minutes',
              )
              .inFilter('id', businessIds)
              .eq('status', 'active');
    final byBusiness = <String, Map<String, dynamic>>{
      for (final row in businesses)
        row['id'] as String: Map<String, dynamic>.from(row),
    };
    final byProduct = <String, Map<String, dynamic>>{
      for (final row in products)
        row['id'] as String: <String, dynamic>{
          ...Map<String, dynamic>.from(row),
          'business': byBusiness[row['business_id']],
        },
    };
    return ids
        .where((id) => byProduct[id]?['business'] != null)
        .map((id) => byProduct[id]!)
        .toList();
  }

  Future<void> _remove(String productId) async {
    final user = Backend.isInitialized ? Backend.client.auth.currentUser : null;
    if (user == null) return;
    try {
      await Backend.client
          .from('customer_favorites')
          .delete()
          .eq('user_id', user.id)
          .eq('product_id', productId);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Favori kaldırılamadı. Tekrar dene.')),
        );
      }
      return;
    }
    if (mounted) {
      setState(() {
        _favoritesFuture = _loadFavorites();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = Backend.isInitialized ? Backend.client.auth.currentUser : null;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Favorilerim'),
        actions: [
          IconButton(
            tooltip: 'Yenile',
            onPressed: () => setState(() {
              _favoritesFuture = _loadFavorites();
            }),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: user == null
          ? const _FavoritesMessage(
              icon: Icons.favorite_border_rounded,
              title: 'Favorilerini görmek için giriş yap',
              message:
                  'Beğendiğin ürünleri hesabına kaydet, sonra kolayca bul.',
            )
          : FutureBuilder<List<Map<String, dynamic>>>(
              future: _favoritesFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return const _FavoritesMessage(
                    icon: Icons.wifi_off_rounded,
                    title: 'Favoriler yüklenemedi',
                    message: 'Bağlantını kontrol edip yeniden deneyebilirsin.',
                  );
                }
                final products =
                    snapshot.data ?? const <Map<String, dynamic>>[];
                if (products.isEmpty) {
                  return const _FavoritesMessage(
                    icon: Icons.favorite_border_rounded,
                    title: 'Gösterilecek favori yok',
                    message: 'Seçili adresine teslim edilen, satıştaki favorilerin burada görünür.',
                  );
                }
                return CustomScrollView(
                  physics: const BouncingScrollPhysics(),
                  slivers: [
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
                        child: Container(
                          padding: const EdgeInsets.all(19),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(24),
                            gradient: const LinearGradient(
                              colors: [
                                Color(0xFF64263F),
                                Color(0xFFB62651),
                                Color(0xFFB62651),
                              ],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x22D94C68),
                                blurRadius: 20,
                                offset: Offset(0, 8),
                              ),
                            ],
                          ),
                          child: Row(
                            children: [
                              const Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'TATLI LİSTEN',
                                      style: TextStyle(
                                        color: Color(0xFFF7EAF1),
                                        fontSize: 10,
                                        letterSpacing: 1.4,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                    SizedBox(height: 7),
                                    Text(
                                      'Sevdiğin lezzetler\nhep elinin altında.',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 19,
                                        height: 1.15,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                    SizedBox(height: 7),
                                    Text(
                                      'Favorilerini keşfet ve yeniden sipariş ver.',
                                      style: TextStyle(
                                        color: Color(0xFFF7EAF1),
                                        fontSize: 11,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                width: 62,
                                height: 62,
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: .16),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: .25),
                                  ),
                                ),
                                child: const Icon(
                                  Icons.favorite_rounded,
                                  color: Colors.white,
                                  size: 31,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                      sliver: SliverToBoxAdapter(
                        child: Row(
                          children: [
                            const Expanded(
                              child: Text(
                                'Kaydettiğin lezzetler',
                                style: TextStyle(
                                  color: Color(0xFF40202D),
                                  fontSize: 17,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 11,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF7EAF1),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                '${products.length} ürün',
                                style: const TextStyle(
                                  color: Color(0xFFB62651),
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                      sliver: SliverGrid(
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount:
                              MediaQuery.sizeOf(context).width <
                                  MediaQuery.textScalerOf(context).scale(360)
                              ? 1
                              : 2,
                          crossAxisSpacing: 12,
                          mainAxisSpacing: 12,
                          mainAxisExtent:
                              160 + MediaQuery.textScalerOf(context).scale(120),
                        ),
                        delegate: SliverChildBuilderDelegate((context, index) {
                          final item = products[index];
                          final image = item['image_url'] as String?;
                          final businessData =
                              item['business'] as Map<String, dynamic>?;
                          return GestureDetector(
                            onTap: businessData == null
                                ? null
                                : () => Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => BusinessDetailPage(
                                        business: Business.fromJson(
                                          businessData,
                                        ),
                                        initialProductId: item['id'] as String,
                                      ),
                                    ),
                                  ),
                            child: Container(
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(21),
                                border: Border.all(
                                  color: const Color(0xFFE9DDE7),
                                ),
                                boxShadow: const [
                                  BoxShadow(
                                    color: Color(0x0D3A2947),
                                    blurRadius: 13,
                                    offset: Offset(0, 4),
                                  ),
                                ],
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Stack(
                                      fit: StackFit.expand,
                                      children: [
                                        image == null || image.isEmpty
                                            ? DessertArt(item['name'] as String)
                                            : Image.network(
                                                image,
                                                fit: BoxFit.cover,
                                                errorBuilder: (_, _, _) =>
                                                    DessertArt(
                                                      item['name'] as String,
                                                    ),
                                              ),
                                        Positioned(
                                          top: 8,
                                          right: 8,
                                          child: Material(
                                            color: Colors.white.withValues(
                                              alpha: .94,
                                            ),
                                            shape: const CircleBorder(),
                                            child: IconButton(
                                              tooltip: 'Favorilerden çıkar',
                                              visualDensity:
                                                  VisualDensity.compact,
                                              onPressed: () =>
                                                  _remove(item['id'] as String),
                                              icon: const Icon(
                                                Icons.favorite_rounded,
                                                color: Color(0xFFB62651),
                                                size: 20,
                                              ),
                                            ),
                                          ),
                                        ),
                                        Positioned(
                                          left: 9,
                                          bottom: 9,
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 9,
                                              vertical: 5,
                                            ),
                                            decoration: BoxDecoration(
                                              color: Colors.black.withValues(
                                                alpha: .55,
                                              ),
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                            ),
                                            child: const Text(
                                              'FAVORİ',
                                              style: TextStyle(
                                                color: Colors.white,
                                                fontSize: 9,
                                                fontWeight: FontWeight.w900,
                                                letterSpacing: .7,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      11,
                                      10,
                                      11,
                                      11,
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          item['name'] as String,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: Color(0xFF40202D),
                                            fontWeight: FontWeight.w900,
                                            fontSize: 13,
                                          ),
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          businessData?['name'] as String? ??
                                              'Tatlıcı',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: Color(0xFF766A78),
                                            fontSize: 10,
                                          ),
                                        ),
                                        const SizedBox(height: 8),
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                formatLira(
                                                  item['price'] as num,
                                                ),
                                                style: const TextStyle(
                                                  color: Color(0xFFB62651),
                                                  fontWeight: FontWeight.w900,
                                                  fontSize: 16,
                                                ),
                                              ),
                                            ),
                                            if (businessData != null)
                                              IconButton(
                                                tooltip: 'Ürünü aç',
                                                visualDensity:
                                                    VisualDensity.compact,
                                                padding: EdgeInsets.zero,
                                                constraints:
                                                    const BoxConstraints.tightFor(
                                                      width: 34,
                                                      height: 34,
                                                    ),
                                                onPressed: () {
                                                  final business =
                                                      Business.fromJson(
                                                        businessData,
                                                      );
                                                  Navigator.of(context).push(
                                                    MaterialPageRoute(
                                                      builder: (_) =>
                                                          BusinessDetailPage(
                                                            business: business,
                                                            initialProductId:
                                                                item['id']
                                                                    as String,
                                                          ),
                                                    ),
                                                  );
                                                },
                                                icon: const Icon(
                                                  Icons.arrow_forward_rounded,
                                                  color: Color(0xFFB62651),
                                                  size: 19,
                                                ),
                                              ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }, childCount: products.length),
                      ),
                    ),
                  ],
                );
              },
            ),
    );
  }
}

class _FavoritesMessage extends StatelessWidget {
  const _FavoritesMessage({
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) =>
      PageNotice(icon: icon, title: title, body: message);
}
