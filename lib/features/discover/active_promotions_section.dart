import 'package:material_ui/material_ui.dart';

import '../../core/backend.dart';

class ActivePromotionsSection extends StatefulWidget {
  const ActivePromotionsSection({super.key});

  @override
  State<ActivePromotionsSection> createState() => _ActivePromotionsSectionState();
}

class _ActivePromotionsSectionState extends State<ActivePromotionsSection> {
  late Future<List<Map<String, dynamic>>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<Map<String, dynamic>>> _load() async {
    if (!Backend.isInitialized) return [];
    final rows = await Backend.client
        .from('platform_promotions')
        .select('id,title,description,image_url')
        .eq('is_active', true)
        .order('created_at', ascending: false)
        .limit(8);
    return rows.map((row) => Map<String, dynamic>.from(row)).toList();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<Map<String, dynamic>>>(
    future: _future,
    builder: (context, snapshot) {
      final promotions = snapshot.data ?? const <Map<String, dynamic>>[];
      if (promotions.isEmpty) return const SizedBox.shrink();
      return SizedBox(
        height: 166,
        child: ListView.separated(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 14),
          scrollDirection: Axis.horizontal,
          itemCount: promotions.length,
          separatorBuilder: (_, __) => const SizedBox(width: 10),
          itemBuilder: (context, index) {
            final promotion = promotions[index];
            final imageUrl = promotion['image_url'] as String?;
            return SizedBox(
              width: 280,
              child: Card(
                clipBehavior: Clip.antiAlias,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (imageUrl != null && imageUrl.isNotEmpty)
                      Image.network(
                        imageUrl,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                      )
                    else
                      const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [Color(0xFF40202D), Color(0xFFE94B70)],
                          ),
                        ),
                      ),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.transparent,
                            const Color(0xFF40202D).withValues(alpha: 0.82),
                          ],
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(15),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('TATLI KRİZİM FIRSATI',
                              style: TextStyle(
                                  color: Color(0xFFFFF0F4),
                                  fontSize: 9,
                                  letterSpacing: 1.1,
                                  fontWeight: FontWeight.w900)),
                          const SizedBox(height: 5),
                          Text(
                            promotion['title'] as String,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 17,
                                fontWeight: FontWeight.w900),
                          ),
                          if ((promotion['description'] as String?)?.isNotEmpty == true)
                            Text(
                              promotion['description'] as String,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  color: Color(0xFF40202D), fontSize: 11),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      );
    },
  );
}
