import 'package:material_ui/material_ui.dart';

import '../../core/backend.dart';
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
    _businessesFuture = _loadBusinesses();
  }

  Future<List<Business>> _loadBusinesses() async {
    if (!Backend.isInitialized) return [];
    final rows = await Backend.client
        .from('businesses')
        .select(
          'id,name,description,logo_url,city,district,pickup_enabled,delivery_enabled,estimated_prep_minutes',
        )
        .eq('status', 'active')
        .order('created_at');

    return rows
        .map((row) => Business.fromJson(Map<String, dynamic>.from(row)))
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Yakınındaki işletmeler',
            style: TextStyle(
              color: Color(0xFFF7F0E8),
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
                      'Henüz yayında işletme yok. Yeni waffle noktaları eklendikçe burada görünecek.',
                );
              }
              return SizedBox(
                height: 132,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: businesses.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 10),
                  itemBuilder: (context, index) {
                    final business = businesses[index];
                    return SizedBox(
                      width: 292,
                      child: _BusinessCard(
                        business: business,
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => BusinessDetailPage(business: business),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class FeaturedProductsSection extends StatefulWidget {
  const FeaturedProductsSection({super.key});

  @override
  State<FeaturedProductsSection> createState() => _FeaturedProductsSectionState();
}

class _FeaturedProductsSectionState extends State<FeaturedProductsSection> {
  late Future<List<Map<String, dynamic>>> _productsFuture;

  @override
  void initState() {
    super.initState();
    _productsFuture = _loadProducts();
  }

  Future<List<Map<String, dynamic>>> _loadProducts() async {
    if (!Backend.isInitialized) return [];
    final rows = await Backend.client
        .from('products')
        .select('id,name,description,image_url,price,business_id')
        .eq('is_available', true)
        .order('created_at', ascending: false)
        .limit(8);
    if (rows.isEmpty) return [];
    final ids = rows.map((row) => row['business_id'] as String).toSet().toList();
    final businesses = await Backend.client
        .from('businesses')
        .select('id,name,description,logo_url,city,district,pickup_enabled,delivery_enabled,estimated_prep_minutes')
        .eq('status', 'active')
        .inFilter('id', ids);
    final names = <String, String>{
      for (final row in businesses) row['id'] as String: row['name'] as String,
    };
    return rows
        .where((row) => names.containsKey(row['business_id']))
        .map((row) => <String, dynamic>{
              ...Map<String, dynamic>.from(row),
              'business_name': names[row['business_id']],
            })
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Popüler ürünler',
              style: TextStyle(
                  color: Color(0xFFFFF4E8),
                  fontSize: 18,
                  fontWeight: FontWeight.w900)),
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
              if (products.isEmpty) return const SizedBox.shrink();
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
                            .select('id,name,description,logo_url,city,district,pickup_enabled,delivery_enabled,estimated_prep_minutes')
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
                                          color: Color(0xFF21130B),
                                          child: Icon(Icons.icecream_rounded,
                                              color: Color(0xFFFF9818), size: 42))
                                      : Image.network(imageUrl,
                                          fit: BoxFit.cover,
                                          errorBuilder: (_, __, ___) =>
                                              const ColoredBox(
                                            color: Color(0xFF21130B),
                                            child: Icon(Icons.icecream_rounded,
                                                color: Color(0xFFFF9818), size: 42),
                                          )),
                                ),
                                Positioned(
                                  top: 5,
                                  right: 5,
                                  child: DecoratedBox(
                                    decoration: const BoxDecoration(
                                      color: Color(0xCC100D0B),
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
                                        color: Color(0xFFFFF4E8),
                                        fontWeight: FontWeight.w800,
                                        fontSize: 12)),
                                const SizedBox(height: 3),
                                Text(product['business_name'] as String,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        color: Color(0xFFB8A99B), fontSize: 10)),
                                const SizedBox(height: 5),
                                Text('₺${(product['price'] as num).toStringAsFixed(0)}',
                                    style: const TextStyle(
                                        color: Color(0xFFFF9818),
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
                        color: Color(0xFF21130B),
                        child: Icon(
                          Icons.storefront_rounded,
                          color: Color(0xFFFF9818),
                          size: 34,
                        ),
                      )
                    : Image.network(
                        business.logoUrl!,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => const ColoredBox(
                          color: Color(0xFF2A1D14),
                          child: Icon(
                            Icons.storefront_rounded,
                            color: Color(0xFF9A5C2D),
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
                      color: Color(0xFFF7F0E8),
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (location.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      location,
                      style: const TextStyle(
                        color: Color(0xFFB8A99B),
                        fontSize: 11,
                      ),
                    ),
                  ],
                  const SizedBox(height: 7),
                  Wrap(
                    spacing: 10,
                    children: [
                      if (business.pickupEnabled)
                        const _ServiceLabel(
                          icon: Icons.shopping_bag_outlined,
                          label: 'Gel-al',
                        ),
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
              color: Color(0xFFFF9818),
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
          Icon(icon, size: 13, color: const Color(0xFF9A5C2D)),
          const SizedBox(width: 3),
          Text(
            label,
            style: const TextStyle(
              color: Color(0xFFB8A99B),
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
              Icon(icon, color: const Color(0xFFD58A3A), size: 26),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  message,
                  style: const TextStyle(
                    color: Color(0xFFB8A99B),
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
