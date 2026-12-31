import '../../core/backend.dart';
import '../../core/delivery_availability.dart';
import '../../data/models/business.dart';

// Both home sections start the same request on mount and on address changes.
// Share in-flight work only, never results from an earlier address or session.
final _pending = <(String, int), Future<List<Business>?>>{};

/// Null means a delivery address is required. An empty list means the
/// customer's address was checked, but no shops deliver there.
Future<List<Business>?> loadNearbyBusinesses() {
  final userId = Backend.isInitialized
      ? Backend.client.auth.currentUser?.id
      : null;
  if (userId == null) return Future.value(null);
  final key = (userId, DeliveryAvailability.revision.value);
  return _pending.putIfAbsent(
    key,
    () => _loadBusinesses().whenComplete(() {
      _pending.remove(key);
    }),
  );
}

Future<List<Business>?> _loadBusinesses() async {
  final address = await DeliveryAvailability.defaultAddress();
  if (address == null ||
      address['latitude'] == null ||
      address['longitude'] == null ||
      (address['neighborhood'] as String? ?? '').trim().isEmpty) {
    return null;
  }
  final ids = await DeliveryAvailability.deliverableBusinessIdsForAddress(
    address['id'] as String,
  );
  if (ids.isEmpty) return [];
  final rows = await Backend.client
      .from('businesses')
      .select(
        'id,name,description,logo_url,cover_url,city,district,pickup_enabled,delivery_enabled,estimated_prep_minutes,business_rating_summary(average_rating,rating_count)',
      )
      .eq('status', 'active')
      .inFilter('id', ids.toList());
  return rows.map(Business.fromJson).toList()..sort((a, b) {
    final rating = b.averageRating.compareTo(a.averageRating);
    if (rating != 0) return rating;
    final count = b.ratingCount.compareTo(a.ratingCount);
    if (count != 0) return count;
    return a.name.toLowerCase().compareTo(b.name.toLowerCase());
  });
}

String _normalized(String text) =>
    text.replaceAll('İ', 'i').toLowerCase().replaceAll('ı', 'i').trim();

bool matchesBusiness(Business business, String query) {
  final term = _normalized(query);
  return [
    business.name,
    business.city,
    business.district,
  ].whereType<String>().any((field) => _normalized(field).contains(term));
}

/// Queries only active, deliverable shops. Multiple matches of the same
/// product (e.g. in both its name and category) are returned once.
Future<List<Map<String, dynamic>>> loadMatchingProducts(
  List<Business> businesses,
  String query, {
  bool idsOnly = false,
}) async {
  if (businesses.isEmpty) return [];
  final ids = businesses.map((b) => b.id).toList();
  final fields = idsOnly
      ? 'id,business_id'
      : 'id,business_id,name,image_url,price';
  products() => Backend.client
      .from('products')
      .select(fields)
      .eq('is_available', true)
      .or('stock_quantity.is.null,stock_quantity.gt.0')
      .inFilter('business_id', ids);
  if (query.trim().isEmpty) {
    return await products().order('sort_order');
  }
  final term = query.trim().replaceAllMapped(
    RegExp(r'[\\_%]'),
    (match) => '\\${match[0]}',
  );
  final pattern = '%$term%';
  Future<List<Map<String, dynamic>>> byCategory() async {
    final categories = await Backend.client
        .from('business_categories')
        .select('id')
        .eq('is_active', true)
        .inFilter('business_id', ids)
        .ilike('name', pattern);
    if (categories.isEmpty) return [];
    return await products().inFilter(
      'category_id',
      categories.map((row) => row['id']).toList(),
    );
  }

  final matches = await Future.wait<List<Map<String, dynamic>>>([
    products().ilike('name', pattern),
    products().ilike('description', pattern),
    byCategory(),
  ]);
  return {
    for (final rows in matches)
      for (final row in rows) row['id'] as String: row,
  }.values.toList();
}
