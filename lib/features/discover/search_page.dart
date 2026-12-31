import 'package:material_ui/material_ui.dart';

import '../../core/delivery_availability.dart';
import '../../data/models/business.dart';
import '../addresses/delivery_address_banner.dart';
import 'discovery_catalog.dart';
import 'nearby_businesses_section.dart';

class SearchPage extends StatefulWidget {
  const SearchPage({
    this.initialQuery = '',
    this.categorySearch = false,
    super.key,
  });
  final String initialQuery;
  final bool categorySearch;

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  late final TextEditingController _query;
  Future<List<Business>?>? _results;

  @override
  void initState() {
    super.initState();
    _query = TextEditingController(text: widget.initialQuery);
    DeliveryAvailability.revision.addListener(_onAddressChanged);
    if (widget.initialQuery.trim().isNotEmpty) {
      _results = _loadResults(widget.initialQuery);
    }
  }

  void _onAddressChanged() {
    if (_results != null) {
      setState(() {
        _results = _loadResults(_query.text);
      });
    }
  }

  @override
  void dispose() {
    DeliveryAvailability.revision.removeListener(_onAddressChanged);
    _query.dispose();
    super.dispose();
  }

  Future<List<Business>?> _loadResults(String query) async {
    final businesses = await loadNearbyBusinesses();
    if (businesses == null || businesses.isEmpty || query.trim().isEmpty) {
      return businesses;
    }
    final matches = await loadMatchingProducts(
      businesses,
      query,
      idsOnly: true,
    );
    final ids = matches.map((row) => row['business_id']).toSet();
    final category = widget.categorySearch && query == widget.initialQuery;
    return businesses
        .where(
          (business) =>
              ids.contains(business.id) ||
              (!category && matchesBusiness(business, query)),
        )
        .toList();
  }

  void _search() {
    FocusScope.of(context).unfocus();
    setState(() {
      _results = _loadResults(_query.text);
    });
  }

  Widget _suggestions() => ListView(
    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
    padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
    children: [
      const Text(
        'Popüler aramalar',
        style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
      ),
      const SizedBox(height: 10),
      Wrap(
        spacing: 8,
        runSpacing: 6,
        children: [
          for (final item in [
            'Waffle',
            'Dondurma',
            'Ekler',
            'Çikolata',
            'Pancake',
            'Brownie',
          ])
            ActionChip(
              avatar: Icon(
                Icons.search_rounded,
                size: 17,
                color: Theme.of(context).colorScheme.primary,
              ),
              label: Text(item),
              backgroundColor: Colors.white,
              side: const BorderSide(color: Color(0xFFF2D5DE)),
              onPressed: () {
                _query.text = item;
                _search();
              },
            ),
        ],
      ),
      const SizedBox(height: 22),
      const Text(
        'Arama sonuçlarında yalnızca adresine teslimat yapan işletmeler görünür.',
        style: TextStyle(color: Color(0xFF775465), fontSize: 14, height: 1.4),
      ),
    ],
  );

  Widget _resultList() => FutureBuilder<List<Business>?>(
    future: _results,
    builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.waiting) {
        return const Center(child: CircularProgressIndicator());
      }
      if (snapshot.hasError) {
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Icon(Icons.wifi_off_rounded, size: 32),
            const SizedBox(height: 12),
            const Text('Arama tamamlanamadı.', textAlign: TextAlign.center),
            TextButton(onPressed: _search, child: const Text('Yeniden dene')),
          ],
        );
      }
      final businesses = snapshot.data;
      if (businesses == null) {
        return ListView(children: const [DeliveryAddressBanner()]);
      }
      if (businesses.isEmpty) {
        return ListView(
          children: [
            const DeliveryAddressBanner(),
            const SizedBox(height: 16),
            Icon(
              Icons.search_off_rounded,
              size: 42,
              color: Theme.of(context).colorScheme.primary,
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                _query.text.trim().isEmpty
                    ? 'Şu anda adresine teslimat yapan işletme bulunamadı.'
                    : 'Bu aramayla eşleşen işletme bulamadık. Başka bir tatlı veya işletme adı dene.',
                textAlign: TextAlign.center,
              ),
            ),
          ],
        );
      }
      return ListView.separated(
        padding: const EdgeInsets.fromLTRB(18, 6, 18, 24),
        itemCount: businesses.length + 1,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (context, index) => index == 0
            ? Text(
                '${businesses.length} işletme bulundu',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              )
            : DiscoveryBusinessCard(business: businesses[index - 1]),
      );
    },
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Ara', style: TextStyle(fontWeight: FontWeight.w800)),
    ),
    body: Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 6, 18, 10),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _query,
                  textInputAction: TextInputAction.search,
                  onChanged: (_) => setState(() => _results = null),
                  onSubmitted: (_) => _search(),
                  decoration: InputDecoration(
                    hintText: 'Tatlı, ürün veya işletme ara',
                    hintStyle: const TextStyle(
                      fontSize: 14,
                      color: Color(0xFF775465),
                    ),
                    suffixIcon: _query.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Aramayı temizle',
                            onPressed: () {
                              _query.clear();
                              setState(() => _results = null);
                            },
                            icon: const Icon(Icons.close_rounded),
                          ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                tooltip: 'Aramayı başlat',
                onPressed: _search,
                style: IconButton.styleFrom(
                  minimumSize: const Size.square(50),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(15),
                  ),
                ),
                icon: const Icon(Icons.search_rounded),
              ),
            ],
          ),
        ),
        Expanded(child: _results == null ? _suggestions() : _resultList()),
      ],
    ),
  );
}
