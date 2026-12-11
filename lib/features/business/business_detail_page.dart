import 'package:material_ui/material_ui.dart';

import '../../core/backend.dart';
import '../../core/cart_controller.dart';
import '../../core/delivery_availability.dart';
import '../favorites/favorite_button.dart';
import 'business_reviews_page.dart';
import '../../data/models/business.dart';
import '../cart/cart_page.dart';

class BusinessDetailPage extends StatefulWidget {
  const BusinessDetailPage({required this.business, super.key});

  final Business business;

  @override
  State<BusinessDetailPage> createState() => _BusinessDetailPageState();
}

class _BusinessDetailPageState extends State<BusinessDetailPage> {
  late Future<_StoreData> _storeFuture;

  @override
  void initState() {
    super.initState();
    _storeFuture = _loadStore();
  }

  Future<_StoreData> _loadStore() async {
    final availableIds = await DeliveryAvailability.deliverableBusinessIdsForDefaultAddress();
    if (!availableIds.contains(widget.business.id)) {
      throw StateError('Bu işletme seçili teslimat adresine hizmet vermiyor.');
    }
    final result = await Future.wait([
      Backend.client
          .from('business_categories')
          .select('id,name')
          .eq('business_id', widget.business.id)
          .eq('is_active', true)
          .order('sort_order'),
      Backend.client
          .from('products')
          .select('id,name,description,image_url,price,category_id')
          .eq('business_id', widget.business.id)
          .eq('is_available', true)
          .order('sort_order'),
      Backend.client.from('business_rating_summary').select('average_rating,rating_count').eq('business_id', widget.business.id).maybeSingle(),
      Backend.client.from('business_public_reviews').select('rating,comment,created_at').eq('business_id', widget.business.id).order('created_at', ascending: false).limit(3),
    ]);
    return _StoreData(
      categories: (result[0] as List)
          .map((row) => _StoreCategory.fromJson(
              Map<String, dynamic>.from(row as Map)))
          .toList(),
      products: (result[1] as List)
          .map((row) => _StoreProduct.fromJson(
              Map<String, dynamic>.from(row as Map)))
          .toList(),
      rating: result[2] == null ? null : Map<String, dynamic>.from(result[2] as Map),
      reviews: (result[3] as List).map((row) => Map<String, dynamic>.from(row as Map)).toList(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final business = widget.business;
    return Scaffold(
      backgroundColor: const Color(0xFFFFF9FC),
      appBar: AppBar(
        backgroundColor: const Color(0xFFFFF9FC),
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Text(business.name, style: const TextStyle(fontWeight: FontWeight.w900, letterSpacing: -.4)), 
        actions: [
          ValueListenableBuilder<List<CartLine>>(
            valueListenable: CartController.items,
            builder: (context, items, _) => IconButton(
              tooltip: 'Sepetim',
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const CartPage()),
              ),
              icon: Badge(
                isLabelVisible: items.isNotEmpty,
                label: Text(items.length.toString()),
                child: const Icon(Icons.shopping_bag_outlined),
              ),
            ),
          ),
        ],
      ),
      body: FutureBuilder<_StoreData>(
        future: _storeFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return _StoreNotice(
              message: 'Menü yüklenemedi. İnternet bağlantını kontrol edip tekrar dene.',
              action: TextButton(
                onPressed: () => setState(() => _storeFuture = _loadStore()),
                child: const Text('Yeniden dene'),
              ),
            );
          }

          final data = snapshot.data!;
          final reviewCount = data.rating?['rating_count'] ?? data.reviews.length;
          return RefreshIndicator(
            onRefresh: () async {
              setState(() => _storeFuture = _loadStore());
              await _storeFuture;
            },
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
                    child: Container(
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFFFFF),
                        borderRadius: BorderRadius.circular(28),
                        border: Border.all(color: const Color(0xFFE9DDE7)),
                        boxShadow: const [BoxShadow(color: Color(0x1417131C), blurRadius: 24, offset: Offset(0, 9))],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            height: 202,
                            width: double.infinity,
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                if (business.coverUrl?.isNotEmpty == true)
                                  Image.network(business.coverUrl!, fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) => const _StoreCoverFallback())
                                else
                                  const _StoreCoverFallback(),
                                const DecoratedBox(
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                      colors: [Color(0x08000000), Color(0x99000000)],
                                    ),
                                  ),
                                ),
                                Positioned(
                                  top: 14,
                                  right: 14,
                                  child: Material(
                                    color: Colors.white.withValues(alpha: .96),
                                    borderRadius: BorderRadius.circular(30),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                                        const Icon(Icons.star_rounded, color: Color(0xFFD9AD65), size: 17),
                                        const SizedBox(width: 4),
                                        Text(
                                          data.rating == null ? 'Yeni işletme' : (data.rating!['average_rating'] as num).toStringAsFixed(1),
                                          style: const TextStyle(color: Color(0xFF59345F), fontSize: 11, fontWeight: FontWeight.w900),
                                        ),
                                        const SizedBox(width: 5),
                                        Container(width: 1, height: 13, color: Color(0xFFE9DDE7)),
                                        const SizedBox(width: 5),
                                        Text('$reviewCount yorum', style: const TextStyle(color: Color(0xFF766A78), fontSize: 10, fontWeight: FontWeight.w700)),
                                      ]),
                                    ),
                                  ),
                                ),
                                Positioned(
                                  left: 16, right: 16, bottom: 14,
                                  child: Row(children: [
                                    Expanded(child: Text(business.name, maxLines: 2, overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(color: Colors.white, fontSize: 23, height: 1.1,
                                        fontWeight: FontWeight.w900, shadows: [Shadow(color: Colors.black54, blurRadius: 8)]))),
                                    if (business.deliveryEnabled)
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                                        decoration: BoxDecoration(color: const Color(0xFFFCF1F6), borderRadius: BorderRadius.circular(30)),
                                        child: const Row(mainAxisSize: MainAxisSize.min, children: [
                                          Icon(Icons.delivery_dining_rounded, color: Color(0xFFB85A91), size: 16),
                                          SizedBox(width: 4),
                                          Text('Paket servis', style: TextStyle(color: Color(0xFF59345F), fontSize: 10, fontWeight: FontWeight.w900)),
                                        ]),
                                      ),
                                  ]),
                                ),
                              ],
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 15, 16, 17),
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Row(children: [
                                Container(
                                  width: 64, height: 64, clipBehavior: Clip.antiAlias,
                                  decoration: BoxDecoration(color: const Color(0xFFFCF1F6),
                                    borderRadius: BorderRadius.circular(19), border: Border.all(color: const Color(0xFFE9DDE7))),
                                  child: business.logoUrl?.isNotEmpty == true
                                    ? Image.network(business.logoUrl!, fit: BoxFit.cover,
                                        errorBuilder: (_, __, ___) => const Icon(Icons.storefront_rounded, color: Color(0xFFB85A91), size: 29))
                                    : const Icon(Icons.storefront_rounded, color: Color(0xFFB85A91), size: 29),
                                ),
                                const SizedBox(width: 12),
                                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  Text(business.name, maxLines: 1, overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(color: Color(0xFF17131C), fontSize: 17, fontWeight: FontWeight.w900)),
                                  const SizedBox(height: 5),
                                  InkWell(
                                    borderRadius: BorderRadius.circular(10),
                                    onTap: () => Navigator.of(context).push(
                                      MaterialPageRoute(builder: (_) => BusinessReviewsPage(businessId: business.id)),
                                    ),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(vertical: 3, horizontal: 2),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(mainAxisSize: MainAxisSize.min, children: [
                                            const Icon(Icons.star_rounded, color: Color(0xFFD9AD65), size: 18),
                                            const SizedBox(width: 4),
                                            Text(
                                              data.rating == null ? 'Yeni' : (data.rating!['average_rating'] as num).toStringAsFixed(1),
                                              style: const TextStyle(color: Color(0xFF17131C), fontSize: 13, fontWeight: FontWeight.w900),
                                            ),
                                            const SizedBox(width: 5),
                                            const Icon(Icons.chevron_right_rounded, color: Color(0xFF766A78), size: 16),
                                          ]),
                                          Text(
                                            '${reviewCount} yorum · Tüm yorumları gör',
                                            style: const TextStyle(color: Color(0xFF766A78), fontSize: 10, fontWeight: FontWeight.w600),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ])),
                              ]),
                              if (business.description?.isNotEmpty == true) ...[
                                const SizedBox(height: 13),
                                Text(business.description!, style: const TextStyle(color: Color(0xFF766A78), height: 1.45, fontSize: 12)),
                              ],
                              const SizedBox(height: 14),
                              Wrap(spacing: 7, runSpacing: 7, children: [
                                if (business.deliveryEnabled) const _ServiceChip(label: 'Adrese teslim'),
                                _ServiceChip(label: 'Hazırlık ${business.estimatedPrepMinutes} dk'),
                                if (business.district?.isNotEmpty == true) _ServiceChip(label: business.district!),
                              ]),
                            ]),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (data.reviews.isNotEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(18, 2, 18, 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(children: [
                            const Expanded(child: Text('Müşteri yorumları', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Color(0xFF17131C)))),
                            Text('$reviewCount değerlendirme', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF766A78))),
                          ]),
                          const SizedBox(height: 9),
                          ...data.reviews.map((review) {
                            final rating = (review['rating'] as num).toInt();
                            final comment = (review['comment'] as String? ?? '').trim();
                            final date = DateTime.tryParse(review['created_at'] as String)?.toLocal();
                            final dateLabel = date == null ? '' : '${date.day}.${date.month}.${date.year}';
                            return Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.all(15),
                              decoration: BoxDecoration(color: const Color(0xFFFFFFFF), borderRadius: BorderRadius.circular(19), border: Border.all(color: const Color(0xFFEDE2EA)), boxShadow: const [BoxShadow(color: Color(0x0A17131C), blurRadius: 12, offset: Offset(0, 3))]),
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Row(children: [
                                  const CircleAvatar(radius: 15, backgroundColor: Color(0xFFFCF1F6), child: Icon(Icons.person_rounded, size: 17, color: Color(0xFFB85A91))),
                                  const SizedBox(width: 8),
                                  const Expanded(child: Text('Müşteri', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Color(0xFF17131C)))),
                                  Text(dateLabel, style: const TextStyle(fontSize: 10, color: Color(0xFF766A78))),
                                ]),
                                const SizedBox(height: 5),
                                Row(children: List.generate(5, (i) => Icon(i < rating ? Icons.star_rounded : Icons.star_outline_rounded, size: 15, color: const Color(0xFFD9AD65)))),
                                if (comment.isNotEmpty) ...[
                                  const SizedBox(height: 7),
                                  Text(comment, style: const TextStyle(fontSize: 12, height: 1.4, color: Color(0xFF59345F))),
                                ],
                              ]),
                            );
                          }),
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton.icon(
                              onPressed: () => Navigator.of(context).push(
                                MaterialPageRoute(builder: (_) => BusinessReviewsPage(businessId: business.id)),
                              ),
                              icon: const Icon(Icons.rate_review_outlined, size: 17),
                              label: const Text('Tüm yorumları gör'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                if (data.products.isEmpty)
                  const SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(18, 12, 18, 24),
                      child: _StoreNotice(message: 'Bu işletmede henüz yayında ürün yok.'),
                    ),
                  )
                else if (data.categories.isEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
                      child: _StoreProductGrid(products: data.products, onOpen: _openProduct),
                    ),
                  )
                else ...[
                  ...data.categories.map((category) {
                    final categoryProducts = data.products
                        .where((product) => product.categoryId == category.id)
                        .toList();
                    if (categoryProducts.isEmpty) return const SliverToBoxAdapter(child: SizedBox.shrink());
                    return SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(18, 14, 18, 4),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(child: Text(
                                  category.name,
                                  style: const TextStyle(color: Color(0xFF17131C), fontSize: 18, fontWeight: FontWeight.w900),
                                )),
                                Text('${categoryProducts.length} ürün', style: const TextStyle(color: Color(0xFF766A78), fontSize: 10)),
                              ],
                            ),
                            const SizedBox(height: 10),
                            _StoreProductGrid(products: categoryProducts, onOpen: _openProduct),
                          ],
                        ),
                      ),
                    );
                  }),
                  if (data.products.any((product) => product.categoryId == null))
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Diğer lezzetler', style: TextStyle(color: Color(0xFF17131C), fontSize: 18, fontWeight: FontWeight.w900)),
                            const SizedBox(height: 10),
                            _StoreProductGrid(
                              products: data.products.where((product) => product.categoryId == null).toList(),
                              onOpen: _openProduct,
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _openProduct(_StoreProduct product) async {
    final added = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _ProductOptionsSheet(
        business: widget.business,
        product: product,
      ),
    );
    if (added == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ürün sepetine eklendi.')),
      );
    }
  }
}

