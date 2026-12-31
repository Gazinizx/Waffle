import 'package:material_ui/material_ui.dart';

import '../../core/dessert_art.dart';

import '../../core/delivery_availability.dart';
import '../../core/money.dart';
import '../../data/models/business.dart';
import '../addresses/delivery_address_banner.dart';
import '../business/business_detail_page.dart';
import '../favorites/favorite_button.dart';
import 'discovery_catalog.dart';

class NearbyBusinessesSection extends StatefulWidget {
  const NearbyBusinessesSection({super.key});

  @override
  State<NearbyBusinessesSection> createState() =>
      _NearbyBusinessesSectionState();
}

class _NearbyBusinessesSectionState extends State<NearbyBusinessesSection> {
  late Future<List<Business>?> _businessesFuture;

  @override
  void initState() {
    super.initState();
    DeliveryAvailability.revision.addListener(_refresh);
    _businessesFuture = loadNearbyBusinesses();
  }

  @override
  void dispose() {
    DeliveryAvailability.revision.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() => setState(() {
    _businessesFuture = loadNearbyBusinesses();
  });

  @override
  Widget build(BuildContext context) => FutureBuilder<List<Business>?>(
    future: _businessesFuture,
    builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.waiting) {
        return const Padding(
          padding: EdgeInsets.all(24),
          child: Center(child: CircularProgressIndicator()),
        );
      }
      if (snapshot.hasError) {
        return _MessageCard(
          message: 'İşletmeler yüklenemedi.',
          retry: _refresh,
        );
      }
      final businesses = snapshot.data;
      // The home header already invites guests to choose their address.
      if (businesses == null) return const SizedBox.shrink();
      if (businesses.isEmpty) {
        return const _MessageCard(
          message: 'Şu anda adresine teslimat yapan işletme bulunamadı.',
        );
      }
      return Padding(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Popüler işletmeler',
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
            ),
            for (final business in businesses)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: DiscoveryBusinessCard(business: business),
              ),
          ],
        ),
      );
    },
  );
}

class FeaturedProductsSection extends StatefulWidget {
  const FeaturedProductsSection({
    this.categoryName,
    this.onClearCategory,
    super.key,
  });

  final String? categoryName;
  final VoidCallback? onClearCategory;

  @override
  State<FeaturedProductsSection> createState() =>
      _FeaturedProductsSectionState();
}

typedef _Product = ({Business business, Map<String, dynamic> row});

class _FeaturedProductsSectionState extends State<FeaturedProductsSection> {
  late Future<List<_Product>?> _productsFuture;
  int _visibleCount = 8;

  @override
  void initState() {
    super.initState();
    DeliveryAvailability.revision.addListener(_refresh);
    _productsFuture = _loadProducts();
  }

  @override
  void didUpdateWidget(covariant FeaturedProductsSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.categoryName != widget.categoryName) {
      _visibleCount = 8;
      _productsFuture = _loadProducts();
    }
  }

  @override
  void dispose() {
    DeliveryAvailability.revision.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() => setState(() {
    _visibleCount = 8;
    _productsFuture = _loadProducts();
  });

  Future<List<_Product>?> _loadProducts() async {
    final category = widget.categoryName?.trim() ?? '';
    final businesses = await loadNearbyBusinesses();
    if (businesses == null) return null;
    final rows = await loadMatchingProducts(businesses, category);
    final byShop = <String, List<Map<String, dynamic>>>{};
    for (final row in rows) {
      (byShop[row['business_id'] as String] ??= []).add(row);
    }
    // Preserve the same rating order as the nearby shop list.
    final products = [
      for (final business in businesses)
        for (final row in byShop[business.id] ?? const <Map<String, dynamic>>[])
          (business: business, row: row),
    ];
    return category.isEmpty ? products.take(8).toList() : products;
  }

  @override
  Widget build(BuildContext context) {
    final category = widget.categoryName?.trim() ?? '';
    return FutureBuilder<List<_Product>?>(
      future: _productsFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const SizedBox(
            height: 100,
            child: Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.hasError) {
          return _MessageCard(message: 'Ürünler yüklenemedi.', retry: _refresh);
        }
        final products = snapshot.data;
        if (category.isEmpty && (products == null || products.isEmpty)) {
          return const SizedBox.shrink();
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      category.isEmpty ? 'Öne çıkan lezzetler' : category,
                      style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  if (category.isNotEmpty)
                    IconButton(
                      tooltip: 'Kategori filtresini kaldır',
                      onPressed: widget.onClearCategory,
                      icon: const Icon(Icons.close_rounded),
                    ),
                ],
              ),
            ),
            if (products == null)
              const DeliveryAddressBanner()
            else if (products.isEmpty)
              const _MessageCard(
                message: 'Bu kategoride adresine teslim edilebilecek ürün yok.',
              )
            else
              LayoutBuilder(
                builder: (context, constraints) {
                  final scale = MediaQuery.textScalerOf(context);
                  final columns =
                      ((constraints.maxWidth - 24) / (scale.scale(14) * 10))
                          .floor()
                          .clamp(1, 4)
                          .toInt();
                  final width =
                      (constraints.maxWidth - 36 - (columns - 1) * 12) /
                      columns;
                  // Reserve space for both label lines and the full price even
                  // when accessibility text scaling is enabled.
                  final height =
                      width * .8 +
                      36 +
                      scale.scale(15) * 2.6 +
                      scale.scale(12) * 1.3 +
                      scale.scale(16) * 1.3;
                  return GridView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    primary: false,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: products.length > _visibleCount
                        ? _visibleCount
                        : products.length,
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: columns,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                      mainAxisExtent: height,
                    ),
                    itemBuilder: (context, index) {
                      final product = products[index];
                      return FeaturedProductCard(
                        key: ValueKey(product.row['id']),
                        business: product.business,
                        product: product.row,
                      );
                    },
                  );
                },
              ),
            if (products != null && products.length > _visibleCount)
              Center(
                child: TextButton.icon(
                  onPressed: () => setState(() => _visibleCount += 8),
                  label: const Text('Daha fazla göster'),
                  icon: const Icon(Icons.expand_more),
                ),
              ),
          ],
        );
      },
    );
  }
}

