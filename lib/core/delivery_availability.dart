import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'backend.dart';

abstract final class DeliveryAvailability {
  static final ValueNotifier<int> revision = ValueNotifier<int>(0);

  static void notifyAddressChanged() {
    revision.value++;
  }

  static Future<Map<String, dynamic>?> defaultAddress() async {
    if (!Backend.isInitialized) return null;
    final user = Backend.client.auth.currentUser;
    if (user == null) return null;
    final row = await Backend.client
        .from('customer_addresses')
        .select('id,label,city,district,neighborhood,address_line,latitude,longitude,is_default')
        .eq('user_id', user.id)
        .eq('is_default', true)
        .maybeSingle();
    return row == null ? null : Map<String, dynamic>.from(row);
  }

  static Future<Set<String>> deliverableBusinessIdsForDefaultAddress() async {
    final address = await defaultAddress();
    if (address == null || address['latitude'] == null || address['longitude'] == null) {
      return <String>{};
    }
    return deliverableBusinessIdsForAddress(address['id'] as String);
  }

  static Future<Set<String>> deliverableBusinessIdsForAddress(String addressId) async {
    if (!Backend.isInitialized || Backend.client.auth.currentUser == null) {
      return <String>{};
    }
    final rows = await Backend.client.rpc(
      'get_deliverable_business_ids',
      params: {'p_address_id': addressId},
    ) as List<dynamic>;
    return rows.map((value) => value.toString()).toSet();
  }

  static double distanceKm({
    required double latitudeA,
    required double longitudeA,
    required double latitudeB,
    required double longitudeB,
  }) {
    const earthRadiusKm = 6371.0;
    final latDelta = _radians(latitudeB - latitudeA);
    final lonDelta = _radians(longitudeB - longitudeA);
    final a = (math.sin(latDelta / 2) * math.sin(latDelta / 2)) +
        math.cos(_radians(latitudeA)) *
            math.cos(_radians(latitudeB)) *
            math.sin(lonDelta / 2) *
            math.sin(lonDelta / 2);
    final bounded = a.clamp(0.0, 1.0);
    return 2 * earthRadiusKm * math.asin(math.sqrt(bounded));
  }

  static double _radians(double degrees) => degrees * 0.017453292519943295;
}
