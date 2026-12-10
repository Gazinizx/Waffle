import 'package:flutter_test/flutter_test.dart';
import 'package:wafflecim/core/delivery_availability.dart';

void main() {
  group('DeliveryAvailability.distanceKm', () {
    test('returns zero for identical delivery points', () {
      expect(
        DeliveryAvailability.distanceKm(
          latitudeA: 38.7312,
          longitudeA: 35.4787,
          latitudeB: 38.7312,
          longitudeB: 35.4787,
        ),
        closeTo(0, 0.0001),
      );
    });

    test('calculates the distance between two points on the equator', () {
      expect(
        DeliveryAvailability.distanceKm(
          latitudeA: 0,
          longitudeA: 0,
          latitudeB: 0,
          longitudeB: 1,
        ),
        closeTo(111.195, 0.2),
      );
    });

    test('treats nearby coordinates as a short delivery distance', () {
      final distance = DeliveryAvailability.distanceKm(
        latitudeA: 38.7312,
        longitudeA: 35.4787,
        latitudeB: 38.7412,
        longitudeB: 35.4787,
      );
      expect(distance, greaterThan(1));
      expect(distance, lessThan(2));
    });
  });
}
