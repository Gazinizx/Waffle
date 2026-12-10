import 'package:material_ui/material_ui.dart';

import '../../core/backend.dart';
import '../../core/delivery_availability.dart';
import '../../data/models/business.dart';
import '../business/business_detail_page.dart';

class SearchPage extends StatefulWidget {
  const SearchPage({this.initialQuery = '', super.key});
  final String initialQuery;

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  late final TextEditingController _query;
  Future<List<Business>>? _results;

  @override
  void initState() {
    super.initState();
    _query = TextEditingController(text: widget.initialQuery);
    DeliveryAvailability.revision.addListener(_onAddressChanged);
    if (widget.initialQuery.trim().isNotEmpty) {
      _search();
    }
  }

  void _onAddressChanged() {
    if (mounted && _results != null) {
      setState(() => _results = _loadResults(_query.text));
    }
  }

  @override
  void dispose() {
    DeliveryAvailability.revision.removeListener(_onAddressChanged);
    _query.dispose();
    super.dispose();
  }

  Future<List<Business>> _loadResults(String rawQuery) async {
    final query = rawQuery.trim();
    final availableIds = await DeliveryAvailability.deliverableBusinessIdsForDefaultAddress();
    if (availableIds.isEmpty) return [];
    if (query.isEmpty) {
      final rows = await Backend.client.from('businesses')
          .select('id,name,description,logo_url,city,district,pickup_enabled,delivery_enabled,estimated_prep_minutes')
          .eq('status', 'active')
          .inFilter('id', availableIds.toList())
          .order('created_at');
      return rows.map((row) => Business.fromJson(Map<String, dynamic>.from(row))).toList();
    }

    final pattern = '%' + query + '%';
    final results = await Future.wait([
      Backend.client.from('businesses')
          .select('id,name,description,logo_url,city,district,pickup_enabled,delivery_enabled,estimated_prep_minutes')
          .eq('status', 'active').inFilter('id', availableIds.toList()).ilike('name', pattern),
      Backend.client.from('businesses')
          .select('id,name,description,logo_url,city,district,pickup_enabled,delivery_enabled,estimated_prep_minutes')
          .eq('status', 'active').inFilter('id', availableIds.toList()).ilike('city', pattern),
      Backend.client.from('businesses')
          .select('id,name,description,logo_url,city,district,pickup_enabled,delivery_enabled,estimated_prep_minutes')
          .eq('status', 'active').inFilter('id', availableIds.toList()).ilike('district', pattern),
      Backend.client.from('products')
          .select('business_id').eq('is_available', true).ilike('name', pattern),
      Backend.client.from('products')
          .select('business_id').eq('is_available', true).ilike('description', pattern),
      Backend.client.from('business_categories')
          .select('id').eq('is_active', true).ilike('name', pattern),
    ]);

    final businessById = <String, Map<String, dynamic>>{};
    for (final rows in results.take(3)) {
      for (final row in rows as List) {
        final business = Map<String, dynamic>.from(row as Map);
        businessById[business['id'] as String] = business;
      }
    }
    final businessIds = <String>{
      ...businessById.keys,
      ...(results[3] as List).map((row) => row['business_id'] as String),
      ...(results[4] as List).map((row) => row['business_id'] as String),
    };

    final categoryIds = (results[5] as List)
        .map((row) => row['id'] as String).toList();
    if (categoryIds.isNotEmpty) {
      final categoryProducts = await Backend.client.from('products')
          .select('business_id')
          .eq('is_available', true)
          .inFilter('category_id', categoryIds);
      businessIds.addAll(categoryProducts.map((row) => row['business_id'] as String));
    }

    if (businessIds.isNotEmpty) {
      final missingIds = businessIds.difference(businessById.keys.toSet());
      if (missingIds.isNotEmpty) {
        final extra = await Backend.client.from('businesses')
            .select('id,name,description,logo_url,city,district,pickup_enabled,delivery_enabled,estimated_prep_minutes')
            .eq('status', 'active')
            .inFilter('id', missingIds.intersection(availableIds).toList());
        for (final row in extra) {
          final business = Map<String, dynamic>.from(row);
          businessById[business['id'] as String] = business;
        }
      }
    }

    return businessById.values
        .map((row) => Business.fromJson(row))
        .toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  }

  void _search() {
    setState(() {
      _results = _loadResults(_query.text);
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Keşfet')),
    body: Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 14),
          child: Row(children: [
            Expanded(
              child: TextField(
                controller: _query,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => _search(),
                decoration: InputDecoration(
                  hintText: 'Waffle, çikolata veya işletme ara',
                  prefixIcon: const Icon(Icons.search),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
                ),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(
              onPressed: _search,
              child: const Icon(Icons.arrow_forward),
            ),
          ]),
        ),
        if (_results == null)
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
            child: Wrap(
              spacing: 8,
              runSpacing: 6,
              children: ['Waffle', 'Çikolata', 'Meyveli', 'İçecek']
                  .map((item) => ActionChip(
                        avatar: const Icon(Icons.search_rounded, size: 15),
                        label: Text(item),
                        onPressed: () {
                          _query.text = item;
                          _search();
                        },
                      ))
                  .toList(),
            ),
          ),
        Expanded(
          child: _results == null
              ? const Center(child: Text('Aramak istediğin kelimeyi yaz.'))
              : FutureBuilder<List<Business>>(
                  future: _results,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    if (snapshot.hasError) {
                      return Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                        const Text('Arama yapılamadı.'),
                        TextButton(onPressed: _search, child: const Text('Yeniden dene')),
                      ]));
                    }
                    final businesses = snapshot.data ?? const <Business>[];
                    if (businesses.isEmpty) {
                      return const Center(child: Text('Eşleşen işletme veya ürün bulunamadı.'));
                    }
                    return ListView.separated(
                      padding: const EdgeInsets.fromLTRB(18, 4, 18, 24),
                      itemCount: businesses.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 9),
                      itemBuilder: (context, index) {
                        final business = businesses[index];
                        final location = [business.district, business.city]
                            .where((part) => part != null && part.isNotEmpty)
                            .join(', ');
                        return Card(
                          child: ListTile(
                            leading: ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: SizedBox(
                                width: 58,
                                height: 58,
                                child: business.logoUrl == null || business.logoUrl!.isEmpty
                                    ? const ColoredBox(
                                        color: Color(0xFFFFF1E7),
                                        child: Icon(Icons.storefront_rounded, color: Color(0xFFE3A04B)),
                                      )
                                    : Image.network(
                                        business.logoUrl!,
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, __, ___) => const ColoredBox(
                                          color: Color(0xFFFFF1E7),
                                          child: Icon(Icons.storefront_rounded, color: Color(0xFFE3A04B)),
                                        ),
                                      ),
                              ),
                            ),
                            title: Text(business.name, style: const TextStyle(fontWeight: FontWeight.w800)),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(location.isEmpty ? 'Waffle işletmesi' : location),
                                const SizedBox(height: 5),
                                Wrap(
                                  spacing: 5,
                                  children: [
                                    if (business.deliveryEnabled) const Text('• Teslimat'),
                                    Text('• ${business.estimatedPrepMinutes} dk'),
                                  ],
                                ),
                              ],
                            ),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(builder: (_) => BusinessDetailPage(business: business)),
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
        ),
      ],
    ),
  );
}
