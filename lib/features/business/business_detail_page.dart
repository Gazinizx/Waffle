import 'package:material_ui/material_ui.dart';

import '../../core/dessert_art.dart';

import '../../core/presentation.dart';

import '../../core/backend.dart';
import '../loyalty/customer_stamps.dart';
import '../../core/money.dart';
import '../addresses/address_book_page.dart';
import '../../core/cart_controller.dart';
import '../../core/delivery_availability.dart';
import '../favorites/favorite_button.dart';
import 'business_reviews_page.dart';
import '../../data/models/business.dart';
import '../cart/cart_page.dart';

class BusinessDetailPage extends StatefulWidget {
  const BusinessDetailPage({
    required this.business,
    this.initialProductId,
    super.key,
  });

  final Business business;
  final String? initialProductId;

  @override
  State<BusinessDetailPage> createState() => _BusinessDetailPageState();
}

class _BusinessDetailPageState extends State<BusinessDetailPage> {
  late Future<_StoreData> _storeFuture;
  bool _openedInitial = false;

  void _showInitialProduct(_StoreData data) {
    final id = widget.initialProductId;
    if (id == null || _openedInitial) return;
    _openedInitial = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
      final product = data.products.where((p) => p.id == id).firstOrNull;
      if (product == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Bu ürün şu anda satışta değil.')),
        );
      } else {
        _openProduct(product);
      }
    });
  }

  @override
  void initState() {
    super.initState();
    _storeFuture = _loadStore();
  }

  Future<_StoreData> _loadStore() async {
    final availableIds =
        await DeliveryAvailability.deliverableBusinessIdsForDefaultAddress();
    if (!availableIds.contains(widget.business.id)) {
      throw const _OutsideDeliveryArea();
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
          .or('stock_quantity.is.null,stock_quantity.gt.0')
          .order('sort_order'),
      Backend.client
          .from('business_rating_summary')
          .select('average_rating,rating_count')
          .eq('business_id', widget.business.id)
          .maybeSingle(),
      Backend.client
          .from('business_public_reviews')
          .select('rating,comment,created_at')
          .eq('business_id', widget.business.id)
          .order('created_at', ascending: false)
          .limit(3),
    ]);
    return _StoreData(
      categories: (result[0] as List)
          .map(
            (row) =>
                _StoreCategory.fromJson(Map<String, dynamic>.from(row as Map)),
          )
          .toList(),
      products: (result[1] as List)
          .map(
            (row) =>
                _StoreProduct.fromJson(Map<String, dynamic>.from(row as Map)),
          )
          .toList(),
      rating: result[2] == null
          ? null
          : Map<String, dynamic>.from(result[2] as Map),
      reviews: (result[3] as List)
          .map((row) => Map<String, dynamic>.from(row as Map))
          .toList(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final business = widget.business;
    const ink = Color(0xFF40202D);
    const muted = Color(0xFF796D82);
    const cream = Color(0xFFFFF8F5);
    const caramel = Color(0xFFB62651);
    return Scaffold(
      backgroundColor: cream,
      appBar: AppBar(
        backgroundColor: cream,
        foregroundColor: ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Text(
          business.name,
          style: const TextStyle(
            fontWeight: FontWeight.w900,
            letterSpacing: -.4,
          ),
        ),
        actions: [
          ValueListenableBuilder<List<CartLine>>(
            valueListenable: CartController.items,
            builder: (context, items, _) => IconButton(
              tooltip: 'Sepetim',
              onPressed: () => Navigator.of(context)
                  .push(MaterialPageRoute(builder: (_) => const CartPage())),
              icon: Badge(
                isLabelVisible: items.isNotEmpty,
                label: Text(
                  items
                      .fold<int>(0, (count, item) => count + item.quantity)
                      .toString(),
                ),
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
            return const Center(
              child: CircularProgressIndicator(color: caramel),
            );
          }
          if (snapshot.error is _OutsideDeliveryArea) {
            return _StoreNotice(
              message: 'Bu işletme seçili adresine teslimat yapmıyor.',
              action: TextButton.icon(
                onPressed: () async {
                  await Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const AddressBookPage()),
                  );
                  if (mounted) {
                    setState(() {
                      _storeFuture = _loadStore();
                    });
                  }
                },
                icon: const Icon(Icons.location_on_outlined),
                label: const Text('Adres değiştir'),
              ),
            );
          }
          if (snapshot.hasError) {
            return _StoreNotice(
              message: 'Menü yüklenemedi. İnternet bağlantını kontrol edip tekrar dene.',
              action: TextButton(
                onPressed: () => setState(() {
                  _storeFuture = _loadStore();
                }),
                child: const Text('Yeniden dene'),
              ),
            );
          }
          final data = snapshot.data!;
          _showInitialProduct(data);
          final reviewCount =
              data.rating?['rating_count'] ?? data.reviews.length;
          final average = (data.rating?['average_rating'] as num?)?.toDouble();
          return RefreshIndicator(
            color: caramel,
            onRefresh: () async {
              setState(() {
                _storeFuture = _loadStore();
              });
              await _storeFuture.then<void>((_) {}, onError: (Object _) {});
            },
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          height: 244,
                          width: double.infinity,
                          clipBehavior: Clip.antiAlias,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(30),
                            color: const Color(0xFFE8D9EB),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x1C281A30),
                                blurRadius: 22,
                                offset: Offset(0, 9),
                              ),
                            ],
                          ),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              if (business.coverUrl?.isNotEmpty == true)
                                Image.network(
                                  business.coverUrl!,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) =>
                                      const _StoreCoverFallback(),
                                )
                              else
                                const _StoreCoverFallback(),
                              const DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      Color(0x08000000),
                                      Color(0xAA1D1024),
                                    ],
                                  ),
                                ),
                              ),
                              Positioned(
                                left: 18,
                                right: 18,
                                bottom: 18,
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 10,
                                              vertical: 6,
                                            ),
                                            decoration: BoxDecoration(
                                              color: const Color(0xE6F7F1F8),
                                              borderRadius:
                                                  BorderRadius.circular(30),
                                            ),
                                            child: const Text(
                                              'TATLI KRİZİM · LEZZET DURAĞI',
                                              style: TextStyle(
                                                color: ink,
                                                fontSize: 9,
                                                fontWeight: FontWeight.w900,
                                                letterSpacing: 1.1,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(height: 9),
                                          Text(
                                            business.name,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 26,
                                              height: 1.05,
                                              fontWeight: FontWeight.w900,
                                              shadows: [
                                                Shadow(
                                                  color: Colors.black54,
                                                  blurRadius: 10,
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (business.logoUrl?.isNotEmpty == true)
                                      Container(
                                        width: 62,
                                        height: 62,
                                        margin: const EdgeInsets.only(left: 10),
                                        clipBehavior: Clip.antiAlias,
                                        decoration: BoxDecoration(
                                          color: cream,
                                          borderRadius: BorderRadius.circular(
                                            18,
                                          ),
                                          border: Border.all(
                                            color: Colors.white,
                                            width: 2,
                                          ),
                                        ),
                                        child: Image.network(
                                          business.logoUrl!,
                                          fit: BoxFit.cover,
                                          errorBuilder: (_, __, ___) =>
                                              const Icon(
                                                Icons.storefront_rounded,
                                                color: ink,
                                              ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        Material(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(24),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(22),
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => BusinessReviewsPage(
                                  businessId: business.id,
                                ),
                              ),
                            ),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 15,
                              ),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(22),
                                border: Border.all(
                                  color: const Color(0xFFF2D5DE),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 48,
                                    height: 48,
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFF0E4F3),
                                      borderRadius: BorderRadius.circular(15),
                                    ),
                                    child: const Icon(
                                      Icons.star_rounded,
                                      color: caramel,
                                      size: 29,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          average == null
                                              ? 'Yeni işletme'
                                              : average
                                                    .toStringAsFixed(1)
                                                    .replaceFirst('.', ','),
                                          style: const TextStyle(
                                            color: ink,
                                            fontSize: 21,
                                            fontWeight: FontWeight.w900,
                                          ),
                                        ),
                                        Text(
                                          '$reviewCount müşteri değerlendirmesi',
                                          style: const TextStyle(
                                            color: muted,
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const Text(
                                    'Yorumlar',
                                    style: TextStyle(
                                      color: caramel,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                  const SizedBox(width: 3),
                                  const Icon(
                                    Icons.arrow_forward_ios_rounded,
                                    color: caramel,
                                    size: 13,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        StampShortcut(businessId: business.id),
                        if (business.description?.isNotEmpty == true) ...[
                          const SizedBox(height: 16),
                          Text(
                            business.description!,
                            style: const TextStyle(
                              color: muted,
                              height: 1.5,
                              fontSize: 13,
                            ),
                          ),
                        ],
                        const SizedBox(height: 15),
                        Wrap(
                          spacing: 7,
                          runSpacing: 7,
                          children: [
                            if (business.deliveryEnabled)
                              const _PremiumInfoPill(
                                icon: Icons.delivery_dining_rounded,
                                label: 'Paket servis',
                              ),
                            _PremiumInfoPill(
                              icon: Icons.timer_outlined,
                              label:
                                  '${business.estimatedPrepMinutes} dk hazırlık',
                            ),
                            if (business.district?.isNotEmpty == true)
                              _PremiumInfoPill(
                                icon: Icons.location_on_outlined,
                                label: business.district!,
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                if (data.reviews.isNotEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(18, 0, 18, 8),
                      child: Container(
                        padding: const EdgeInsets.all(15),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFEBEF),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: const Color(0xFFF2D5DE)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Expanded(
                                  child: Text(
                                    'Misafirlerimiz ne diyor?',
                                    style: TextStyle(
                                      color: ink,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ),
                                TextButton(
                                  onPressed: () => Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => BusinessReviewsPage(
                                        businessId: business.id,
                                      ),
                                    ),
                                  ),
                                  child: const Text('Tümü'),
                                ),
                              ],
                            ),
                            Row(
                              children: List.generate(
                                5,
                                (i) => Icon(
                                  i <
                                          ((data.reviews.first['rating'] as num)
                                              .round())
                                      ? Icons.star_rounded
                                      : Icons.star_outline_rounded,
                                  color: caramel,
                                  size: 17,
                                ),
                              ),
                            ),
                            if ((data.reviews.first['comment'] as String? ?? '')
                                .trim()
                                .isNotEmpty) ...[
                              const SizedBox(height: 7),
                              Text(
                                '“${(data.reviews.first['comment'] as String).trim()}”',
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: ink,
                                  fontSize: 12,
                                  height: 1.4,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(18, 14, 18, 4),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'BUGÜN NE YESEN?',
                                style: TextStyle(
                                  color: caramel,
                                  fontSize: 9,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 1.4,
                                ),
                              ),
                              SizedBox(height: 3),
                              Text(
                                'Menüyü keşfet',
                                style: TextStyle(
                                  color: ink,
                                  fontSize: 23,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: -.6,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          '${data.products.length} lezzet',
                          style: const TextStyle(
                            color: muted,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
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
                      child: _StoreNotice(
                        message: 'Bu işletmede henüz yayında ürün yok.',
                      ),
                    ),
                  )
                else if (data.categories.isEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
                      child: _StoreProductGrid(
                        products: data.products,
                        onOpen: _openProduct,
                      ),
                    ),
                  )
                else ...[
                  ...data.categories.map((category) {
                    final items = data.products
                        .where((p) => p.categoryId == category.id)
                        .toList();
                    if (items.isEmpty) {
                      return const SliverToBoxAdapter(child: SizedBox.shrink());
                    }
                    return SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(18, 14, 18, 5),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    category.name,
                                    style: const TextStyle(
                                      color: ink,
                                      fontSize: 17,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ),
                                Text(
                                  '${items.length} ürün',
                                  style: const TextStyle(
                                    color: muted,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 9),
                            _StoreProductGrid(
                              products: items,
                              onOpen: _openProduct,
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                  if (data.products.any((p) => p.categoryId == null))
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Diğer lezzetler',
                              style: TextStyle(
                                color: ink,
                                fontSize: 17,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            const SizedBox(height: 9),
                            _StoreProductGrid(
                              products: data.products
                                  .where((p) => p.categoryId == null)
                                  .toList(),
                              onOpen: _openProduct,
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
                const SliverToBoxAdapter(child: SizedBox(height: 28)),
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
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) =>
          _ProductOptionsSheet(business: widget.business, product: product),
    );
    if (added == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Ürün sepetine eklendi.'),
          action: SnackBarAction(
            label: 'Sepete git',
            onPressed: () {
              if (mounted) {
                Navigator.of(context)
                    .push(MaterialPageRoute(builder: (_) => const CartPage()));
              }
            },
          ),
        ),
      );
    }
  }
}

class _StoreProductGrid extends StatelessWidget {
  const _StoreProductGrid({required this.products, required this.onOpen});
  final List<_StoreProduct> products;
  final ValueChanged<_StoreProduct> onOpen;

  @override
  Widget build(BuildContext context) => ListView.separated(
    shrinkWrap: true,
    physics: const NeverScrollableScrollPhysics(),
    itemCount: products.length,
    itemBuilder: (context, index) => _ProductCard(
      product: products[index],
      onTap: () => onOpen(products[index]),
    ),
    separatorBuilder: (_, __) => const SizedBox(height: 10),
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
        colors: [
          Color(0xFF42264D),
          Color(0xFF87466F),
          Color(0xFFC16B9A),
          Color(0xFFD9AD65),
        ],
        stops: [0, .42, .78, 1],
      ),
    ),
    child: Stack(
      fit: StackFit.expand,
      children: [
        Positioned(
          right: -28,
          top: -48,
          child: Container(
            width: 190,
            height: 190,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withValues(alpha: .07),
            ),
          ),
        ),
        Positioned(
          left: -36,
          bottom: -76,
          child: Container(
            width: 210,
            height: 210,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: Colors.white.withValues(alpha: .12),
                width: 22,
              ),
            ),
          ),
        ),
        const Center(
          child: Icon(
            Icons.storefront_rounded,
            color: Color(0xFFFCEAF3),
            size: 66,
          ),
        ),
      ],
    ),
  );
}

class _OutsideDeliveryArea implements Exception {
  const _OutsideDeliveryArea();
}

class _StoreData {
  const _StoreData({
    required this.categories,
    required this.products,
    required this.reviews,
    this.rating,
  });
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

class _PremiumInfoPill extends StatelessWidget {
  const _PremiumInfoPill({required this.icon, required this.label});
  final IconData icon;
  final String label;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
    decoration: BoxDecoration(
      color: const Color(0xFFF3E7D8),
      borderRadius: BorderRadius.circular(30),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: const Color(0xFF9B5D2E)),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            label,
            style: const TextStyle(
              color: Color(0xFF65432E),
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    ),
  );
}

class _ProductCard extends StatelessWidget {
  const _ProductCard({required this.product, required this.onTap});
  final _StoreProduct product;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    elevation: 0,
    color: Colors.white,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(21),
      side: const BorderSide(color: Color(0xFFF2D5DE)),
    ),
    child: InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 128),
        child: Row(
          children: [
            SizedBox(
              width: MediaQuery.sizeOf(context).width < 360 ? 88 : 110,
              height: 132,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  product.imageUrl == null || product.imageUrl!.isEmpty
                      ? DessertArt(product.name)
                      : Image.network(
                          product.imageUrl!,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => DessertArt(product.name),
                        ),
                  Positioned(
                    top: 6,
                    right: 6,
                    child: DecoratedBox(
                      decoration: const BoxDecoration(
                        color: Color(0xF2FFFFFF),
                        shape: BoxShape.circle,
                      ),
                      child: FavoriteButton(productId: product.id),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(13, 11, 12, 11),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      product.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFF40202D),
                        fontWeight: FontWeight.w900,
                        fontSize: 14,
                        height: 1.15,
                      ),
                    ),
                    if (product.description?.isNotEmpty == true) ...[
                      const SizedBox(height: 5),
                      Text(
                        product.description!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFF796D82),
                          fontSize: 12,
                          height: 1.35,
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            formatLira(product.price),
                            style: const TextStyle(
                              color: Color(0xFFB62651),
                              fontWeight: FontWeight.w900,
                              fontSize: 17,
                            ),
                          ),
                        ),
                        Container(
                          width: 34,
                          height: 34,
                          decoration: const BoxDecoration(
                            gradient: LinearGradient(
                              colors: [Color(0xFF64263F), Color(0xFFB62651)],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.add_rounded,
                            color: Colors.white,
                            size: 22,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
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
            const Icon(Icons.storefront_outlined, color: Color(0xFFB62651)),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(color: Color(0xFF796D82)),
              ),
            ),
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
  const _ProductOptionsSheet({required this.business, required this.product});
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
      output.add(
        _OptionGroup(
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
        ),
      );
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

  bool _added = false;

  Future<void> _add(List<_OptionGroup> groups) async {
    if (_added) return;
    for (final group in groups) {
      if ((_selected[group.id]?.length ?? 0) < group.minSelect) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('“${group.title}” alanını tamamla.')),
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

    final previous = CartController.businessId;
    if (previous != null && previous != item.businessId) {
      final replace = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          scrollable: true,
          title: const DialogHeading(
            Icons.shopping_bag_outlined,
            Text('Yeni sepet oluşturulsun mu?'),
            caution: true,
          ),
          content: Text(
            '${CartController.items.value.first.businessName} sepetindeki ürünler kaldırılacak. Her sipariş tek işletmeden verilebilir.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog),
              child: const Text('Vazgeç'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: const Text('Yeni sepet oluştur'),
            ),
          ],
        ),
      );
      if (!mounted ||
          replace != true ||
          previous != CartController.businessId) {
        return;
      }
      CartController.clear();
    }
    if (!CartController.add(item)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Ürün eklenemedi. Menüyü yenileyip tekrar dene.'),
        ),
      );
      return;
    }
    _added = true;
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: DraggableScrollableSheet(
      initialChildSize: 0.83,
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
              return _StoreNotice(
                message: 'Ürün seçenekleri yüklenemedi.',
                action: TextButton(
                  onPressed: () => setState(() {
                    _groupsFuture = _loadGroups();
                  }),
                  child: const Text('Yeniden dene'),
                ),
              );
            }
            final groups = snapshot.data ?? const <_OptionGroup>[];
            final missing = groups
                .where(
                  (group) =>
                      (_selected[group.id]?.length ?? 0) < group.minSelect,
                )
                .firstOrNull;
            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    children: [
                      const SizedBox(width: 48),
                      Expanded(
                        child: Center(
                          child: Container(
                            width: 42,
                            height: 5,
                            decoration: BoxDecoration(
                              color: const Color(0xFFE3CBD3),
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Kapat',
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView(
                    controller: scrollController,
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                    children: [
                      Container(
                        height: 164,
                        width: double.infinity,
                        clipBehavior: Clip.antiAlias,
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFEBEF),
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child:
                            widget.product.imageUrl == null ||
                                widget.product.imageUrl!.isEmpty
                            ? DessertArt(widget.product.name)
                            : Image.network(
                                widget.product.imageUrl!,
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) =>
                                    DessertArt(widget.product.name),
                              ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        widget.product.name,
                        style: const TextStyle(
                          color: Color(0xFF40202D),
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      if (widget.product.description?.isNotEmpty == true)
                        Padding(
                          padding: const EdgeInsets.only(top: 5),
                          child: Text(
                            widget.product.description!,
                            style: const TextStyle(
                              color: Color(0xFF796D82),
                              height: 1.35,
                            ),
                          ),
                        ),
                      const SizedBox(height: 8),
                      Text(
                        'Ürün fiyatı · ${formatLira(widget.product.price)}',
                        style: const TextStyle(
                          color: Color(0xFFB62651),
                          fontWeight: FontWeight.w900,
                          fontSize: 13,
                        ),
                      ),
                      if (groups.isNotEmpty) ...[
                        const SizedBox(height: 18),
                        const Text(
                          'Nasıl hazırlayalım?',
                          style: TextStyle(
                            color: Color(0xFF40202D),
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Seçenekleri değiştirdikçe toplam fiyat güncellenir.',
                          style: TextStyle(
                            color: Color(0xFF796D82),
                            fontSize: 12,
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      ...groups.map(_groupWidget),
                    ],
                  ),
                ),
                if (missing != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Text(
                      missing.choices.length < missing.minSelect
                          ? 'Bu ürün için yeterli seçenek kalmadı.'
                          : '“${missing.title}” alanını tamamla.',
                      style: const TextStyle(
                        color: Color(0xFFB62651),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                Container(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    border: Border(top: BorderSide(color: Color(0xFFF2D5DE))),
                  ),
                  width: double.infinity,
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    runSpacing: 4,
                    children: [
                      Text(
                        formatLira(_price(groups)),
                        style: const TextStyle(
                          color: Color(0xFF40202D),
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      FilledButton(
                        onPressed: missing != null ? null : () => _add(groups),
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
        border: Border.all(color: const Color(0xFFF2D5DE)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A17131C),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  group.title,
                  style: const TextStyle(
                    color: Color(0xFF40202D),
                    fontWeight: FontWeight.w900,
                    fontSize: 15,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: selected.isEmpty
                      ? const Color(0xFFE8E0EF)
                      : const Color(0xFFEDE3F1),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '${selected.length}/${group.maxSelect}',
                  style: const TextStyle(
                    color: Color(0xFFB62651),
                    fontWeight: FontWeight.w900,
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            group.minSelect == 0
                ? 'İsteğe bağlı · En fazla ${group.maxSelect} seçim yapabilirsin'
                : group.minSelect == group.maxSelect
                ? 'Zorunlu · ${group.minSelect} seçim yap'
                : 'Zorunlu · En az ${group.minSelect}, en fazla ${group.maxSelect} seçim',
            style: const TextStyle(color: Color(0xFF796D82), fontSize: 11),
          ),
          const SizedBox(height: 10),
          ...group.choices.map((choice) {
            final checked = selected.contains(choice.id);
            return Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Material(
                color: checked
                    ? const Color(0xFFEDE3F1)
                    : const Color(0xFFFFFFFF),
                borderRadius: BorderRadius.circular(13),
                child: InkWell(
                  onTap: () => _toggle(group, choice),
                  borderRadius: BorderRadius.circular(13),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(13),
                      border: Border.all(
                        color: checked
                            ? const Color(0xFFB62651)
                            : const Color(0xFFF2D5DE),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          group.maxSelect == 1
                              ? (checked
                                    ? Icons.radio_button_checked
                                    : Icons.radio_button_off)
                              : (checked
                                    ? Icons.check_box_rounded
                                    : Icons.check_box_outline_blank_rounded),
                          color: checked
                              ? const Color(0xFFB62651)
                              : const Color(0xFF9A8D9A),
                          size: 21,
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Text(
                            choice.label,
                            style: TextStyle(
                              color: const Color(0xFF40202D),
                              fontWeight: checked
                                  ? FontWeight.w900
                                  : FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        Text(
                          choice.extraPrice == 0
                              ? 'Dahil'
                              : '+${formatLira(choice.extraPrice)}',
                          style: TextStyle(
                            color: choice.extraPrice == 0
                                ? const Color(0xFF796D82)
                                : const Color(0xFFB62651),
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