class _StoreProductGrid extends StatelessWidget {
  const _StoreProductGrid({required this.products, required this.onOpen});
  final List<_StoreProduct> products;
  final ValueChanged<_StoreProduct> onOpen;

  @override
  Widget build(BuildContext context) => GridView.builder(
    shrinkWrap: true,
    physics: const NeverScrollableScrollPhysics(),
    itemCount: products.length,
    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
      crossAxisCount: 2,
      crossAxisSpacing: 11,
      mainAxisSpacing: 12,
      childAspectRatio: 0.78,
    ),
    itemBuilder: (context, index) => _ProductCard(
      product: products[index],
      onTap: () => onOpen(products[index]),
    ),
  );
}

class _StoreCoverFallback extends StatelessWidget {
  const _StoreCoverFallback();

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF42264D), Color(0xFF87466F), Color(0xFFC16B9A), Color(0xFFD9AD65)],
        stops: [0, .42, .78, 1],
      ),
    ),
    child: Stack(
      fit: StackFit.expand,
      children: [
        Positioned(right: -28, top: -48, child: Container(
          width: 190, height: 190,
          decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: .07)),
        )),
        Positioned(left: -36, bottom: -76, child: Container(
          width: 210, height: 210,
          decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white.withValues(alpha: .12), width: 22)),
        )),
        const Center(child: Icon(Icons.storefront_rounded, color: Color(0xFFFCEAF3), size: 66)),
      ],
    ),
  );
}

