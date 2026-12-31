import 'package:material_ui/material_ui.dart';

import '../../core/backend.dart';
import '../../core/delivery_availability.dart';
import '../auth/auth_page.dart';
import 'address_book_page.dart';

class DeliveryAddressBanner extends StatefulWidget {
  const DeliveryAddressBanner({super.key});

  @override
  State<DeliveryAddressBanner> createState() => _DeliveryAddressBannerState();
}

class _DeliveryAddressBannerState extends State<DeliveryAddressBanner> {
  late Future<Map<String, dynamic>?> _addressFuture;

  @override
  void initState() {
    super.initState();
    _addressFuture = DeliveryAvailability.defaultAddress();
    DeliveryAvailability.revision.addListener(_refresh);
  }

  @override
  void dispose() {
    DeliveryAvailability.revision.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() {
    if (mounted) {
      setState(() {
        _addressFuture = DeliveryAvailability.defaultAddress();
      });
    }
  }

  Future<void> _openAddressBook() async {
    if (!Backend.isInitialized) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Adresler şu anda yüklenemiyor.')),
      );
      return;
    }
    if (Backend.client.auth.currentUser == null) {
      await Navigator.of(context)
          .push<bool>(MaterialPageRoute(builder: (_) => const AuthPage()));
      if (!mounted || Backend.client.auth.currentUser == null) return;
      DeliveryAvailability.notifyAddressChanged();
    }
    await Navigator.of(context)
        .push<void>(MaterialPageRoute(builder: (_) => const AddressBookPage()));
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(18, 4, 18, 8),
    child: FutureBuilder<Map<String, dynamic>?>(
      future: _addressFuture,
      builder: (context, snapshot) {
        final address = snapshot.data;
        final loading = snapshot.connectionState == ConnectionState.waiting;
        final String title;
        final String subtitle;
        if (loading) {
          title = 'Adres yükleniyor…';
          subtitle = '';
        } else if (snapshot.hasError) {
          title = 'Teslimat adresi yüklenemedi';
          subtitle = 'Yeniden dene';
        } else if (address == null) {
          title = 'Teslimat adresini seç';
          subtitle = 'Yakınındaki işletmeleri gör.';
        } else if (address['latitude'] == null ||
            address['longitude'] == null ||
            (address['neighborhood'] as String? ?? '').trim().isEmpty) {
          title = 'Teslimat adresini tamamla';
          subtitle = 'Mahalleni ve haritadaki konumunu seç.';
        } else {
          title = address['label'] as String? ?? 'Teslimat adresim';
          subtitle =
              [address['neighborhood'], address['district'], address['city']]
                  .whereType<String>()
                  .where((part) => part.trim().isNotEmpty)
                  .join(', ');
        }
        final primary = Theme.of(context).colorScheme.primary;
        return Material(
          color: const Color(0xFFFFE8EF),
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            onTap: loading
                ? null
                : snapshot.hasError
                ? DeliveryAvailability.notifyAddressChanged
                : _openAddressBook,
            borderRadius: BorderRadius.circular(16),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  Icon(Icons.location_on_rounded, color: primary, size: 24),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: const TextStyle(
                            color: Color(0xFF40202D),
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                          ),
                        ),
                        if (subtitle.isNotEmpty) const SizedBox(height: 3),
                        if (subtitle.isNotEmpty)
                          Text(
                            subtitle,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Color(0xFF704D5F),
                              fontSize: 13,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    snapshot.hasError
                        ? Icons.refresh
                        : Icons.keyboard_arrow_down_rounded,
                    color: primary,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );
}
