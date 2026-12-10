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
    if (mounted) setState(() => _addressFuture = DeliveryAvailability.defaultAddress());
  }

  Future<void> _openAddressBook() async {
    if (Backend.client.auth.currentUser == null) {
      await Navigator.of(context).push<bool>(
        MaterialPageRoute(builder: (_) => const AuthPage()),
      );
      if (!mounted || Backend.client.auth.currentUser == null) return;
    }
    await Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => const AddressBookPage()),
    );
    if (!mounted) return;
    DeliveryAvailability.notifyAddressChanged();
    _refresh();
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(18, 4, 18, 8),
        child: FutureBuilder<Map<String, dynamic>?>(
          future: _addressFuture,
          builder: (context, snapshot) {
            final address = snapshot.data;
            final hasAddress = address != null;
            final title = snapshot.connectionState == ConnectionState.waiting
                ? 'Teslimat adresi yükleniyor'
                : hasAddress
                    ? (address['label'] as String? ?? 'Teslimat adresim')
                    : 'Teslimat adresini seç';
            final subtitle = hasAddress
                ? [
                    address['neighborhood'],
                    address['district'],
                    address['city'],
                  ].where((value) => value is String && value.trim().isNotEmpty).join(', ')
                : 'Sana hizmet veren işletmeleri görmek için adresini belirle.';
            return Material(
              color: const Color(0xFFFFEDE2),
              borderRadius: BorderRadius.circular(16),
              child: InkWell(
                onTap: snapshot.connectionState == ConnectionState.waiting
                    ? null
                    : _openAddressBook,
                borderRadius: BorderRadius.circular(16),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  child: Row(
                    children: [
                      const Icon(Icons.location_on_rounded,
                          color: Color(0xFFF05A5F), size: 24),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(title,
                                style: const TextStyle(
                                  color: Color(0xFF25213A),
                                  fontWeight: FontWeight.w900,
                                  fontSize: 12,
                                )),
                            const SizedBox(height: 3),
                            Text(subtitle,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Color(0xFF766F7E),
                                  fontSize: 11,
                                )),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Icon(Icons.keyboard_arrow_down_rounded,
                          color: Color(0xFFD94C68)),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      );
}