class FeaturedProductCard extends StatelessWidget {
  const FeaturedProductCard({
    required this.product,
    required this.business,
    super.key,
  });
  final Map<String, dynamic> product;
  final Business business;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final image = product['image_url'] as String?;
    final id = product['id'] as String;
    final placeholder = DessertArt(product['name'] as String);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) =>
                BusinessDetailPage(business: business, initialProductId: id),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (image == null || image.isEmpty)
                    placeholder
                  else
                    Image.network(
                      image,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => placeholder,
                    ),
                  Positioned(
                    top: 6,
                    right: 6,
                    child: Material(
                      shape: const CircleBorder(),
                      color: const Color(0xF7FFFFFF),
                      child: FavoriteButton(productId: id),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    business.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      height: 1.3,
                      color: Color(0xFF775465),
                    ),
                  ),
                  const SizedBox(height: 3),
                  SizedBox(
                    height: MediaQuery.textScalerOf(context).scale(15) * 2.6,
                    child: Text(
                      product['name'] as String,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        height: 1.25,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      formatLira(product['price'] as num),
                      style: TextStyle(
                        color: primary,
                        fontSize: 16,
                        height: 1.3,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class DiscoveryBusinessCard extends StatelessWidget {
  const DiscoveryBusinessCard({required this.business, super.key});
  final Business business;

  @override
  Widget build(BuildContext context) {
    final location = [
      business.district,
      business.city,
    ].whereType<String>().where((part) => part.isNotEmpty).join(', ');
    final primary = Theme.of(context).colorScheme.primary;
    final fallback = ColoredBox(
      color: const Color(0xFFFFEAF0),
      child: Icon(Icons.storefront_rounded, color: primary, size: 32),
    );
    final logo = business.logoUrl;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => BusinessDetailPage(business: business),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: SizedBox.square(
                  dimension: 68,
                  child: logo == null || logo.isEmpty
                      ? fallback
                      : Image.network(
                          logo,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => fallback,
                        ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      business.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (location.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        location,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          color: Color(0xFF775465),
                        ),
                      ),
                    ],
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 12,
                      runSpacing: 4,
                      children: [
                        _Detail(
                          icon: Icons.star_rounded,
                          label: business.ratingCount == 0
                              ? 'Yeni işletme'
                              : '${business.averageRating.toStringAsFixed(1).replaceFirst('.', ',')} (${business.ratingCount})',
                        ),
                        _Detail(
                          icon: Icons.schedule_rounded,
                          label: '${business.estimatedPrepMinutes} dk',
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: primary),
            ],
          ),
        ),
      ),
    );
  }
}

class _Detail extends StatelessWidget {
  const _Detail({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 16, color: Theme.of(context).colorScheme.primary),
      const SizedBox(width: 4),
      Flexible(
        child: Text(
          label,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
        ),
      ),
    ],
  );
}

class _MessageCard extends StatelessWidget {
  const _MessageCard({required this.message, this.retry});
  final String message;
  final VoidCallback? retry;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
    child: Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Icon(
              retry == null
                  ? Icons.storefront_outlined
                  : Icons.wifi_off_rounded,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(fontSize: 14, height: 1.4),
              ),
            ),
            if (retry != null)
              IconButton(
                tooltip: 'Yeniden dene',
                onPressed: retry,
                icon: const Icon(Icons.refresh),
              ),
          ],
        ),
      ),
    ),
  );
}