class _StoreData {
  const _StoreData({required this.categories, required this.products, required this.reviews, this.rating});
  final List<_StoreCategory> categories;
  final List<_StoreProduct> products;
  final List<Map<String, dynamic>> reviews;
  final Map<String, dynamic>? rating;
}

class _StoreCategory {
  const _StoreCategory({required this.id, required this.name});
  final String id;
  final String name;
  factory _StoreCategory.fromJson(Map<String, dynamic> json) =>
      _StoreCategory(id: json['id'] as String, name: json['name'] as String);
}

class _StoreProduct {
  const _StoreProduct({
    required this.id,
    required this.name,
    required this.price,
    this.description,
    this.imageUrl,
    this.categoryId,
  });
  final String id;
  final String name;
  final double price;
  final String? description;
  final String? imageUrl;
  final String? categoryId;

  factory _StoreProduct.fromJson(Map<String, dynamic> json) => _StoreProduct(
        id: json['id'] as String,
        name: json['name'] as String,
        price: (json['price'] as num).toDouble(),
        description: json['description'] as String?,
        imageUrl: json['image_url'] as String?,
        categoryId: json['category_id'] as String?,
      );
}

class _ServiceChip extends StatelessWidget {
  const _ServiceChip({required this.label});
  final String label;
  @override
  Widget build(BuildContext context) => Chip(
        label: Text(label,
            style: const TextStyle(color: Colors.white, fontSize: 11)),
        backgroundColor: Colors.white.withValues(alpha: 0.13),
        side: BorderSide.none,
        visualDensity: VisualDensity.compact,
      );
}

