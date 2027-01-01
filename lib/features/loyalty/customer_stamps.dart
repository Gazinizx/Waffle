import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/backend.dart';
import '../../core/money.dart';
import '../../core/presentation.dart';

typedef _Reward = ({String id, String name});

class _StampCard {
  _StampCard(Map<String, dynamic> row)
    : id = row['business_id'] as String,
      name = row['name'] as String,
      enabled = row['enabled'] as bool,
      goal = row['goal'] as int,
      progress = row['progress'] as int,
      reward = row['reward'] as String,
      minimum = row['minimum'] as num,
      rewards = [
        for (final item in row['rewards'] as List? ?? [])
          (id: item['id'] as String, name: item['reward'] as String),
      ];
  final String id, name, reward;
  final int progress, goal;
  final bool enabled;
  final num minimum;
  final List<_Reward> rewards;
  int get priority => rewards.isNotEmpty
      ? 0
      : progress > 0
      ? 1
      : 2;
}

Future<List<_StampCard>> _load(String? id) async {
  final rows = await Backend.client.rpc(
    'my_stamp_cards',
    params: {'p_business_id': id},
  ) as List;
  return rows.map((row) => _StampCard(row as Map<String, dynamic>)).toList()
    ..sort(
      (a, b) => a.priority == b.priority
          ? a.name.compareTo(b.name)
          : a.priority.compareTo(b.priority),
    );
}

/// Loaded independently so an unavailable rewards service never blocks the menu.
class StampShortcut extends StatefulWidget {
  const StampShortcut({super.key, required this.businessId});
  final String businessId;
  @override
  State<StampShortcut> createState() => _StampShortcutState();
}

class _StampShortcutState extends State<StampShortcut> {
  late Future<List<_StampCard>> _cards = _load(widget.businessId);
  @override
  void didUpdateWidget(StampShortcut oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.businessId != oldWidget.businessId) {
      _cards = _load(widget.businessId);
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<_StampCard>>(
    future: _cards,
    builder: (context, snapshot) {
      final card = snapshot.data?.firstOrNull;
      if (card == null || card.id != widget.businessId) {
        return const SizedBox.shrink();
      }
      return Card(
        margin: const EdgeInsets.only(top: 12),
        color: const Color(0xFFFFE8EF),
        child: ListTile(
          onTap: () async {
            await Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => CustomerStampsPage(businessId: card.id),
              ),
            );
            if (mounted) {
              setState(() {
                _cards = _load(widget.businessId);
              });
            }
          },
          leading: const Icon(Icons.loyalty_rounded, color: Color(0xFFAB204C)),
          title: const Text(
            'Sadakat kartım',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          subtitle: Text(
            card.rewards.isNotEmpty
                ? '${card.rewards.length} ödülün hazır'
                : '${card.progress} / ${card.goal} damga',
          ),
          trailing: const Icon(Icons.chevron_right_rounded),
        ),
      );
    },
  );
}

class CustomerStampsPage extends StatefulWidget {
  const CustomerStampsPage({super.key, this.businessId});
  final String? businessId;

  @override
  State<CustomerStampsPage> createState() => _CustomerStampsPageState();
}

class _CustomerStampsPageState extends State<CustomerStampsPage> {
  late Future<List<_StampCard>> _cards = _load(widget.businessId);

  Future<void> _refresh() async {
    setState(() {
      _cards = _load(widget.businessId);
    });
    await _cards.then<void>((_) {}, onError: (Object _) {});
  }

