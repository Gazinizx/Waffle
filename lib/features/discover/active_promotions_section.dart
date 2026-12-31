import 'package:material_ui/material_ui.dart';

import '../../core/presentation.dart';

import 'promotions.dart';

class ActivePromotionsSection extends StatefulWidget {
  const ActivePromotionsSection({super.key});

  @override
  State<ActivePromotionsSection> createState() =>
      _ActivePromotionsSectionState();
}

class _ActivePromotionsSectionState extends State<ActivePromotionsSection> {
  late Future<List<Map<String, dynamic>>> _future = loadActivePromotions();

  @override
  Widget build(BuildContext context) =>
      FutureBuilder<List<Map<String, dynamic>>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: TextButton.icon(
                onPressed: () => setState(() {
                  _future = loadActivePromotions();
                }),
                icon: const Icon(Icons.refresh),
                label: const Text('Kampanyaları yeniden yükle'),
              ),
            );
          }
          final promotions = snapshot.data?.take(8).toList() ?? const [];
          if (promotions.isEmpty) return const SizedBox.shrink();
          final scale = MediaQuery.textScalerOf(context);
          return LayoutBuilder(
            builder: (context, constraints) {
              final width =
                  (constraints.maxWidth - (promotions.length > 1 ? 56 : 36))
                      .clamp(160.0, 440.0)
                      .toDouble();
              return SizedBox(
                height:
                    76 +
                    scale.scale(12) * 1.5 +
                    scale.scale(19) * 1.4 +
                    scale.scale(14) * 2.8,
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(18, 4, 18, 12),
                  scrollDirection: Axis.horizontal,
                  itemCount: promotions.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 12),
                  itemBuilder: (context, index) {
                    final promotion = promotions[index];
                    return SizedBox(
                      width: width,
                      child: PromotionCard(
                        title: promotion['title'] as String,
                        description: promotion['description'] as String?,
                        imageUrl: promotion['image_url'] as String?,
                      ),
                    );
                  },
                ),
              );
            },
          );
        },
      );
}

class PromotionCard extends StatelessWidget {
  const PromotionCard({
    required this.title,
    this.description,
    this.imageUrl,
    super.key,
  });
  final String title;
  final String? description;
  final String? imageUrl;

  @override
  Widget build(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    color: const Color(0xFF752848),
    child: Stack(
      fit: StackFit.expand,
      children: [
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFF40202D), Color(0xFFB62651)],
            ),
          ),
        ),
        if (imageUrl?.isNotEmpty == true) ...[
          Image.network(
            imageUrl!,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => const SizedBox.shrink(),
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xA5240B18), Color(0xEF240B18)],
              ),
            ),
          ),
        ],
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.end,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(
                    Icons.local_offer_outlined,
                    color: Color(0xFFFFD9E3),
                    size: 18,
                  ),
                  SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'KAMPANYA',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.25,
                        color: Color(0xFFFFD9E3),
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1,
                      ),
                    ),
                  ),
                  Icon(
                    Icons.arrow_forward_rounded,
                    color: Colors.white,
                    size: 20,
                  ),
                ],
              ),
              const Spacer(),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 19,
                  height: 1.2,
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (description?.isNotEmpty == true) ...[
                const SizedBox(height: 4),
                Text(
                  description!,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    height: 1.3,
                    color: Colors.white,
                  ),
                ),
              ],
            ],
          ),
        ),
        Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => showDialog<void>(
              context: context,
              builder: (dialogContext) => AlertDialog(
                scrollable: true,
                title: DialogHeading(Icons.local_offer_outlined, Text(title)),
                content: description?.isNotEmpty == true
                    ? SelectableText(description!)
                    : null,
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(dialogContext),
                    child: const Text('Kapat'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    ),
  );
}
