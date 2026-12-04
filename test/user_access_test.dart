import 'package:flutter_test/flutter_test.dart';
import 'package:wafflecim/core/user_access.dart';

void main() {
  group('UserAccess.fromRecords', () {
    test('platform admin takes precedence over other memberships', () {
      final access = UserAccess.fromRecords(
        isPlatformAdmin: true,
        ownedBusinesses: [
          {'id': 'business-1', 'name': 'Wafflecım', 'status': 'active'},
        ],
        memberBusinesses: const [],
        pendingApplications: const [],
      );

      expect(access.role, AppRole.platformAdmin);
      expect(access.businessId, isNull);
    });

    test('active owner is routed to the owner workspace', () {
      final access = UserAccess.fromRecords(
        isPlatformAdmin: false,
        ownedBusinesses: [
          {'id': 'business-1', 'name': 'Wafflecım', 'status': 'active'},
        ],
        memberBusinesses: const [],
        pendingApplications: const [],
      );

      expect(access.role, AppRole.businessOwner);
      expect(access.businessId, 'business-1');
      expect(access.businessName, 'Wafflecım');
    });

    test('all active businesses are retained for multi-business owners', () {
      final access = UserAccess.fromRecords(
        isPlatformAdmin: false,
        ownedBusinesses: [
          {'id': 'business-1', 'name': 'Wafflecım A', 'status': 'active'},
          {'id': 'business-2', 'name': 'Wafflecım B', 'status': 'active'},
        ],
        memberBusinesses: const [],
        pendingApplications: const [],
      );

      expect(access.role, AppRole.businessOwner);
      expect(access.businesses.map((business) => business.id),
          ['business-1', 'business-2']);
    });

    test('active staff is routed to the staff workspace', () {
      final access = UserAccess.fromRecords(
        isPlatformAdmin: false,
        ownedBusinesses: const [],
        memberBusinesses: [
          {'id': 'business-2', 'name': 'Waffle Noktası', 'status': 'active'},
        ],
        pendingApplications: const [],
      );

      expect(access.role, AppRole.staff);
      expect(access.businessId, 'business-2');
    });

    test('pending application does not become an active business', () {
      final access = UserAccess.fromRecords(
        isPlatformAdmin: false,
        ownedBusinesses: const [],
        memberBusinesses: const [],
        pendingApplications: [
          {'business_name': 'Wafflecım', 'status': 'pending'},
        ],
      );

      expect(access.role, AppRole.pendingBusiness);
      expect(access.businessName, 'Wafflecım');
      expect(access.businessId, isNull);
    });

    test('unassigned account stays in customer experience', () {
      final access = UserAccess.fromRecords(
        isPlatformAdmin: false,
        ownedBusinesses: const [],
        memberBusinesses: const [],
        pendingApplications: const [],
      );

      expect(access.role, AppRole.customer);
    });
  });
}
