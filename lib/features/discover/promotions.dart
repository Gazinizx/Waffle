import '../../core/backend.dart';

bool isPromotionActive(Map<String, dynamic> row, DateTime now) {
  final starts = DateTime.tryParse(row['starts_at'] as String? ?? '');
  final ends = DateTime.tryParse(row['ends_at'] as String? ?? '');
  return (starts == null || !starts.isAfter(now)) &&
      (ends == null || ends.isAfter(now));
}

Future<List<Map<String, dynamic>>> loadActivePromotions() async {
  if (!Backend.isInitialized) return [];
  final rows = await Backend.client
      .from('platform_promotions')
      .select('id,title,description,image_url,starts_at,ends_at')
      .eq('is_active', true)
      .order('created_at', ascending: false);
  final now = DateTime.now().toUtc();
  return rows.where((row) => isPromotionActive(row, now)).toList();
}
