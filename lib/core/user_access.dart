import 'backend.dart';

enum AppRole {
  customer,
  platformAdmin,
  businessOwner,
  staff,
  pendingBusiness,
  suspendedBusiness,
}

class UserBusiness {
  const UserBusiness({required this.id, required this.name});

  final String id;
  final String name;
}

class UserAccess {
  const UserAccess({
    required this.role,
    this.businessId,
    this.businessName,
    this.businesses = const [],
    this.needsBusinessApplication = false,
  });

  const UserAccess.customer()
      : role = AppRole.customer,
        businessId = null,
        businessName = null,
        businesses = const [],
        needsBusinessApplication = false;

  final AppRole role;
  final String? businessId;
  final String? businessName;
  final List<UserBusiness> businesses;
  final bool needsBusinessApplication;

  static UserAccess fromRecords({
    required bool isPlatformAdmin,
    required List<Map<String, dynamic>> ownedBusinesses,
    required List<Map<String, dynamic>> memberBusinesses,
    required List<Map<String, dynamic>> pendingApplications,
  }) {
    if (isPlatformAdmin) {
      return const UserAccess(role: AppRole.platformAdmin);
    }

    Map<String, dynamic>? firstWithStatus(
      List<Map<String, dynamic>> rows,
      String status,
    ) {
      for (final row in rows) {
        if (row['status'] == status) return row;
      }
      return null;
    }

    UserAccess businessAccess(
      Map<String, dynamic> row,
      AppRole role,
    ) {
      return UserAccess(
        role: role,
        businessId: row['id'] as String?,
        businessName: row['name'] as String?,
      );
    }

    final activeOwners = ownedBusinesses
        .where((row) => row['status'] == 'active')
        .map((row) => UserBusiness(
              id: row['id'] as String,
              name: row['name'] as String,
            ))
        .toList();
    if (activeOwners.isNotEmpty) {
      return UserAccess(
        role: AppRole.businessOwner,
        businessId: activeOwners.first.id,
        businessName: activeOwners.first.name,
        businesses: activeOwners,
      );
    }

    final activeStaff = memberBusinesses
        .where((row) => row['status'] == 'active')
        .map((row) => UserBusiness(
              id: row['id'] as String,
              name: row['name'] as String,
            ))
        .toList();
    if (activeStaff.isNotEmpty) {
      return UserAccess(
        role: AppRole.staff,
        businessId: activeStaff.first.id,
        businessName: activeStaff.first.name,
        businesses: activeStaff,
      );
    }

    final pendingOwner = firstWithStatus(ownedBusinesses, 'pending');
    if (pendingOwner != null) {
      return businessAccess(pendingOwner, AppRole.pendingBusiness);
    }

    if (pendingApplications.isNotEmpty) {
      return UserAccess(
        role: AppRole.pendingBusiness,
        businessName: pendingApplications.first['business_name'] as String?,
      );
    }

    final suspendedOwner = firstWithStatus(ownedBusinesses, 'suspended');
    if (suspendedOwner != null) {
      return businessAccess(suspendedOwner, AppRole.suspendedBusiness);
    }

    final suspendedStaff = firstWithStatus(memberBusinesses, 'suspended');
    if (suspendedStaff != null) {
      return businessAccess(suspendedStaff, AppRole.suspendedBusiness);
    }

    return const UserAccess.customer();
  }

  static Future<UserAccess> resolve() async {
    if (!Backend.isInitialized) return const UserAccess.customer();

    final client = Backend.client;
    final user = client.auth.currentUser;
    if (user == null) return const UserAccess.customer();

    final adminRow = await client
        .from('platform_admins')
        .select('user_id')
        .eq('user_id', user.id)
        .maybeSingle();
    if (adminRow != null) {
      return const UserAccess(role: AppRole.platformAdmin);
    }

    final ownedRows = await client
        .from('businesses')
        .select('id,name,status')
        .eq('owner_id', user.id)
        .order('created_at');

    final memberRows = await client
        .from('business_members')
        .select('business_id')
        .eq('user_id', user.id)
        .eq('role', 'staff');

    final memberIds = memberRows
        .map((row) => row['business_id'] as String)
        .toSet()
        .toList();

    final memberBusinesses = memberIds.isEmpty
        ? <Map<String, dynamic>>[]
        : (await client
                .from('businesses')
                .select('id,name,status')
                .inFilter('id', memberIds))
            .map((row) => Map<String, dynamic>.from(row))
            .toList();

    final pendingApplications = await client
        .from('business_applications')
        .select('business_name,status')
        .eq('applicant_id', user.id)
        .eq('status', 'pending')
        .order('created_at', ascending: false)
        .limit(1);

    final access = UserAccess.fromRecords(
      isPlatformAdmin: false,
      ownedBusinesses: ownedRows
          .map((row) => Map<String, dynamic>.from(row))
          .toList(),
      memberBusinesses: memberBusinesses,
      pendingApplications: pendingApplications
          .map((row) => Map<String, dynamic>.from(row))
          .toList(),
    );

    // This metadata only chooses the next onboarding screen. It never grants access;
    // business tools still require an approved businesses/business_members record.
    if (access.role == AppRole.customer &&
        user.userMetadata?['account_type'] == 'business') {
      return const UserAccess(
        role: AppRole.pendingBusiness,
        needsBusinessApplication: true,
      );
    }
    return access;
  }
}