  Future<void> _showCode(_StampCard card, _Reward? reward) async {
    final used = await showDialog<bool>(
      context: context,
      builder: (_) => _CodeDialog(card: card, reward: reward),
    );
    if (!mounted) return;
    if (used == true) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            reward == null
                ? 'Damgan eklendi.'
                : 'Ödülün kullanıldı. Afiyet olsun!',
          ),
        ),
      );
    }
    await _refresh();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(
        widget.businessId == null ? 'Sadakat kartlarım' : 'Sadakat kartım',
      ),
      actions: [
        IconButton(
          onPressed: _refresh,
          tooltip: 'Kartları yenile',
          icon: const Icon(Icons.refresh_rounded),
        ),
      ],
    ),
    body: SafeArea(
      child: FutureBuilder<List<_StampCard>>(
        future: _cards,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final cards = snapshot.data;
          if (cards == null || cards.isEmpty) {
            return PageNotice(
              icon: Icons.loyalty_rounded,
              title: cards == null ? 'Kartlar yüklenemedi' : 'Henüz kart yok',
              body: cards == null ? 'Bağlantını kontrol edip yeniden dene.' : 'İşletmeler sadakat programını açtığında kartları burada görünecek.',
              action: OutlinedButton(
                onPressed: _refresh,
                child: const Text('Yenile'),
              ),
            );
          }
          return RefreshIndicator(
            onRefresh: _refresh,
            child: ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 30),
              itemCount: cards.length + 1,
              separatorBuilder: (_, _) => const SizedBox(height: 18),
              itemBuilder: (context, index) => Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 510),
                  child: index == 0
                      ? const Text(
                          'Her işletmenin kartı ayrı. Uygulamadan verdiğin uygun siparişler teslim edilince bir damga otomatik eklenir. Mağazada ise ödeme sırasında kodunu göster.',
                          style: TextStyle(
                            height: 1.5,
                            color: Color(0xFF72505D),
                          ),
                        )
                      : _Pass(card: cards[index - 1], showCode: _showCode),
                ),
              ),
            ),
          );
        },
      ),
    ),
  );
}

class _Pass extends StatelessWidget {
  const _Pass({required this.card, required this.showCode});
  final _StampCard card;
  final void Function(_StampCard, _Reward?) showCode;

