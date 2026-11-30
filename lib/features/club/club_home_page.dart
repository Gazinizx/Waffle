import 'package:material_ui/material_ui.dart';

import '../../core/backend.dart';
import '../auth/auth_page.dart';

class ClubHomePage extends StatefulWidget {
  const ClubHomePage({super.key});

  @override
  State<ClubHomePage> createState() => _ClubHomePageState();
}

class _ClubHomePageState extends State<ClubHomePage> {
  late Future<List<_Wallet>> _walletsFuture;

  @override
  void initState() {
    super.initState();
    _walletsFuture = _loadWallets();
  }

  Future<List<_Wallet>> _loadWallets() async {
    final user = Backend.client.auth.currentUser;
    if (user == null) return [];
    final rows = await Backend.client
        .from('loyalty_wallets')
        .select('id,business_id,points_balance,updated_at,businesses(name)')
        .eq('customer_id', user.id)
        .order('updated_at', ascending: false);
    return rows.map((raw) {
      final row = Map<String, dynamic>.from(raw);
      final business = row['businesses'];
      final name = business is Map
          ? business['name'] as String? ?? 'Waffle işletmesi'
          : 'Waffle işletmesi';
      return _Wallet(
        id: row['id'] as String,
        businessId: row['business_id'] as String,
        businessName: name,
        points: row['points_balance'] as int,
      );
    }).toList();
  }

  Future<void> _openLogin() async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const AuthPage()),
    );
    if (mounted) setState(() => _walletsFuture = _loadWallets());
  }

  @override
  Widget build(BuildContext context) {
    if (Backend.client.auth.currentUser == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.stars_rounded,
                      size: 58, color: Color(0xFFD58A3A)),
                  const SizedBox(height: 12),
                  const Text(
                    'Wafflecım Club',
                    style: TextStyle(
                        color: Color(0xFF4A2B20),
                        fontSize: 22,
                        fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Tamamlanan siparişlerinden puan kazanmak için hesabına giriş yap.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Color(0xFF8D7667), height: 1.4),
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: _openLogin,
                    child: const Text('Giriş yap'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return FutureBuilder<List<_Wallet>>(
      future: _walletsFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(
            child: TextButton(
              onPressed: () => setState(() => _walletsFuture = _loadWallets()),
              child: const Text('Puanların yüklenemedi · Yeniden dene'),
            ),
          );
        }

        final wallets = snapshot.data ?? const <_Wallet>[];
        final totalPoints =
            wallets.fold<int>(0, (total, wallet) => total + wallet.points);

        return RefreshIndicator(
          onRefresh: () async {
            setState(() => _walletsFuture = _loadWallets());
            await _walletsFuture;
          },
          child: ListView(
            padding: const EdgeInsets.all(18),
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: const Color(0xFF4A2B20),
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Wafflecım Club',
                        style: TextStyle(
                            color: Color(0xFFFFE8C8),
                            fontWeight: FontWeight.w700)),
                    const SizedBox(height: 8),
                    Text(totalPoints.toString(),
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 34,
                            fontWeight: FontWeight.w900)),
                    const Text('Toplam puanın',
                        style: TextStyle(color: Color(0xFFF4DDC7))),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              const Text('İşletme puanların',
                  style: TextStyle(
                      color: Color(0xFF4A2B20),
                      fontSize: 18,
                      fontWeight: FontWeight.w900)),
              const SizedBox(height: 5),
              const Text(
                'Her işletmenin puanı ayrı tutulur; başka işletmede kullanılamaz.',
                style: TextStyle(color: Color(0xFF8D7667), fontSize: 12),
              ),
              const SizedBox(height: 10),
              if (wallets.isEmpty)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(18),
                    child: Text(
                      'Henüz puanın yok. Siparişin tamamlandığında ilgili işletmenin puanları burada görünür.',
                      style: TextStyle(color: Color(0xFF8D7667), height: 1.4),
                    ),
                  ),
                )
              else
                ...wallets.map((wallet) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Card(
                        child: ListTile(
                          leading: const CircleAvatar(
                            backgroundColor: Color(0xFFFFE8C8),
                            child: Icon(Icons.storefront_outlined,
                                color: Color(0xFF80502F)),
                          ),
                          title: Text(wallet.businessName,
                              style: const TextStyle(
                                  color: Color(0xFF4A2B20),
                                  fontWeight: FontWeight.w800)),
                          subtitle: const Text('Bu işletmede biriken puanın'),
                          trailing: Text(
                            wallet.points.toString(),
                            style: const TextStyle(
                                color: Color(0xFF9A5C2D),
                                fontSize: 20,
                                fontWeight: FontWeight.w900),
                          ),
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => _WalletDetailPage(wallet: wallet),
                            ),
                          ),
                        ),
                      ),
                    )),
            ],
          ),
        );
      },
    );
  }
}

