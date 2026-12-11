import 'package:material_ui/material_ui.dart';

import '../../core/backend.dart';
import '../../core/delivery_availability.dart';
import '../../data/models/business.dart';
import '../business/business_detail_page.dart';

class SearchPage extends StatefulWidget {
  const SearchPage({this.initialQuery = '', this.categorySearch = false, super.key});
  final String initialQuery;
  final bool categorySearch;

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
    if (widget.categorySearch) {
      final productMatches = await Future.wait([
        Backend.client.from('products').select('business_id')
            .eq('is_available', true).ilike('name', pattern),
        Backend.client.from('products').select('business_id')
            .eq('is_available', true).ilike('description', pattern),
        Backend.client.from('business_categories').select('id')
            .eq('is_active', true).ilike('name', pattern),
      ]);
      final matchingBusinessIds = <String>{
        ...(productMatches[0] as List).map((row) => row['business_id'] as String),
        ...(productMatches[1] as List).map((row) => row['business_id'] as String),
      };
      final matchingCategoryIds = (productMatches[2] as List)
          .map((row) => row['id'] as String).toList();
      if (matchingCategoryIds.isNotEmpty) {
        final categoryProducts = await Backend.client.from('products')
            .select('business_id').eq('is_available', true)
            .inFilter('category_id', matchingCategoryIds);
        matchingBusinessIds.addAll(categoryProducts.map((row) => row['business_id'] as String));
      }
      matchingBusinessIds.retainAll(availableIds);
      if (matchingBusinessIds.isEmpty) return [];
      final matchingBusinesses = await Backend.client.from('businesses')
          .select('id,name,description,logo_url,city,district,pickup_enabled,delivery_enabled,estimated_prep_minutes')
          .eq('status', 'active').inFilter('id', matchingBusinessIds.toList());
      return matchingBusinesses
          .map((row) => Business.fromJson(Map<String, dynamic>.from(row)))
          .toList()
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    }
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
    appBar: AppBar(
      title: Text(widget.categorySearch ? '${widget.initialQuery} keşfet' : 'Ara', style: const TextStyle(fontWeight: FontWeight.w900)),
      actions: [
        IconButton(
          tooltip: 'Aramayı temizle',
          onPressed: () {
            _query.clear();
            setState(() => _results = null);
          },
          icon: const Icon(Icons.close_rounded),
        ),
      ],
    ),
    body: Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 5, 16, 13),
          child: Container(
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(
              color: const Color(0xFFFFFFFF),
              borderRadius: BorderRadius.circular(19),
              border: Border.all(color: const Color(0xFFE9DDE7)),
              boxShadow: const [BoxShadow(color: Color(0x1417131C), blurRadius: 14, offset: Offset(0, 4))],
            ),
            child: Row(children: [
              const Padding(
                padding: EdgeInsets.only(left: 10, right: 7),
                child: Icon(Icons.search_rounded, color: Color(0xFFB85A91), size: 23),
              ),
              Expanded(
                child: TextField(
                  controller: _query,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => _search(),
                  decoration: const InputDecoration(
                    hintText: 'Tatlı, ürün veya işletme ara',
                    border: InputBorder.none,
                    filled: false,
                    contentPadding: EdgeInsets.symmetric(vertical: 13),
                  ),
                ),
              ),
              const SizedBox(width: 4),
              FilledButton(
                onPressed: _search,
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFB85A91),
                  foregroundColor: Colors.white,
                  minimumSize: const Size(48, 46),
                  padding: EdgeInsets.zero,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                child: const Icon(Icons.arrow_forward_rounded),
              ),
            ]),
          ),
        ),
        if (_results == null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 13),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Row(children: [
                Icon(Icons.auto_awesome_rounded, color: Color(0xFFD9AD65), size: 17),
                SizedBox(width: 6),
                Text('Popüler aramalar', style: TextStyle(color: Color(0xFF17131C), fontWeight: FontWeight.w900, fontSize: 13)),
              ]),
              const SizedBox(height: 9),
              Wrap(
                spacing: 8,
                runSpacing: 7,
                children: ['Waffle', 'Dondurma', 'Ekler', 'Çikolata', 'Pancake', 'Brownie']
                    .map((item) => ActionChip(
                      avatar: const Icon(Icons.search_rounded, size: 15, color: Color(0xFFB85A91)),
                      label: Text(item),
                      backgroundColor: const Color(0xFFFCF1F6),
                      side: const BorderSide(color: Color(0xFFE9DDE7)),
                      onPressed: () {
                        _query.text = item;
                        _search();
                      },
                    )).toList(),
              ),
            ]),
          ),
        Expanded(
          child: _results == null
              ? ListView(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  children: [
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(22),
                        gradient: const LinearGradient(
                          colors: [Color(0xFFFCF1F6), Color(0xFFFFFFFF)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        border: Border.all(color: const Color(0xFFE9DDE7)),
                      ),
                      child: const Row(children: [
                        Icon(Icons.local_fire_department_rounded, color: Color(0xFFB85A91), size: 34),
                        SizedBox(width: 12),
                        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('Tatlı keşfi burada başlar', style: TextStyle(color: Color(0xFF17131C), fontWeight: FontWeight.w900, fontSize: 15)),
                          SizedBox(height: 4),
                          Text('Aradığın lezzeti yaz; sana teslimat yapabilen işletmeleri bulalım.', style: TextStyle(color: Color(0xFF766A78), fontSize: 11, height: 1.4)),
                        ])),
                      ]),
                    ),
                  ],
                )
              : FutureBuilder<List<Business>>(
                  future: _results,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    if (snapshot.hasError) {
                      return Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                        const Icon(Icons.wifi_off_rounded, color: Color(0xFFB85A91), size: 38),
                        const SizedBox(height: 8),
                        const Text('Arama şu anda tamamlanamadı.'),
                        TextButton(onPressed: _search, child: const Text('Yeniden dene')),
                      ]));
                    }
                    final businesses = snapshot.data ?? const <Business>[];
                    if (businesses.isEmpty) {
                      return Center(child: Padding(
                        padding: const EdgeInsets.all(28),
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                          const Icon(Icons.search_off_rounded, color: Color(0xFFD9AD65), size: 52),
                          const SizedBox(height: 12),
                          const Text('Bu lezzeti bulamadık', style: TextStyle(color: Color(0xFF17131C), fontSize: 17, fontWeight: FontWeight.w900)),
                          const SizedBox(height: 5),
                          const Text('Farklı bir kelime deneyebilir veya başka bir kategori seçebilirsin.',
                            textAlign: TextAlign.center, style: TextStyle(color: Color(0xFF766A78), fontSize: 12)),
                        ]),
                      ));
                    }
                    return ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 5, 16, 24),
                      itemCount: businesses.length + 1,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        if (index == 0) {
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 3),
                            child: Text(widget.categorySearch ? '${_query.text} seçimine uygun ${businesses.length} yakındaki işletme' : '${businesses.length} işletme bulundu',
                              style: const TextStyle(color: Color(0xFF766A78), fontSize: 12, fontWeight: FontWeight.w700)),
                          );
                        }
                        final business = businesses[index - 1];
                        final location = [business.district, business.city]
                            .where((part) => part != null && part.isNotEmpty).join(', ');
                        return Material(
                          color: const Color(0xFFFFFFFF),
                          borderRadius: BorderRadius.circular(20),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(20),
                            onTap: () => Navigator.of(context).push(MaterialPageRoute(
                              builder: (_) => BusinessDetailPage(business: business),
                            )),
                            child: Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(color: const Color(0xFFE9DDE7)),
                                boxShadow: const [BoxShadow(color: Color(0x1017131C), blurRadius: 12, offset: Offset(0, 4))],
                              ),
                              child: Row(children: [
                                Container(
                                  width: 76, height: 76, clipBehavior: Clip.antiAlias,
                                  decoration: BoxDecoration(color: const Color(0xFFFCF1F6), borderRadius: BorderRadius.circular(15)),
                                  child: business.logoUrl?.isNotEmpty == true
                                    ? Image.network(business.logoUrl!, fit: BoxFit.cover,
                                        errorBuilder: (_, __, ___) => const Icon(Icons.storefront_rounded, color: Color(0xFFB85A91), size: 30))
                                    : const Icon(Icons.storefront_rounded, color: Color(0xFFB85A91), size: 30),
                                ),
                                const SizedBox(width: 12),
                                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  Text(business.name, maxLines: 1, overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(color: Color(0xFF17131C), fontSize: 14, fontWeight: FontWeight.w900)),
                                  if (location.isNotEmpty) ...[
                                    const SizedBox(height: 4),
                                    Row(children: [
                                      const Icon(Icons.location_on_outlined, color: Color(0xFF9A8D9A), size: 14),
                                      const SizedBox(width: 3),
                                      Expanded(child: Text(location, maxLines: 1, overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(color: Color(0xFF766A78), fontSize: 10))),
                                    ]),
                                  ],
                                  const SizedBox(height: 7),
                                  Wrap(spacing: 10, runSpacing: 5, children: [
                                    if (business.averageRating > 0)
                                      Row(mainAxisSize: MainAxisSize.min, children: [
                                        const Icon(Icons.star_rounded, color: Color(0xFFD9AD65), size: 15),
                                        const SizedBox(width: 3),
                                        Text(business.averageRating.toStringAsFixed(1),
                                          style: const TextStyle(color: Color(0xFF17131C), fontSize: 10, fontWeight: FontWeight.w900)),
                                        Text(' (${business.ratingCount})', style: const TextStyle(color: Color(0xFF766A78), fontSize: 10)),
                                      ]),
                                    Row(mainAxisSize: MainAxisSize.min, children: [
                                      const Icon(Icons.schedule_rounded, color: Color(0xFFB85A91), size: 14),
                                      const SizedBox(width: 3),
                                      Text('${business.estimatedPrepMinutes} dk', style: const TextStyle(color: Color(0xFF766A78), fontSize: 10)),
                                    ]),
                                  ]),
                                ])),
                                const Icon(Icons.chevron_right_rounded, color: Color(0xFFB85A91), size: 23),
                              ]),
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