  @override
  Widget build(BuildContext context) {
    final remaining = card.goal - card.progress;
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: const BorderSide(color: Color(0xFFF1D8DF)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DecoratedBox(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFF48172E), Color(0xFFA4204C)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.all(19),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.loyalty_rounded,
                        color: Color(0xFFFFD49C),
                        size: 21,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          card.enabled ? 'DAMGA KARTI' : 'ARA VERİLDİ',
                          style: const TextStyle(
                            fontSize: 11,
                            letterSpacing: 1.2,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFFFFE9CA),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '${card.progress} / ${card.goal}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    card.name,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 22,
                      height: 1.2,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    card.reward,
                    style: const TextStyle(
                      color: Color(0xFFFFE5EF),
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Semantics(
                    label:
                        '${card.goal} damgadan ${card.progress} tanesi toplandı',
                    child: Wrap(
                      spacing: 9,
                      runSpacing: 9,
                      children: List.generate(card.goal, (index) {
                        final stamped = index < card.progress;
                        return Container(
                          width: 39,
                          height: 39,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: stamped
                                  ? const Color(0xFFFFDBA4)
                                  : const Color(0x80FFFFFF),
                              width: 1.4,
                            ),
                            color: stamped
                                ? const Color(0xFFFFDBA4)
                                : const Color(0x1CFFFFFF),
                          ),
                          child: Icon(
                            stamped
                                ? Icons.favorite_rounded
                                : index == card.goal - 1
                                ? Icons.card_giftcard_rounded
                                : Icons.favorite_border_rounded,
                            size: 20,
                            color: stamped
                                ? const Color(0xFF8E1940)
                                : const Color(0xFFFDE2EC),
                          ),
                        );
                      }),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Ödüle $remaining damga kaldı',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 6),
                if (card.enabled) ...[
                  Text(
                    card.minimum > 0
                        ? 'En az ${formatLira(card.minimum)} tutarındaki her alışverişte bir damga.'
                        : 'Her alışverişte bir damga. Alt limit yok.',
                    style: const TextStyle(
                      color: Color(0xFF735261),
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: () => showCode(card, null),
                    icon: const Icon(Icons.pin_outlined),
                    label: const Text(
                      'Damga kodu göster',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ] else
                  const Text(
                    'İşletme yeni damga vermeye ara verdi. Damgaların ve kazandığın ödüller korunuyor.',
                  ),
                if (card.rewards.isNotEmpty) ...[
                  const Divider(height: 30),
                  Text(
                    'Hazır ödüllerin (${card.rewards.length})',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  for (final reward in card.rewards) ...[
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        const Icon(
                          Icons.card_giftcard_rounded,
                          color: Color(0xFFB62651),
                        ),
                        const SizedBox(width: 10),
                        Expanded(child: Text(reward.name)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton(
                      onPressed: () => showCode(card, reward),
                      child: const Text('Ödülü kullan'),
                    ),
                  ],
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CodeDialog extends StatefulWidget {
  const _CodeDialog({required this.card, required this.reward});
  final _StampCard card;
  final _Reward? reward;
  @override
  State<_CodeDialog> createState() => _CodeDialogState();
}

class _CodeDialogState extends State<_CodeDialog> {
  String? _code, _error;
  DateTime? _expires;
  Timer? _timer;
  bool _checking = false, _offline = false, _expired = false;

  @override
  void initState() {
    super.initState();
    _issue();
  }

  Future<void> _issue() async {
    _timer?.cancel();
    setState(() {
      _expired = false;
      _offline = false;
      _code = null;
      _error = null;
    });
    try {
      final result = await Backend.client
          .rpc(
            'issue_stamp_code',
            params: {
              'p_business_id': widget.card.id,
              'p_reward_id': widget.reward?.id,
            },
          )
          .timeout(const Duration(seconds: 12));
      final code = result['code'] as String;
      if (!RegExp(r'^\d{8}$').hasMatch(code)) throw const FormatException();
      final expiry = DateTime.parse(result['expires_at'] as String);
      if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
      setState(() {
        _code = code;
        _expires = expiry;
      });
      _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
        setState(() {});
        if (timer.tick % 5 == 0 || _remaining == 0) _check();
      });
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = error is PostgrestException && error.code == 'P0001'
              ? error.message
              : 'Kod alınamadı. Bağlantını kontrol edip tekrar dene.',
        );
      }
    }
  }

  int get _remaining =>
      (_expires!.difference(DateTime.now()).inMilliseconds / 1000).ceil().clamp(
        0,
        300,
      );

  Future<void> _check() async {
    if (_checking) return;
    _checking = true;
    try {
      final status = await Backend.client
          .rpc(
            'stamp_code_status',
            params: {'p_business_id': widget.card.id, 'p_code': _code},
          )
          .timeout(const Duration(seconds: 8));
      if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
      if (status == 'used') {
        _timer?.cancel();
        Navigator.pop(context, true);
      } else if (status == 'expired' || _remaining == 0) {
        _timer?.cancel();
        setState(() => _expired = true);
      } else {
        setState(() => _offline = false);
      }
    } catch (_) {
      if (!mounted) return;
      if (_remaining == 0) _timer?.cancel();
      setState(() {
        _offline = true;
        _expired = _remaining == 0;
      });
    } finally {
      _checking = false;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final code = _code;
    final seconds = code == null ? 0 : _remaining;
    final reward = widget.reward;
    return AlertDialog(
      scrollable: true,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      title: DialogHeading(
        reward == null ? Icons.loyalty_rounded : Icons.card_giftcard_rounded,
        Text(reward == null ? 'Damga kodun' : 'Ödül kodun'),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.card.name,
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          if (reward != null) Text(reward.name, textAlign: TextAlign.center),
          const SizedBox(height: 16),
          if (_error != null)
            Text(_error!)
          else if (_expired)
            const Text('Kodun süresi doldu veya kod yenilendi.')
          else if (code == null || seconds == 0)
            const Center(child: CircularProgressIndicator())
          else ...[
            Container(
              decoration: BoxDecoration(
                color: const Color(0xFFFFEBF1),
                borderRadius: BorderRadius.circular(18),
              ),
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '${code.substring(0, 4)} ${code.substring(4)}',
                      style: const TextStyle(
                        fontSize: 29,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 2,
                        color: Color(0xFF8D1B41),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  LinearProgressIndicator(
                    value: seconds / 300,
                    borderRadius: BorderRadius.circular(5),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, "0")} kaldı',
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Text(
              reward == null
                  ? 'Bu tek kullanımlık kodu yalnızca kasada, ödeme yaparken göster.'
                  : 'Bu tek kullanımlık kodu yalnızca ödülünü teslim alırken kasada göster.',
            ),
            if (_offline)
              const Text(
                'Bağlantı kesildi. Kod durumu tekrar kontrol edilecek.',
              ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Kapat'),
        ),
        if (_expired || _error != null)
          FilledButton(onPressed: _issue, child: const Text('Yeni kod al')),
      ],
    );
  }
}
