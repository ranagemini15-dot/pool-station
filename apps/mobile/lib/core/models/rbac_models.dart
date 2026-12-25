class UserScopeModel {
  const UserScopeModel({
    required this.id,
    required this.roleCode,
    required this.scopeType,
    required this.isActive,
    this.poolId,
    this.departmentCode,
    this.ownershipType,
  });

  final String id;
  final String roleCode;
  final String scopeType;
  final bool isActive;
  final String? poolId;
  final String? departmentCode;
  final String? ownershipType;

  factory UserScopeModel.fromJson(Map<String, dynamic> json) => UserScopeModel(
        id: (json['id'] as String?) ?? '',
        roleCode: (json['role_code'] as String?) ?? '',
        scopeType: (json['scope_type'] as String?) ?? 'POOL',
        isActive: (json['is_active'] as bool?) ?? true,
        poolId: json['pool_id'] as String?,
        departmentCode: json['department_code'] as String?,
        ownershipType: json['ownership_type'] as String?,
      );
}

class AuthMeModel {
  const AuthMeModel({
    required this.userId,
    required this.fullName,
    required this.email,
    required this.primaryRole,
    required this.roles,
    required this.permissions,
    required this.deniedPermissions,
    required this.permVersion,
    required this.scopes,
    required this.activeDelegationsCount,
    required this.menus,
  });

  final String userId;
  final String fullName;
  final String email;
  final String primaryRole;
  final List<String> roles;
  final List<String> permissions;
  final List<String> deniedPermissions;
  final int permVersion;
  final List<UserScopeModel> scopes;
  final int activeDelegationsCount;
  final List<String> menus;

  factory AuthMeModel.fromJson(Map<String, dynamic> json) {
    final userObj = (json['user'] as Map<String, dynamic>?) ?? const {};
    final rawRoles = (json['roles'] as List<dynamic>?) ?? const [];
    final rawPerms = (json['permissions'] as List<dynamic>?) ?? const [];
    final rawDenied = (json['denied_permissions'] as List<dynamic>?) ?? const [];
    final rawScopes = (json['scopes'] as List<dynamic>?) ?? const [];
    final rawDelegations =
        (json['active_delegations'] as List<dynamic>?) ?? const [];
    final rawMenus = (json['menus'] as List<dynamic>?) ?? const [];

    return AuthMeModel(
      userId: (userObj['id'] as String?) ?? '',
      fullName: (userObj['full_name'] as String?) ?? '',
      email: (userObj['email'] as String?) ?? '',
      primaryRole: (userObj['role'] as String?) ?? '',
      roles: rawRoles
          .map((e) => e.toString().trim().toUpperCase())
          .where((e) => e.isNotEmpty)
          .toList(),
      permissions: rawPerms
          .map((e) => e.toString().trim().toLowerCase())
          .where((e) => e.isNotEmpty)
          .toList(),
      deniedPermissions: rawDenied
          .map((e) => e.toString().trim().toLowerCase())
          .where((e) => e.isNotEmpty)
          .toList(),
      permVersion: (json['perm_version'] as num?)?.toInt() ?? 1,
      scopes: rawScopes
          .whereType<Map<String, dynamic>>()
          .map(UserScopeModel.fromJson)
          .toList(),
      activeDelegationsCount: rawDelegations.length,
      menus: rawMenus.map((e) => e.toString()).toList(),
    );
  }
}

class AuthLoginResult {
  const AuthLoginResult({
    required this.accessToken,
    required this.refreshToken,
    required this.permVersion,
    required this.userId,
    required this.employeeId,
    required this.fullName,
    required this.email,
    required this.primaryRole,
    required this.roles,
    required this.permissions,
    required this.scopes,
    this.department,
  });

  final String accessToken;
  final String refreshToken;
  final int permVersion;
  final String userId;
  final String employeeId;
  final String fullName;
  final String email;
  final String? department;
  final String primaryRole;
  final List<String> roles;
  final List<String> permissions;
  final List<UserScopeModel> scopes;

  factory AuthLoginResult.fromJson(Map<String, dynamic> json) {
    final userObj = (json['user'] as Map<String, dynamic>?) ?? const {};
    final rawRoles = (json['roles'] as List<dynamic>?) ?? const [];
    final rawPerms = (json['permissions'] as List<dynamic>?) ?? const [];
    final rawScopes = (json['scopes'] as List<dynamic>?) ?? const [];
    return AuthLoginResult(
      accessToken: (json['access_token'] as String?) ?? '',
      refreshToken: (json['refresh_token'] as String?) ?? '',
      permVersion: (json['perm_version'] as num?)?.toInt() ?? 1,
      userId: (userObj['id'] as String?) ?? '',
      employeeId: (userObj['employee_id'] as String?) ?? '',
      fullName: (userObj['full_name'] as String?) ?? '',
      email: (userObj['email'] as String?) ?? '',
      department: userObj['department'] as String?,
      primaryRole: (userObj['role'] as String?) ?? 'USER',
      roles: rawRoles
          .map((e) => e.toString().trim().toUpperCase())
          .where((e) => e.isNotEmpty)
          .toList(),
      permissions: rawPerms
          .map((e) => e.toString().trim().toLowerCase())
          .where((e) => e.isNotEmpty)
          .toList(),
      scopes: rawScopes
          .whereType<Map<String, dynamic>>()
          .map(UserScopeModel.fromJson)
          .toList(),
    );
  }
}
