import 'package:material_ui/material_ui.dart';

import '../../core/backend.dart';
import '../../data/models/business.dart';
import '../business/business_detail_page.dart';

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
