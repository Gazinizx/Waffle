import 'package:material_ui/material_ui.dart';

import '../../core/backend.dart';

class BusinessReviewsPage extends StatefulWidget {
  const BusinessReviewsPage({
    required this.businessId,
    this.forOwner = false,
    super.key,
  });

  final String businessId;
  final bool forOwner;

  @override
  State<BusinessReviewsPage> createState() => _BusinessReviewsPageState();
}

class _BusinessReviewsPageState extends State<BusinessReviewsPage> {
  late Future<List<Map<String, dynamic>>> _reviewsFuture;

  @override
  void initState() {
    super.initState();
    _reviewsFuture = _loadReviews();
  }

  Future<List<Map<String, dynamic>>> _loadReviews() async {
    if (!widget.forOwner) {
      return await Backend.client
          .from('business_public_reviews')
          .select('rating,comment,created_at')
          .eq('business_id', widget.businessId)
          .order('created_at', ascending: false);
    }
    final rows = await Backend.client
        .from('business_reviews')
        .select(
          'id,rating,comment,created_at,orders(order_number,customer_name_snapshot)',
        )
        .eq('business_id', widget.businessId)
        .order('created_at', ascending: false);

    return rows.map((row) => Map<String, dynamic>.from(row)).toList();
  }

  Future<void> _refresh() async {
    final next = _loadReviews();
    setState(() {
      _reviewsFuture = next;
    });
    await next.then<void>((_) {}, onError: (Object _) {});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Değerlendirmeler')),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _reviewsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(
              child: TextButton(
                onPressed: () {
                  setState(() {
                    _reviewsFuture = _loadReviews();
                  });
                },
                child: const Text('Yeniden dene'),
              ),
            );
          }

          final reviews = snapshot.data ?? const [];
          final average = reviews.isEmpty
              ? 0.0
              : reviews.fold<int>(
                      0,
                      (total, review) => total + (review['rating'] as int),
                    ) /
                    reviews.length;
          final ratingCounts = List<int>.generate(
            5,
            (index) =>
                reviews.where((review) => review['rating'] == index + 1).length,
          );

          return RefreshIndicator(
            onRefresh: _refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(18),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      children: [
                        Text(
                          reviews.isEmpty
                              ? '—'
                              : average
                                    .toStringAsFixed(1)
                                    .replaceFirst('.', ','),
                          style: const TextStyle(
                            color: Color(0xFF40202D),
                            fontSize: 46,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: List.generate(
                            5,
                            (index) => Icon(
                              index < average.round()
                                  ? Icons.star_rounded
                                  : Icons.star_outline_rounded,
                              color: const Color(0xFFC47C18),
                              size: 25,
                            ),
                          ),
                        ),
                        Text('${reviews.length} değerlendirme'),
                        const SizedBox(height: 14),
                        ...List.generate(5, (index) {
                          final stars = 5 - index;
                          final count = ratingCounts[4 - index];
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Row(
                              children: [
                                Text('$stars ★  '),
                                Expanded(
                                  child: LinearProgressIndicator(
                                    value: reviews.isEmpty
                                        ? 0
                                        : count / reviews.length,
                                    minHeight: 8,
                                    color: const Color(0xFFC47C18),
                                    backgroundColor: const Color(0xFFE9DDE7),
                                  ),
                                ),
                                SizedBox(
                                  width: 34,
                                  child: Text(
                                    '$count',
                                    textAlign: TextAlign.end,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                const Text(
                  'Müşteri yorumları',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 10),
                if (reviews.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(22),
                      child: Text(
                        'Henüz değerlendirme yok. Tamamlanan siparişlerden sonra müşteriler puan verebilir.',
                      ),
                    ),
                  )
                else
                  ...reviews.map((review) {
                    final order = review['orders'] is Map
                        ? Map<String, dynamic>.from(review['orders'] as Map)
                        : <String, dynamic>{};
                    final createdAt = DateTime.tryParse(
                      review['created_at'] as String,
                    )?.toLocal();
                    final date = createdAt == null
                        ? ''
                        : '${createdAt.day.toString().padLeft(2, '0')}.${createdAt.month.toString().padLeft(2, '0')}.${createdAt.year}';
                    final comment = review['comment'] as String? ?? '';

                    return Card(
                      margin: const EdgeInsets.only(bottom: 9),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    order['customer_name_snapshot']
                                            as String? ??
                                        'Müşteri',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                Text(
                                  date,
                                  style: const TextStyle(
                                    color: Color(0xFF766A78),
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                            Row(
                              children: List.generate(
                                5,
                                (index) => Icon(
                                  index < (review['rating'] as int)
                                      ? Icons.star_rounded
                                      : Icons.star_outline_rounded,
                                  color: const Color(0xFFC47C18),
                                  size: 18,
                                ),
                              ),
                            ),
                            if (comment.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Text(
                                comment,
                                style: const TextStyle(
                                  color: Color(0xFF40202D),
                                  height: 1.4,
                                ),
                              ),
                            ],
                            const SizedBox(height: 6),
                            if (widget.forOwner &&
                                order['order_number'] != null)
                              Text(
                                'Sipariş #${order['order_number'] ?? '—'}',
                                style: const TextStyle(fontSize: 11),
                              ),
                          ],
                        ),
                      ),
                    );
                  }),
              ],
            ),
          );
        },
      ),
    );
  }
}