class _ProductCard extends StatelessWidget {
  const _ProductCard({required this.product, required this.onTap});
  final _StoreProduct product;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
        clipBehavior: Clip.antiAlias,
        elevation: 2,
        shadowColor: const Color(0x2217131C),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: Color(0xFFE9DDE7)),
        ),
        child: InkWell(
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                height: 116,
                width: double.infinity,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    product.imageUrl == null || product.imageUrl!.isEmpty
                        ? const ColoredBox(
                            color: Color(0xFFFCF1F6),
                            child: Icon(Icons.icecream_rounded, color: Color(0xFFB85A91), size: 42),
                          )
                        : Image.network(
                            product.imageUrl!,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => const ColoredBox(
                              color: Color(0xFFFCF1F6),
                              child: Icon(Icons.icecream_rounded, color: Color(0xFFB85A91), size: 42),
                            ),
                          ),
                    Positioned(
                      top: 7,
                      right: 7,
                      child: DecoratedBox(
                        decoration: const BoxDecoration(color: Color(0xF2FFFFFF), shape: BoxShape.circle),
                        child: FavoriteButton(productId: product.id),
                      ),
                    ),

                  ],
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(10, 9, 10, 9),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(product.name, maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Color(0xFF17131C), fontWeight: FontWeight.w900, fontSize: 13)),
                      if (product.description?.isNotEmpty == true) ...[
                        const SizedBox(height: 3),
                        Text(product.description!, maxLines: 2, overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Color(0xFF766A78), fontSize: 10, height: 1.25)),
                      ],
                      const Spacer(),
                      Row(children: [
                        Expanded(child: Text('₺${product.price.toStringAsFixed(0)}',
                          style: const TextStyle(color: Color(0xFFB85A91), fontWeight: FontWeight.w900, fontSize: 16))),
                        Container(
                          width: 31, height: 31,
                          decoration: const BoxDecoration(color: Color(0xFFB85A91), shape: BoxShape.circle),
                          child: const Icon(Icons.add_rounded, color: Colors.white, size: 21),
                        ),
                      ]),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      );
}
class _StoreNotice extends StatelessWidget {
  const _StoreNotice({required this.message, this.action});
  final String message;
  final Widget? action;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(18),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                const Icon(Icons.storefront_outlined,
                    color: Color(0xFFB85A91)),
                const SizedBox(width: 10),
                Expanded(
                    child: Text(message,
                        style: const TextStyle(color: Color(0xFF766A78)))),
                if (action != null) action!,
              ],
            ),
          ),
        ),
      );
}

