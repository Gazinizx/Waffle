import 'package:material_ui/material_ui.dart';

import '../../core/presentation.dart';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/backend.dart';
import '../loyalty/customer_stamps.dart';
import '../../core/money.dart';
import '../auth/auth_page.dart';

class OrdersHomePage extends StatefulWidget {
  const OrdersHomePage({super.key});

  @override
  State<OrdersHomePage> createState() => _OrdersHomePageState();
}

class _OrdersHomePageState extends State<OrdersHomePage> {
  late Future<List<Map<String, dynamic>>> _ordersFuture;
  RealtimeChannel? _ordersChannel;
  int _selectedFilter = 0;

  @override
  void initState() {
    super.initState();
    _ordersFuture = _loadOrders();
    _subscribeToOrders();
  }

  void _subscribeToOrders() {
    final user = Backend.isInitialized ? Backend.client.auth.currentUser : null;
    if (user == null) return;
    _ordersChannel = Backend.client
        .channel('customer-orders-${user.id}')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'orders',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'customer_id',
            value: user.id,
          ),
          callback: (payload) {
            if (mounted) {
              setState(() {
                _ordersFuture = _loadOrders();
              });
            }
          },
        )
        .subscribe();
  }

  Future<List<Map<String, dynamic>>> _loadOrders() async {
    if (!Backend.isInitialized) return [];
    final user = Backend.client.auth.currentUser;
    if (user == null) return [];
    final rows = await Backend.client
        .from('orders')
        .select(
          'id,order_number,status,fulfillment_type,total,loyalty_discount,loyalty_points_redeemed,coupon_discount,coupon_code_snapshot,created_at,businesses(name)',
        )
        .eq('customer_id', user.id)
        .order('created_at', ascending: false)
        .limit(50);
    return rows.map((row) => Map<String, dynamic>.from(row)).toList();
  }

  Future<void> _openLogin() async {
    await Navigator.of(context)
        .push<bool>(MaterialPageRoute(builder: (_) => const AuthPage()));
    if (mounted) {
      setState(() {
        _ordersFuture = _loadOrders();
      });
      _subscribeToOrders();
    }
  }

  @override
  void dispose() {
    final channel = _ordersChannel;
    if (channel != null) Backend.client.removeChannel(channel);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!Backend.isInitialized || Backend.client.auth.currentUser == null) {
      return PageNotice(
        icon: Icons.receipt_long_rounded,
        title: 'Siparişlerini burada takip et',
        body: 'Sipariş geçmişini görmek ve teslimatını takip etmek için hesabına giriş yap.',
        action: FilledButton(
          onPressed: _openLogin,
          child: const Text('Giriş yap'),
        ),
      );
    }

    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _ordersFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return PageNotice(
            icon: Icons.cloud_off_rounded,
            title: 'Siparişler yüklenemedi',
            body: 'İnternet bağlantını kontrol edip tekrar dene.',
            action: FilledButton.icon(
              onPressed: () => setState(() {
                _ordersFuture = _loadOrders();
              }),
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Yeniden dene'),
            ),
          );
        }

        final orders = snapshot.data ?? const <Map<String, dynamic>>[];
        if (orders.isEmpty) {
          return const PageNotice(
            icon: Icons.receipt_long_rounded,
            title: 'Henüz siparişin yok',
            body:
                'İlk siparişini verdiğinde durumunu buradan takip edebilirsin.',
          );
        }

        final activeStatuses = [
          'pending',
          'accepted',
          'preparing',
          'out_for_delivery',
          'ready_for_pickup',
        ];
        final visibleOrders = orders.where((order) {
          final active = activeStatuses.contains(order['status'] as String);
          return _selectedFilter == 0 ? active : !active;
        }).toList();

        return RefreshIndicator(
          color: const Color(0xFFB62651),
          onRefresh: () async {
            setState(() {
              _ordersFuture = _loadOrders();
            });
            await _ordersFuture.then<void>((_) {}, onError: (Object _) {});
          },
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 26),
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(23),
                  gradient: const LinearGradient(
                    colors: [Color(0xFF64263F), Color(0xFFB62651)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x248D5A45),
                      blurRadius: 18,
                      offset: Offset(0, 7),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Tatlı Krizim',
                            style: TextStyle(
                              color: Color(0xFFEEE7F2),
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 5),
                          const Text(
                            'Siparişlerim',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 23,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            '${orders.length} sipariş kaydı',
                            style: const TextStyle(
                              color: Color(0xFFEEE7F2),
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      width: 58,
                      height: 58,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: .15),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: const Icon(
                        Icons.receipt_long_rounded,
                        color: Colors.white,
                        size: 31,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 17),
              Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: const Color(0xFFE9DDE7),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _OrderFilterChip(
                        label: 'Aktif',
                        count: orders
                            .where((o) => activeStatuses.contains(o['status']))
                            .length,
                        selected: _selectedFilter == 0,
                        onTap: () => setState(() => _selectedFilter = 0),
                      ),
                    ),
                    const SizedBox(width: 5),
                    Expanded(
                      child: _OrderFilterChip(
                        label: 'Geçmiş',
                        count: orders
                            .where((o) => !activeStatuses.contains(o['status']))
                            .length,
                        selected: _selectedFilter == 1,
                        onTap: () => setState(() => _selectedFilter = 1),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 13),
              if (visibleOrders.isEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 22,
                    vertical: 32,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFFFFF),
                    borderRadius: BorderRadius.circular(21),
                    border: Border.all(color: const Color(0xFFE9DDE7)),
                  ),
                  child: Column(
                    children: [
                      Icon(
                        _selectedFilter == 0
                            ? Icons.delivery_dining_rounded
                            : Icons.history_rounded,
                        color: const Color(0xFFB62651),
                        size: 43,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        _selectedFilter == 0
                            ? 'Aktif siparişin yok'
                            : 'Sipariş geçmişin boş',
                        style: const TextStyle(
                          color: Color(0xFF40202D),
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        _selectedFilter == 0
                            ? 'Yeni sipariş verdiğinde durumunu burada takip edebilirsin.'
                            : 'Tamamlanan siparişlerin burada listelenecek.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Color(0xFF766A78),
                          fontSize: 11,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                )
              else
                ...visibleOrders.map((order) {
                  final business = order['businesses'];
                  final businessName = business is Map
                      ? business['name'] as String? ?? 'Tatlıcı'
                      : 'Tatlıcı';
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _OrderCard(
                      order: order,
                      businessName: businessName,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) =>
                              OrderDetailPage(orderId: order['id'] as String),
                        ),
                      ),
                    ),
                  );
                }),
            ],
          ),
        );
      },
    );
  }
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({
    required this.order,
    required this.businessName,
    required this.onTap,
  });

  final Map<String, dynamic> order;
  final String businessName;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final number = order['order_number'].toString();
    final total = formatLira(order['total'] as num);
    final status = order['status'] as String;
    final dateLabel = _formatOrderDate(order['created_at'] as String);
    final delivery = order['fulfillment_type'] == 'delivery';

    return Material(
      color: const Color(0xFFFFFFFF),
      borderRadius: BorderRadius.circular(21),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(21),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(21),
            border: Border.all(color: const Color(0xFFE9DDE7)),
            boxShadow: const [
              BoxShadow(
                color: Color(0x1017131C),
                blurRadius: 12,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 45,
                    height: 45,
                    decoration: BoxDecoration(
                      color: const Color(0xFFFCF1F6),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(
                      Icons.storefront_rounded,
                      color: Color(0xFFB62651),
                      size: 23,
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          businessName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xFF40202D),
                            fontWeight: FontWeight.w900,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Sipariş #$number',
                          style: const TextStyle(
                            color: Color(0xFF766A78),
                            fontSize: 10,
                          ),
                        ),
                      ],
                    ),
                  ),
                  _OrderStatus(status: status),
                ],
              ),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Divider(height: 1, color: Color(0xFFE9DDE7)),
              ),
              Row(
                children: [
                  const Icon(
                    Icons.calendar_today_rounded,
                    color: Color(0xFF9A8D9A),
                    size: 14,
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      dateLabel,
                      style: const TextStyle(
                        color: Color(0xFF766A78),
                        fontSize: 10,
                      ),
                    ),
                  ),
                  Icon(
                    delivery
                        ? Icons.delivery_dining_rounded
                        : Icons.shopping_bag_outlined,
                    color: const Color(0xFFB62651),
                    size: 16,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    delivery ? 'Paket servis' : 'Gel-al',
                    style: const TextStyle(
                      color: Color(0xFF766A78),
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 11),
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Toplam tutar',
                      style: TextStyle(color: Color(0xFF766A78), fontSize: 12),
                    ),
                  ),
                  Text(
                    total,
                    style: const TextStyle(
                      color: Color(0xFFB62651),
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(width: 3),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: Color(0xFFB62651),
                    size: 21,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OrderFilterChip extends StatelessWidget {
  const _OrderFilterChip({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(12),
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 8),
      decoration: BoxDecoration(
        color: selected ? const Color(0xFFB62651) : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            label,
            style: TextStyle(
              color: selected ? Colors.white : const Color(0xFF766A78),
              fontWeight: FontWeight.w900,
              fontSize: 12,
            ),
          ),
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: selected
                  ? Colors.white.withValues(alpha: .2)
                  : const Color(0xFFE9DDE7),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              count.toString(),
              style: TextStyle(
                color: selected ? Colors.white : const Color(0xFF766A78),
                fontSize: 10,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class OrderDetailPage extends StatefulWidget {
  const OrderDetailPage({required this.orderId, super.key});
  final String orderId;

  @override
  State<OrderDetailPage> createState() => _OrderDetailPageState();
}

class _OrderDetailPageState extends State<OrderDetailPage> {
  late Future<_OrderDetailData> _detailFuture;
  RealtimeChannel? _detailChannel;

  @override
  void initState() {
    super.initState();
    _detailFuture = _loadDetail();
    _detailChannel = Backend.client
        .channel('order-detail-${widget.orderId}')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'orders',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'id',
            value: widget.orderId,
          ),
          callback: (payload) {
            if (mounted) {
              setState(() {
                _detailFuture = _loadDetail();
              });
            }
          },
        )
        .subscribe();
  }

  Future<_OrderDetailData> _loadDetail() async {
    final orderRow = await Backend.client
        .from('orders')
        .select(
          'business_id,order_number,status,fulfillment_type,payment_method,subtotal,delivery_fee,total,loyalty_discount,loyalty_points_redeemed,coupon_discount,coupon_code_snapshot,delivery_address_snapshot,customer_note,created_at,businesses(name)',
        )
        .eq('id', widget.orderId)
        .single();
    final reviewRow = await Backend.client
        .from('business_reviews')
        .select('id,rating,comment')
        .eq('order_id', widget.orderId)
        .maybeSingle();
    final itemRows = await Backend.client
        .from('order_items')
        .select(
          'product_name_snapshot,unit_price_snapshot,quantity,options_snapshot,line_total',
        )
        .eq('order_id', widget.orderId);

    final order = Map<String, dynamic>.from(orderRow);
    final business = order['businesses'];
    final businessName = business is Map
        ? business['name'] as String? ?? 'Tatlıcı'
        : 'Tatlıcı';
    final items = itemRows
        .map((row) => Map<String, dynamic>.from(row as Map))
        .toList();

    return _OrderDetailData(
      order: order,
      businessName: businessName,
      items: items,
      review: reviewRow == null ? null : Map<String, dynamic>.from(reviewRow),
    );
  }

  @override
  void dispose() {
    final channel = _detailChannel;
    if (channel != null) Backend.client.removeChannel(channel);
    super.dispose();
  }

  bool _rating = false;

  Future<void> rateBusiness(_OrderDetailData data) async {
    final user = Backend.client.auth.currentUser;
    if (_rating || user == null || data.review != null) return;
    _rating = true;
    var rating = 5;
    var comment = '';
    try {
      final chosen = await showDialog<int>(
        context: context,
        builder: (dialog) => StatefulBuilder(
          builder: (context, rebuild) => AlertDialog(
            scrollable: true,
            insetPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 18,
            ),
            title: const DialogHeading(
              Icons.star_outline_rounded,
              Text('İşletmeyi değerlendir'),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Deneyimini 5 yıldız üzerinden puanla.'),
                Row(
                  children: List.generate(
                    5,
                    (i) => Expanded(
                      child: IconButton(
                        padding: EdgeInsets.zero,
                        tooltip: '${i + 1} yıldız',
                        onPressed: () => rebuild(() => rating = i + 1),
                        icon: Icon(
                          i < rating
                              ? Icons.star_rounded
                              : Icons.star_outline_rounded,
                          color: const Color(0xFFB62651),
                          size: 30,
                        ),
                      ),
                    ),
                  ),
                ),
                TextField(
                  onChanged: (value) => comment = value.trim(),
                  maxLength: 500,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Yorumun (isteğe bağlı)',
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialog),
                child: const Text('Vazgeç'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialog, rating),
                child: const Text('Gönder'),
              ),
            ],
          ),
        ),
      );
      if (chosen == null ||
          !mounted ||
          Backend.client.auth.currentUser?.id != user.id) {
        return;
      }
      await Backend.client.from('business_reviews').insert({
        'business_id': data.order['business_id'],
        'order_id': widget.orderId,
        'customer_id': user.id,
        'rating': chosen,
        'comment': comment.isEmpty ? null : comment,
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Değerlendirmen kaydedildi.')),
        );
        setState(() {
          _detailFuture = _loadDetail();
        });
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Değerlendirme kaydedilemedi. Tekrar dene.'),
          ),
        );
      }
    } finally {
      _rating = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Sipariş detayı')),
      body: FutureBuilder<_OrderDetailData>(
        future: _detailFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: TextButton(
                onPressed: () => setState(() {
                  _detailFuture = _loadDetail();
                }),
                child: const Text('Sipariş detayı yüklenemedi · Yeniden dene'),
              ),
            );
          }

          final data = snapshot.data!;
          final order = data.order;
          final subtotal = (order['subtotal'] as num).toDouble();
          final deliveryFee = (order['delivery_fee'] as num).toDouble();
          final total = (order['total'] as num).toDouble();
          final loyaltyDiscount = (order['loyalty_discount'] as num? ?? 0)
              .toDouble();
          final redeemedPoints = order['loyalty_points_redeemed'] as int? ?? 0;
          final couponDiscount = (order['coupon_discount'] as num? ?? 0)
              .toDouble();
          final couponCode = order['coupon_code_snapshot'] as String? ?? '';
          final number = order['order_number'].toString();
          final dateLabel = _formatOrderDate(order['created_at'] as String);

          return ListView(
            padding: const EdgeInsets.all(18),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        data.businessName,
                        style: const TextStyle(
                          color: Color(0xFF40202D),
                          fontSize: 19,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 7),
                      Text(
                        'Sipariş #$number',
                        style: const TextStyle(
                          color: Color(0xFF766A78),
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 10),
                      _OrderStatus(status: order['status'] as String),
                      const SizedBox(height: 16),
                      _OrderProgress(status: order['status'] as String),
                      const SizedBox(height: 12),
                      Text(
                        dateLabel,
                        style: const TextStyle(
                          color: Color(0xFF766A78),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Ürünler',
                style: TextStyle(
                  color: Color(0xFF40202D),
                  fontWeight: FontWeight.w900,
                  fontSize: 17,
                ),
              ),
              const SizedBox(height: 8),
              ...data.items.map((item) {
                final options = item['options_snapshot'] as List? ?? [];
                final optionLabels = options
                    .whereType<Map>()
                    .map((option) => option['label']?.toString() ?? '')
                    .where((label) => label.isNotEmpty)
                    .join(' · ');
                final quantity = item['quantity'] as int;
                final lineTotal = formatLira(item['line_total'] as num);
                final productName = item['product_name_snapshot'] as String;

                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  productName,
                                  style: const TextStyle(
                                    color: Color(0xFF40202D),
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              Text(
                                '×$quantity',
                                style: const TextStyle(
                                  color: Color(0xFF766A78),
                                ),
                              ),
                            ],
                          ),
                          if (optionLabels.isNotEmpty) ...[
                            const SizedBox(height: 5),
                            Text(
                              optionLabels,
                              style: const TextStyle(
                                color: Color(0xFF766A78),
                                fontSize: 11,
                              ),
                            ),
                          ],
                          const SizedBox(height: 8),
                          Align(
                            alignment: Alignment.centerRight,
                            child: Text(
                              lineTotal,
                              style: const TextStyle(
                                color: Color(0xFF40202D),
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      _DetailPriceRow(label: 'Ürünler', value: subtotal),
                      const SizedBox(height: 7),
                      _DetailPriceRow(label: 'Teslimat', value: deliveryFee),
                      if (loyaltyDiscount > 0)
                        _DetailPriceRow(
                          label: 'Puan indirimi ($redeemedPoints puan)',
                          value: -loyaltyDiscount,
                        ),
                      if (couponDiscount > 0)
                        _DetailPriceRow(
                          label: 'Kupon indirimi ($couponCode)',
                          value: -couponDiscount,
                        ),
                      const Divider(height: 20),
                      _DetailPriceRow(
                        label: 'Toplam',
                        value: total,
                        emphasize: true,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              if (order['status'] == 'completed' && order['business_id'] is String)
                StampShortcut(businessId: order['business_id'] as String),
              if (order['status'] == 'completed') ...[
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: data.review == null
                      ? FilledButton.icon(
                          onPressed: () => rateBusiness(data),
                          icon: const Icon(Icons.star_rounded),
                          label: const Text('İşletmeyi değerlendir'),
                        )
                      : OutlinedButton.icon(
                          onPressed: null,
                          icon: const Icon(Icons.check_circle_outline_rounded),
                          label: const Text('Değerlendirmen alındı'),
                        ),
                ),
              ],
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(
                        Icons.payments_outlined,
                        color: Color(0xFFB62651),
                      ),
                      title: const Text('Ödeme'),
                      subtitle: Text(
                        order['payment_method'] == 'cash' ? 'Nakit' : '—',
                      ),
                    ),
                    if (order['delivery_address_snapshot'] != null)
                      ListTile(
                        leading: const Icon(
                          Icons.location_on_outlined,
                          color: Color(0xFFB62651),
                        ),
                        title: const Text('Teslimat adresi'),
                        subtitle: Text(
                          order['delivery_address_snapshot'] as String,
                        ),
                      ),
                    if (order['customer_note'] != null)
                      ListTile(
                        leading: const Icon(
                          Icons.notes_outlined,
                          color: Color(0xFFB62651),
                        ),
                        title: const Text('Sipariş notu'),
                        subtitle: Text(order['customer_note'] as String),
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _OrderProgress extends StatelessWidget {
  const _OrderProgress({required this.status});
  final String status;

  @override
  Widget build(BuildContext context) {
    const stages = <String>[
      'pending',
      'accepted',
      'preparing',
      'out_for_delivery',
      'completed',
    ];
    const labels = <String>[
      'Alındı',
      'Onaylandı',
      'Hazırlanıyor',
      'Yolda',
      'Teslim edildi',
    ];
    final cancelled = status == 'cancelled' || status == 'rejected';
    final current = stages.indexOf(status);
    if (cancelled) {
      return Text(
        status == 'cancelled' ? 'Sipariş iptal edildi' : 'Sipariş reddedildi',
        style: TextStyle(
          color: Theme.of(context).colorScheme.error,
          fontWeight: FontWeight.w800,
        ),
      );
    }
    if (current < 0 && status != 'ready_for_pickup') {
      return const SizedBox.shrink();
    }
    final active = status == 'ready_for_pickup' ? 2 : current;
    const accent = Color(0xFFB62651);
    const line = Color(0xFFEBDDE2);
    return Column(
      children: List.generate(stages.length, (index) {
        final selected = index == active;
        final done = index < active || status == 'completed';
        final label = selected && status == 'ready_for_pickup'
            ? 'Teslimata hazır'
            : labels[index];
        return Semantics(
          selected: selected,
          child: Row(
            children: [
              Column(
                children: [
                  Container(
                    width: 2,
                    height: 7,
                    color: index == 0
                        ? Colors.transparent
                        : index <= active
                        ? accent
                        : line,
                  ),
                  Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      color: done
                          ? accent
                          : selected
                          ? const Color(0xFFFFE5EE)
                          : Colors.white,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: selected || done ? accent : line,
                        width: 2,
                      ),
                    ),
                    child: done
                        ? const Icon(
                            Icons.check_rounded,
                            color: Colors.white,
                            size: 15,
                          )
                        : selected
                        ? const Icon(Icons.circle, color: accent, size: 9)
                        : null,
                  ),
                  Container(
                    width: 2,
                    height: 7,
                    color: index == stages.length - 1
                        ? Colors.transparent
                        : done
                        ? accent
                        : line,
                  ),
                ],
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    color: selected
                        ? accent
                        : done
                        ? const Color(0xFF40202D)
                        : const Color(0xFF766A78),
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
              ),
            ],
          ),
        );
      }),
    );
  }
}

class _OrderDetailData {
  const _OrderDetailData({
    required this.order,
    required this.businessName,
    required this.items,
    this.review,
  });
  final Map<String, dynamic> order;
  final String businessName;
  final List<Map<String, dynamic>> items;
  final Map<String, dynamic>? review;
}

class _OrderStatus extends StatelessWidget {
  const _OrderStatus({required this.status});
  final String status;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
    decoration: BoxDecoration(
      color: const Color(0xFFFCF1F6),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      _statusLabel(status),
      style: const TextStyle(
        color: Color(0xFFB62651),
        fontSize: 10,
        fontWeight: FontWeight.w800,
      ),
    ),
  );
}

class _DetailPriceRow extends StatelessWidget {
  const _DetailPriceRow({
    required this.label,
    required this.value,
    this.emphasize = false,
  });
  final String label;
  final double value;
  final bool emphasize;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      spacing: 10,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          label,
          style: TextStyle(
            color: emphasize
                ? const Color(0xFF40202D)
                : const Color(0xFF766A78),
            fontWeight: emphasize ? FontWeight.w900 : FontWeight.w500,
          ),
        ),

        Text(
          formatLira(value),
          style: TextStyle(
            color: const Color(0xFF40202D),
            fontSize: emphasize ? 19 : 13,
            fontWeight: emphasize ? FontWeight.w900 : FontWeight.w700,
          ),
        ),
      ],
    ),
  );
}

String _statusLabel(String status) {
  switch (status) {
    case 'pending':
      return 'Onay bekliyor';
    case 'accepted':
      return 'Onaylandı';
    case 'preparing':
      return 'Hazırlanıyor';
    case 'ready_for_pickup':
      return 'Teslim alınabilir';
    case 'out_for_delivery':
      return 'Yola çıktı';
    case 'completed':
      return 'Tamamlandı';
    case 'cancelled':
      return 'İptal edildi';
    case 'rejected':
      return 'Reddedildi';
    default:
      return 'Durum güncelleniyor';
  }
}

String _formatOrderDate(String raw) {
  final date = DateTime.tryParse(raw)?.toLocal();
  if (date == null) return '';
  final day = date.day.toString().padLeft(2, '0');
  final month = date.month.toString().padLeft(2, '0');
  final year = date.year.toString();
  final hour = date.hour.toString().padLeft(2, '0');
  final minute = date.minute.toString().padLeft(2, '0');
  return '$day.$month.$year · $hour:$minute';
}
