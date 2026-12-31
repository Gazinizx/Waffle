import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/backend.dart';
import 'orders_home_page.dart';

/// Shows the customer's most recent active delivery order
/// directly on the home screen. Completed/cancelled orders are intentionally
/// excluded and remain available in order history.
class ActiveOrderHomeSection extends StatefulWidget {
  const ActiveOrderHomeSection({super.key});

  @override
  State<ActiveOrderHomeSection> createState() => _ActiveOrderHomeSectionState();
}

class _ActiveOrderHomeSectionState extends State<ActiveOrderHomeSection> {
  static const _activeStatuses = <String>[
    'pending',
    'accepted',
    'preparing',
    'out_for_delivery',
  ];

  late Future<Map<String, dynamic>?> _orderFuture;
  RealtimeChannel? _channel;

  @override
  void initState() {
    super.initState();
    _orderFuture = _loadActiveOrder();
    _subscribe();
  }

  void _subscribe() {
    final user = Backend.isInitialized ? Backend.client.auth.currentUser : null;
    if (user == null) return;
    _channel = Backend.client
        .channel('home-active-order-${user.id}')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'orders',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'customer_id',
            value: user.id,
          ),
          callback: (_) {
            if (mounted) {
              setState(() {
                _orderFuture = _loadActiveOrder();
              });
            }
          },
        )
        .subscribe();
  }

  Future<Map<String, dynamic>?> _loadActiveOrder() async {
    if (!Backend.isInitialized) return null;
    final user = Backend.client.auth.currentUser;
    if (user == null) return null;

    final row = await Backend.client
        .from('orders')
        .select('id,order_number,status,created_at,businesses(name)')
        .eq('customer_id', user.id)
        .inFilter('status', _activeStatuses)
        .eq('fulfillment_type', 'delivery')
        .order('created_at', ascending: false)
        .limit(1)
        .maybeSingle();
    return row == null ? null : Map<String, dynamic>.from(row);
  }

  @override
  void dispose() {
    final channel = _channel;
    if (channel != null) Backend.client.removeChannel(channel);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!Backend.isInitialized || Backend.client.auth.currentUser == null) {
      return const SizedBox.shrink();
    }

    return FutureBuilder<Map<String, dynamic>?>(
      future: _orderFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting ||
            snapshot.hasError ||
            snapshot.data == null) {
          return const SizedBox.shrink();
        }

        final order = snapshot.data!;
        final business = order['businesses'];
        final businessName = business is Map
            ? business['name'] as String? ?? 'Tatlıcı'
            : 'Tatlıcı';
        final status = order['status'] as String? ?? 'accepted';
        final orderNumber = order['order_number'].toString();

        return Padding(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 8),
          child: Material(
            color: const Color(0xFF64263F),
            borderRadius: BorderRadius.circular(20),
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) =>
                      OrderDetailPage(orderId: order['id'] as String),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.delivery_dining_rounded,
                          color: Color(0xFFD9AD65),
                          size: 25,
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Text(
                            _headline(status),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        const Icon(
                          Icons.chevron_right_rounded,
                          color: Colors.white70,
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(
                      '$businessName · Sipariş #$orderNumber',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFFF7EAF1),
                        fontSize: 11,
                      ),
                    ),
                    const SizedBox(height: 13),
                    Row(
                      children: [
                        const _StatusDot(active: true),
                        _StatusLine(
                          active:
                              status == 'preparing' ||
                              status == 'out_for_delivery',
                        ),
                        _StatusDot(
                          active:
                              status == 'preparing' ||
                              status == 'out_for_delivery',
                        ),
                        _StatusLine(active: status == 'out_for_delivery'),
                        _StatusDot(active: status == 'out_for_delivery'),
                      ],
                    ),
                    const SizedBox(height: 7),
                    Row(
                      children: [
                        _StageLabel(
                          label: status == 'pending' ? 'Alındı' : 'Onaylandı',
                          active: true,
                        ),
                        _StageLabel(
                          label: 'Hazırlanıyor',
                          active:
                              status == 'preparing' ||
                              status == 'out_for_delivery',
                        ),
                        _StageLabel(
                          label: 'Yola çıktı',
                          active: status == 'out_for_delivery',
                        ),
                      ],
                    ),
                    const SizedBox(height: 11),
                    Text(
                      _statusText(status),
                      style: const TextStyle(
                        color: Color(0xFFD9AD65),
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  String _headline(String status) {
    switch (status) {
      case 'pending':
        return 'Onay bekliyor';
      case 'accepted':
        return 'Siparişin onaylandı!';
      case 'preparing':
        return 'Siparişin hazırlanıyor!';
      case 'out_for_delivery':
        return 'Siparişin yolda!';
      default:
        return 'Siparişin güncelleniyor!';
    }
  }

  String _statusText(String status) {
    switch (status) {
      case 'pending':
        return 'Siparişin işletmeye iletildi.';
      case 'accepted':
        return 'İşletme siparişini onayladı.';
      case 'preparing':
        return 'Lezzetin özenle hazırlanıyor.';
      case 'out_for_delivery':
        return 'Siparişin teslimat için yola çıktı.';
      default:
        return 'Sipariş durumun güncelleniyor.';
    }
  }
}

class _StatusDot extends StatelessWidget {
  const _StatusDot({required this.active});
  final bool active;

  @override
  Widget build(BuildContext context) => Container(
    width: 11,
    height: 11,
    decoration: BoxDecoration(
      color: active ? const Color(0xFFD9AD65) : Colors.white24,
      shape: BoxShape.circle,
    ),
  );
}

class _StatusLine extends StatelessWidget {
  const _StatusLine({required this.active});
  final bool active;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Container(
      height: 2,
      color: active ? const Color(0xFFD9AD65) : Colors.white24,
    ),
  );
}

class _StageLabel extends StatelessWidget {
  const _StageLabel({required this.label, required this.active});
  final String label;
  final bool active;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Text(
      label,
      textAlign: TextAlign.center,
      style: TextStyle(
        color: active ? Colors.white : Colors.white54,
        fontSize: 9,
        fontWeight: active ? FontWeight.w800 : FontWeight.w500,
      ),
    ),
  );
}