class _Wallet {
  const _Wallet({
    required this.id,
    required this.businessId,
    required this.businessName,
    required this.points,
  });
  final String id;
  final String businessId;
  final String businessName;
  final int points;
}

class _WalletDetailPage extends StatefulWidget {
  const _WalletDetailPage({required this.wallet});
  final _Wallet wallet;

  @override
  State<_WalletDetailPage> createState() => _WalletDetailPageState();
}

class _WalletDetailPageState extends State<_WalletDetailPage> {
  late Future<List<Map<String, dynamic>>> _transactionsFuture;

  @override
  void initState() {
    super.initState();
    _transactionsFuture = _loadTransactions();
  }

  Future<List<Map<String, dynamic>>> _loadTransactions() async {
    final rows = await Backend.client
        .from('loyalty_transactions')
        .select('id,transaction_type,points_delta,note,created_at')
        .eq('wallet_id', widget.wallet.id)
        .order('created_at', ascending: false)
        .limit(50);
    return rows.map((row) => Map<String, dynamic>.from(row)).toList();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(widget.wallet.businessName)),
        body: FutureBuilder<List<Map<String, dynamic>>>(
          future: _transactionsFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return Center(
                child: TextButton(
                  onPressed: () =>
                      setState(() => _transactionsFuture = _loadTransactions()),
                  child: const Text('Hareketler yüklenemedi · Yeniden dene'),
                ),
              );
            }

            final transactions =
                snapshot.data ?? const <Map<String, dynamic>>[];
            return ListView(
              padding: const EdgeInsets.all(18),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      children: [
                        const Text('Kullanılabilir puanın',
                            style: TextStyle(color: Color(0xFF8D7667))),
                        const SizedBox(height: 6),
                        Text(
                          widget.wallet.points.toString(),
                          style: const TextStyle(
                              color: Color(0xFF4A2B20),
                              fontSize: 34,
                              fontWeight: FontWeight.w900),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                const Text('Puan hareketleri',
                    style: TextStyle(
                        color: Color(0xFF4A2B20),
                        fontWeight: FontWeight.w900,
                        fontSize: 17)),
                const SizedBox(height: 8),
                if (transactions.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: Text('Henüz puan hareketi bulunmuyor.'),
                    ),
                  )
                else
                  ...transactions.map((transaction) {
                    final points = transaction['points_delta'] as int;
                    final earned = points >= 0;
                    final label = transaction['note'] as String? ??
                        (earned ? 'Puan kazanımı' : 'Puan kullanımı');
                    final pointsText = points.toString();
                    final pointsDisplay =
                        points > 0 ? '+$pointsText' : pointsText;
                    final dateText =
                        _formatClubDate(transaction['created_at'] as String);
                    return Card(
                      child: ListTile(
                        leading: Icon(
                          earned
                              ? Icons.add_circle_outline
                              : Icons.remove_circle_outline,
                          color: earned
                              ? const Color(0xFF4C956C)
                              : const Color(0xFF9A5C2D),
                        ),
                        title: Text(label,
                            style: const TextStyle(
                                color: Color(0xFF4A2B20),
                                fontWeight: FontWeight.w700)),
                        subtitle: Text(dateText,
                            style: const TextStyle(
                                color: Color(0xFF8D7667), fontSize: 11)),
                        trailing: Text(
                          pointsDisplay,
                          style: const TextStyle(
                              color: Color(0xFF80502F),
                              fontWeight: FontWeight.w900,
                              fontSize: 16),
                        ),
                      ),
                    );
                  }),
              ],
            );
          },
        ),
      );
}

String _formatClubDate(String raw) {
  final date = DateTime.tryParse(raw)?.toLocal();
  if (date == null) return '';
  final day = date.day.toString().padLeft(2, '0');
  final month = date.month.toString().padLeft(2, '0');
  final year = date.year.toString();
  return '$day.$month.$year';
}
