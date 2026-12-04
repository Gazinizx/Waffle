import 'backend.dart';

enum AppRole {
  customer,
  platformAdmin,
  businessOwner,
  staff,
  pendingBusiness,
  suspendedBusiness,
}

class UserAccess {
  const UserAccess({
    required this.role,
    this.businessId,
    this.businessName,
  });

  const UserAccess.customer()
      : role = AppRole.customer,
        businessId = null,
        businessName = null;

  final AppRole role;
  final String? businessId;
  final String? businessName;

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

    final activeOwner = firstWithStatus(ownedBusinesses, 'active');
    if (activeOwner != null) {
      return businessAccess(activeOwner, AppRole.businessOwner);
    }

    final activeStaff = firstWithStatus(memberBusinesses, 'active');
    if (activeStaff != null) {
      return businessAccess(activeStaff, AppRole.staff);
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

    return UserAccess.fromRecords(
      isPlatformAdmin: false,
      ownedBusinesses: ownedRows
          .map((row) => Map<String, dynamic>.from(row))
          .toList(),
      memberBusinesses: memberBusinesses,
      pendingApplications: pendingApplications
          .map((row) => Map<String, dynamic>.from(row))
          .toList(),
    );
  }
}
