import 'package:material_ui/material_ui.dart';

import '../../core/backend.dart';

class FavoriteButton extends StatefulWidget {
  const FavoriteButton({required this.productId, super.key});
  final String productId;

  @override
  State<FavoriteButton> createState() => _FavoriteButtonState();
}

class _FavoriteButtonState extends State<FavoriteButton> {
  bool _isFavorite = false;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final user = Backend.isInitialized ? Backend.client.auth.currentUser : null;
    if (user == null) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    try {
      final row = await Backend.client
          .from('customer_favorites')
          .select('product_id')
          .eq('user_id', user.id)
          .eq('product_id', widget.productId)
          .maybeSingle();
      if (mounted) {
        setState(() {
          _isFavorite = row != null;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _toggle() async {
    final user = Backend.isInitialized ? Backend.client.auth.currentUser : null;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Favorilere eklemek için giriş yapmalısın.'),
        ),
      );
      return;
    }
    final next = !_isFavorite;
    setState(() => _loading = true);
    try {
      if (next) {
        await Backend.client.from('customer_favorites').insert({
          'user_id': user.id,
          'product_id': widget.productId,
        });
      } else {
        await Backend.client
            .from('customer_favorites')
            .delete()
            .eq('user_id', user.id)
            .eq('product_id', widget.productId);
      }
      if (mounted) {
        setState(() {
          _isFavorite = next;
          _loading = false;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() => _loading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Favori güncellenemedi. Lütfen tekrar dene.'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: _isFavorite ? 'Favorilerden çıkar' : 'Favorilere ekle',
    visualDensity: VisualDensity.compact,
    onPressed: _loading ? null : _toggle,
    icon: _loading
        ? const SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : Icon(
            _isFavorite
                ? Icons.favorite_rounded
                : Icons.favorite_border_rounded,
            color: const Color(0xFFB62651),
          ),
  );
}