class _OptionChoice {
  const _OptionChoice({
    required this.id,
    required this.label,
    required this.extraPrice,
  });
  final String id;
  final String label;
  final double extraPrice;
}

class _OptionGroup {
  const _OptionGroup({
    required this.id,
    required this.title,
    required this.minSelect,
    required this.maxSelect,
    required this.choices,
  });
  final String id;
  final String title;
  final int minSelect;
  final int maxSelect;
  final List<_OptionChoice> choices;
}

class _ProductOptionsSheet extends StatefulWidget {
  const _ProductOptionsSheet({
    required this.business,
    required this.product,
  });
  final Business business;
  final _StoreProduct product;

  @override
  State<_ProductOptionsSheet> createState() => _ProductOptionsSheetState();
}

class _ProductOptionsSheetState extends State<_ProductOptionsSheet> {
  late Future<List<_OptionGroup>> _groupsFuture;
  final Map<String, Set<String>> _selected = {};

  @override
  void initState() {
    super.initState();
    _groupsFuture = _loadGroups();
  }

  Future<List<_OptionGroup>> _loadGroups() async {
    final links = await Backend.client
        .from('product_option_group_products')
        .select('group_id')
        .eq('product_id', widget.product.id);
    final ids = links.map((row) => row['group_id'] as String).toList();
    if (ids.isEmpty) return [];

    final groups = await Backend.client
        .from('product_option_groups')
        .select('id,title,min_select,max_select')
        .inFilter('id', ids)
        .order('sort_order');

    final output = <_OptionGroup>[];
    for (final raw in groups) {
      final row = Map<String, dynamic>.from(raw);
      final choices = await Backend.client
          .from('product_option_choices')
          .select('id,label,extra_price')
          .eq('group_id', row['id'] as String)
          .eq('is_available', true)
          .order('sort_order');
      output.add(_OptionGroup(
        id: row['id'] as String,
        title: row['title'] as String,
        minSelect: row['min_select'] as int,
        maxSelect: row['max_select'] as int,
        choices: choices.map((choice) {
          final item = Map<String, dynamic>.from(choice);
          return _OptionChoice(
            id: item['id'] as String,
            label: item['label'] as String,
            extraPrice: (item['extra_price'] as num).toDouble(),
          );
        }).toList(),
      ));
    }
    return output;
  }

