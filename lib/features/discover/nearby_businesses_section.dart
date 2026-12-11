import 'package:material_ui/material_ui.dart';

import '../../core/backend.dart';
import '../../core/delivery_availability.dart';
import '../../data/models/business.dart';
import '../business/business_detail_page.dart';
import '../favorites/favorite_button.dart';

class NearbyBusinessesSection extends StatefulWidget {
  const NearbyBusinessesSection({super.key});

  @override
  State<NearbyBusinessesSection> createState() => _NearbyBusinessesSectionState();
}

class _NearbyBusinessesSectionState extends State<NearbyBusinessesSection> {
  late Future<List<Business>> _businessesFuture;

  @override
  void initState() {
    super.initState();
    DeliveryAvailability.revision.addListener(_onAddressChanged);
    _businessesFuture = _loadBusinesses();
  }

  @override
  void dispose() {
    DeliveryAvailability.revision.removeListener(_onAddressChanged);
    super.dispose();
  }

  void _onAddressChanged() {
    if (mounted) setState(() => _businessesFuture = _loadBusinesses());
  }

  Future<List<Business>> _loadBusinesses() async {
    if (!Backend.isInitialized) return [];
    final availableIds = await DeliveryAvailability.deliverableBusinessIdsForDefaultAddress();
    if (availableIds.isEmpty) return [];
    final rows = await Backend.client
        .from('businesses')
        .select(
          'id,name,description,logo_url,cover_url,city,district,pickup_enabled,delivery_enabled,estimated_prep_minutes,business_rating_summary(average_rating,rating_count)',
        )
        .eq('status', 'active')
        .inFilter('id', availableIds.toList())
        .order('created_at');

    final businesses = rows
        .map((row) => Business.fromJson(Map<String, dynamic>.from(row)))
        .toList();
    businesses.sort((a, b) {
      final ratingOrder = b.averageRating.compareTo(a.averageRating);
      if (ratingOrder != 0) return ratingOrder;
      final countOrder = b.ratingCount.compareTo(a.ratingCount);
      if (countOrder != 0) return countOrder;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    return businesses;
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Popüler işletmeler',
            style: TextStyle(
              color: Color(0xFF17131C),
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 12),
          FutureBuilder<List<Business>>(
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
                  icon: Icons.wifi_off_rounded,
                  message: 'İşletmeler şu anda yüklenemedi. Tekrar deneyebilirsin.',
                  action: TextButton(
                    onPressed: () => setState(() => _businessesFuture = _loadBusinesses()),
                    child: const Text('Yenile'),
                  ),
                );
              }
              final businesses = snapshot.data ?? const <Business>[];
              if (businesses.isEmpty) {
                return const _MessageCard(
                  icon: Icons.storefront_outlined,
                  message:
                      'Henüz bu bölgeye gelmedik. Yakında burada olacağız!',
                );
              }
              return Column(
                children: [
                  for (final business in businesses)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _BusinessCard(
                        business: business,
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => BusinessDetailPage(business: business),
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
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
  State<FeaturedProductsSection> createState() => _FeaturedProductsSectionState();
}

class _FeaturedProductsSectionState extends State<FeaturedProductsSection> {
  late Future<List<Map<String, dynamic>>> _productsFuture;

  @override
  void initState() {
    super.initState();
    DeliveryAvailability.revision.addListener(_onAddressChanged);
    _productsFuture = _loadProducts();
  }

  @override
  void didUpdateWidget(covariant FeaturedProductsSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.categoryName != widget.categoryName) {
      _productsFuture = _loadProducts(widget.categoryName);
    }
  }

  @override
  void dispose() {
    DeliveryAvailability.revision.removeListener(_onAddressChanged);
    super.dispose();
  }

  void _onAddressChanged() {
    if (mounted) setState(() => _productsFuture = _loadProducts(widget.categoryName));
  }

  Future<List<Map<String, dynamic>>> _loadProducts([String? categoryName]) async {
    if (!Backend.isInitialized) return [];
    final availableIds = await DeliveryAvailability.deliverableBusinessIdsForDefaultAddress();
    if (availableIds.isEmpty) return [];
    final businesses = await Backend.client
        .from('businesses')
        .select(
          'id,name,business_rating_summary(average_rating,rating_count)',
        )
        .eq('status', 'active')
        .inFilter('id', availableIds.toList());

    final businessById = <String, Map<String, dynamic>>{};
    for (final row in businesses) {
      final business = Map<String, dynamic>.from(row);
      final rawSummary = business['business_rating_summary'];
      final summary = rawSummary is List
          ? (rawSummary.isEmpty ? <String, dynamic>{} : Map<String, dynamic>.from(rawSummary.first))
          : rawSummary is Map
              ? Map<String, dynamic>.from(rawSummary)
              : <String, dynamic>{};
      businessById[business['id'] as String] = {
        'name': business['name'] as String? ?? 'İşletme',
        'average_rating': (summary['average_rating'] as num?)?.toDouble() ?? 0.0,
        'rating_count': (summary['rating_count'] as num?)?.toInt() ?? 0,
      };
    }
    if (businessById.isEmpty) return [];

    var productQuery = Backend.client
        .from('products')
        .select('id,name,description,image_url,price,business_id,category_id')
        .eq('is_available', true)
        .inFilter('business_id', businessById.keys.toList());

    final normalizedCategory = categoryName?.trim();
    Set<String> matchingCategoryIds = {};
    if (normalizedCategory != null && normalizedCategory.isNotEmpty) {
      final categoryRows = await Backend.client
          .from('business_categories')
          .select('id')
          .eq('is_active', true)
          .ilike('name', '%$normalizedCategory%');
      matchingCategoryIds = categoryRows
          .map((row) => row['id'] as String)
          .toSet();
    }

    final rows = await productQuery;
    final products = rows
        .where((row) {
          if (!businessById.containsKey(row['business_id'])) return false;
          if (normalizedCategory == null || normalizedCategory.isEmpty) return true;
          final name = (row['name'] as String? ?? '').toLowerCase();
          final description = (row['description'] as String? ?? '').toLowerCase();
          final categoryId = row['category_id'] as String?;
          return name.contains(normalizedCategory.toLowerCase()) ||
              description.contains(normalizedCategory.toLowerCase()) ||
              (categoryId != null && matchingCategoryIds.contains(categoryId));
        })
        .map((row) {
          final business = businessById[row['business_id']]!;
          return <String, dynamic>{
            ...Map<String, dynamic>.from(row),
            'business_name': business['name'],
            'business_rating': business['average_rating'],
            'business_rating_count': business['rating_count'],
          };
        })
        .toList();
    products.sort((a, b) {
      final ratingOrder = (b['business_rating'] as double)
          .compareTo(a['business_rating'] as double);
      if (ratingOrder != 0) return ratingOrder;
      final countOrder = (b['business_rating_count'] as int)
          .compareTo(a['business_rating_count'] as int);
      if (countOrder != 0) return countOrder;
      return (b['id'] as String).compareTo(a['id'] as String);
    });
    return products.take(8).toList();
  }

  @override
  Widget build(BuildContext context) {
    final selectedCategory = widget.categoryName?.trim();
    final hasCategory = selectedCategory != null && selectedCategory.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  hasCategory ? '$selectedCategory ürünleri' : 'Öne çıkan lezzetler',
                  style: const TextStyle(
                    color: Color(0xFF17131C),
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              if (hasCategory)
                TextButton(
                  onPressed: widget.onClearCategory,
                  child: const Text('Tümünü göster'),
                ),
            ],
          ),
          const SizedBox(height: 12),
          FutureBuilder<List<Map<String, dynamic>>>(
            future: _productsFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const SizedBox(
                    height: 100,
                    child: Center(child: CircularProgressIndicator()));
              }
              if (snapshot.hasError) {
                return const _MessageCard(
                    icon: Icons.wifi_off_rounded,
                    message: 'Popüler ürünler şu anda yüklenemedi.');
              }
              final products = snapshot.data ?? const <Map<String, dynamic>>[];
              if (products.isEmpty) {
                return _MessageCard(
                  icon: Icons.search_off_rounded,
                  message: hasCategory
                      ? 'Bu kategoride teslimat yapabilen işletmelerde ürün bulamadık.'
                      : 'Şu anda öne çıkan ürün bulunmuyor.',
                  action: hasCategory && widget.onClearCategory != null
                      ? TextButton(
                          onPressed: widget.onClearCategory,
                          child: const Text('Tüm ürünleri göster'),
                        )
                      : null,
                );
              }
              return GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: products.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                  childAspectRatio: 0.82,
                ),
                itemBuilder: (context, index) {
                  final product = products[index];
                  final imageUrl = product['image_url'] as String?;
                  return Card(
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () async {
                        final businessRows = await Backend.client
                            .from('businesses')
                            .select('id,name,description,logo_url,cover_url,city,district,pickup_enabled,delivery_enabled,estimated_prep_minutes')
                            .eq('id', product['business_id'] as String)
                            .limit(1);
                        if (businessRows.isEmpty || !context.mounted) return;
                        final business = Business.fromJson(
                            Map<String, dynamic>.from(businessRows.first));
                        Navigator.of(context).push(MaterialPageRoute(
                            builder: (_) => BusinessDetailPage(business: business)));
                      },
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                SizedBox(
                                  width: double.infinity,
                                  child: imageUrl == null || imageUrl.isEmpty
                                      ? const ColoredBox(
                                          color: Color(0xFFFCF1F6),
                                          child: Icon(Icons.icecream_rounded,
                                              color: Color(0xFFB85A91), size: 42))
                                      : Image.network(imageUrl,
                                          fit: BoxFit.cover,
                                          errorBuilder: (_, __, ___) =>
                                              const ColoredBox(
                                            color: Color(0xFFFCF1F6),
                                            child: Icon(Icons.icecream_rounded,
                                                color: Color(0xFFB85A91), size: 42),
                                          )),
                                ),
                                Positioned(
                                  top: 5,
                                  right: 5,
                                  child: DecoratedBox(
                                    decoration: const BoxDecoration(
                                      color: Color(0xE6FFF7F8),
                                      shape: BoxShape.circle,
                                    ),
                                    child: FavoriteButton(
                                      productId: product['id'] as String,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(10, 8, 10, 9),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(product['name'] as String,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        color: Color(0xFF17131C),
                                        fontWeight: FontWeight.w800,
                                        fontSize: 12)),
                                const SizedBox(height: 3),
                                Text(product['business_name'] as String,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        color: Color(0xFF766A78), fontSize: 10)),
                                const SizedBox(height: 3),
                                Row(
                                  children: [
                                    const Icon(Icons.star_rounded,
                                        color: Color(0xFFD9AD65), size: 14),
                                    const SizedBox(width: 2),
                                    Text(
                                      (product['business_rating_count'] as int) == 0
                                          ? 'Yeni işletme'
                                          : (product['business_rating'] as double).toStringAsFixed(1),
                                      style: const TextStyle(
                                        color: Color(0xFFB85A91),
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 5),
                                Text('₺${(product['price'] as num).toStringAsFixed(0)}',
                                    style: const TextStyle(
                                        color: Color(0xFFB85A91),
                                        fontWeight: FontWeight.w900,
                                        fontSize: 15)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ],
      ),
    );
  }
}

class _BusinessCard extends StatelessWidget {
  const _BusinessCard({required this.business, required this.onTap});

  final Business business;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final location = [business.district, business.city]
        .where((part) => part != null && part.isNotEmpty)
        .join(', ');

    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(15),
              child: SizedBox(
                width: 76,
                height: 76,
                child: business.logoUrl == null || business.logoUrl!.isEmpty
                    ? const ColoredBox(
                        color: Color(0xFFFCF1F6),
                        child: Icon(
                          Icons.storefront_rounded,
                          color: Color(0xFFB85A91),
                          size: 34,
                        ),
                      )
                    : Image.network(
                        business.logoUrl!,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => const ColoredBox(
                          color: Color(0xFFFCF1F6),
                          child: Icon(
                            Icons.storefront_rounded,
                            color: Color(0xFFB85A91),
                            size: 34,
                          ),
                        ),
                      ),
              ),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    business.name,
                    style: const TextStyle(
                      color: Color(0xFF17131C),
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (location.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      location,
                      style: const TextStyle(
                        color: Color(0xFF766A78),
                        fontSize: 11,
                      ),
                    ),
                  ],
                  const SizedBox(height: 5),
                  Row(
                    children: [
                      const Icon(Icons.star_rounded, size: 16, color: Color(0xFFD9AD65)),
                      const SizedBox(width: 3),
                      Text(
                        business.ratingCount == 0
                            ? 'Yeni işletme'
                            : '${business.averageRating.toStringAsFixed(1)} · ${business.ratingCount} değerlendirme',
                        style: const TextStyle(
                          color: Color(0xFFB85A91),
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 7),
                  Wrap(
                    spacing: 10,
                    children: [
                      if (business.deliveryEnabled)
                        const _ServiceLabel(
                          icon: Icons.delivery_dining,
                          label: 'Teslimat',
                        ),
                      _ServiceLabel(
                        icon: Icons.schedule_rounded,
                        label: '${business.estimatedPrepMinutes} dk',
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              color: Color(0xFFB85A91),
            ),
          ],
        ),
      ),
      ),
    );
  }
}

class _ServiceLabel extends StatelessWidget {
  const _ServiceLabel({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: const Color(0xFFB85A91)),
          const SizedBox(width: 3),
          Text(
            label,
            style: const TextStyle(
              color: Color(0xFF766A78),
              fontSize: 10,
            ),
          ),
        ],
      );
}

class _MessageCard extends StatelessWidget {
  const _MessageCard({
    required this.icon,
    required this.message,
    this.action,
  });

  final IconData icon;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Icon(icon, color: const Color(0xFFB85A91), size: 26),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  message,
                  style: const TextStyle(
                    color: Color(0xFF766A78),
                    fontSize: 12,
                    height: 1.4,
                  ),
                ),
              ),
              if (action != null) action!,
            ],
          ),
        ),
      );
}