  double _price(List<_OptionGroup> groups) {
    var price = widget.product.price;
    for (final group in groups) {
      for (final choice in group.choices) {
        if (_selected[group.id]?.contains(choice.id) == true) {
          price += choice.extraPrice;
        }
      }
    }
    return price;
  }

  void _toggle(_OptionGroup group, _OptionChoice choice) {
    setState(() {
      final selected = _selected.putIfAbsent(group.id, () => <String>{});
      if (group.maxSelect == 1) {
        if (selected.contains(choice.id)) {
          selected.clear();
        } else {
          selected
            ..clear()
            ..add(choice.id);
        }
      } else if (selected.contains(choice.id)) {
        selected.remove(choice.id);
      } else if (selected.length < group.maxSelect) {
        selected.add(choice.id);
      }
    });
  }

  void _add(List<_OptionGroup> groups) {
    for (final group in groups) {
      if ((_selected[group.id]?.length ?? 0) < group.minSelect) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${group.title} seçimini tamamla.')),
        );
        return;
      }
    }

    final labels = <String>[];
    final optionIds = <String>[];
    for (final group in groups) {
      for (final choice in group.choices) {
        if (_selected[group.id]?.contains(choice.id) == true) {
          labels.add(choice.label);
          optionIds.add(choice.id);
        }
      }
    }
    final item = CartLine(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      businessId: widget.business.id,
      businessName: widget.business.name,
      productId: widget.product.id,
      productName: widget.product.name,
      imageUrl: widget.product.imageUrl,
      unitPrice: _price(groups),
      quantity: 1,
      selectedOptions: labels,
      selectedOptionIds: optionIds,
    );

    if (!CartController.add(item)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
              'Sepetinde başka bir işletmenin ürünü var. Önce sepetini temizle.'),
        ),
      );
      return;
    }
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) => SafeArea(
        child: DraggableScrollableSheet(
          initialChildSize: 0.78,
          minChildSize: 0.5,
          maxChildSize: 0.95,
          expand: false,
          builder: (context, scrollController) => Container(
            decoration: const BoxDecoration(
              color: Color(0xFFFFFFFF),
              borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
            ),
            child: FutureBuilder<List<_OptionGroup>>(
              future: _groupsFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return const _StoreNotice(
                      message: 'Ürün seçenekleri yüklenemedi.');
                }
                final groups = snapshot.data ?? const <_OptionGroup>[];
                return Column(
                  children: [
                    Expanded(
                      child: ListView(
                        controller: scrollController,
                        padding: const EdgeInsets.all(20),
                        children: [
                          Container(
                            height: 164,
                            width: double.infinity,
                            clipBehavior: Clip.antiAlias,
                            decoration: BoxDecoration(
                              color: const Color(0xFFFCF1F6),
                              borderRadius: BorderRadius.circular(18),
                            ),
                            child: widget.product.imageUrl == null || widget.product.imageUrl!.isEmpty
                                ? const Icon(Icons.icecream_rounded, size: 52, color: Color(0xFFB85A91))
                                : Image.network(widget.product.imageUrl!, fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) => const Icon(Icons.icecream_rounded, size: 52, color: Color(0xFFB85A91))),
                          ),
                          const SizedBox(height: 14),
                          Text(widget.product.name,
                              style: const TextStyle(color: Color(0xFF17131C), fontSize: 22, fontWeight: FontWeight.w900)),
                          if (widget.product.description?.isNotEmpty == true)
                            Padding(
                              padding: const EdgeInsets.only(top: 5),
                              child: Text(widget.product.description!, style: const TextStyle(color: Color(0xFF766A78), height: 1.35)),
                            ),
                          const SizedBox(height: 8),
                          Text('Baz fiyat · ${widget.product.price.toStringAsFixed(2)} ₺',
                            style: const TextStyle(color: Color(0xFFB85A91), fontWeight: FontWeight.w900, fontSize: 13)),
                          if (groups.isNotEmpty) ...[
                            const SizedBox(height: 18),
                            const Text('Nasıl hazırlayalım?',
                              style: TextStyle(color: Color(0xFF17131C), fontSize: 18, fontWeight: FontWeight.w900)),
                            const SizedBox(height: 4),
                            const Text('Dilediğin sosları ve lezzetleri seç; fiyat anında güncellensin.',
                              style: TextStyle(color: Color(0xFF766A78), fontSize: 12)),
                          ],
                          const SizedBox(height: 12),
                          ...groups.map(_groupWidget),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
                      color: Colors.white,
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${_price(groups).toStringAsFixed(2)} ₺',
                              style: const TextStyle(
                                  color: Color(0xFF17131C),
                                  fontSize: 20,
                                  fontWeight: FontWeight.w900),
                            ),
                          ),
                          FilledButton(
                            onPressed: () => _add(groups),
                            child: const Text('Sepete ekle'),
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      );

  Widget _groupWidget(_OptionGroup group) {
    final selected = _selected[group.id] ?? <String>{};
    return Container(
      margin: const EdgeInsets.only(bottom: 13),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: const Color(0xFFE9DDE7)),
        boxShadow: const [
          BoxShadow(color: Color(0x0A17131C), blurRadius: 10, offset: Offset(0, 3)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(group.title, style: const TextStyle(
                  color: Color(0xFF17131C), fontWeight: FontWeight.w900, fontSize: 15,
                )),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: selected.isEmpty ? const Color(0xFFEEE7F2) : const Color(0xFFF7EAF1),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text('${selected.length}/${group.maxSelect}',
                  style: const TextStyle(color: Color(0xFFB85A91), fontWeight: FontWeight.w900, fontSize: 11)),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            group.minSelect == 0
                ? 'İsteğe bağlı · En fazla ${group.maxSelect} seçim yapabilirsin'
                : 'Zorunlu · En az ${group.minSelect}, en fazla ${group.maxSelect} seçim',
            style: const TextStyle(color: Color(0xFF766A78), fontSize: 11),
          ),
          const SizedBox(height: 10),
          ...group.choices.map((choice) {
            final checked = selected.contains(choice.id);
            return Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Material(
                color: checked ? const Color(0xFFF7EAF1) : const Color(0xFFFFFFFF),
                borderRadius: BorderRadius.circular(13),
                child: InkWell(
                  onTap: () => _toggle(group, choice),
                  borderRadius: BorderRadius.circular(13),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(13),
                      border: Border.all(
                        color: checked ? const Color(0xFFB85A91) : const Color(0xFFE9DDE7),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          group.maxSelect == 1
                              ? (checked ? Icons.radio_button_checked : Icons.radio_button_off)
                              : (checked ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded),
                          color: checked ? const Color(0xFFB85A91) : const Color(0xFF9A8D9A),
                          size: 21,
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Text(choice.label, style: TextStyle(
                            color: const Color(0xFF17131C),
                            fontWeight: checked ? FontWeight.w900 : FontWeight.w600,
                            fontSize: 13,
                          )),
                        ),
                        Text(
                          choice.extraPrice == 0 ? 'Dahil' : '+${choice.extraPrice.toStringAsFixed(2)} ₺',
                          style: TextStyle(
                            color: choice.extraPrice == 0 ? const Color(0xFF766A78) : const Color(0xFFB85A91),
                            fontWeight: FontWeight.w900,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}
