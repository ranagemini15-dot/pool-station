import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/rbac_models.dart';

const String _kMobileSessionKey = 'pool_station_mobile_session_v1';
const String _kSecureAccessTokenKey = 'pool_station_secure_access_token_v1';
const String _kSecureRefreshTokenKey = 'pool_station_secure_refresh_token_v1';

const FlutterSecureStorage _kSecureStorage = FlutterSecureStorage();

enum AppRole {
  superAdmin('SUPER_ADMIN', 'Super Admin / IT'),
  adminGa('ADMIN_GA', 'Admin / GA'),
  approver('APPROVER', 'Atasan / Approver'),
  security('SECURITY', 'Security Pool'),
  driver('DRIVER', 'Supir'),
  user('USER', 'Karyawan');

  const AppRole(this.apiValue, this.displayName);

  final String apiValue;
  final String displayName;

  static AppRole? tryParse(String? raw) {
    final normalized = (raw ?? '').trim().toUpperCase();
    for (final role in AppRole.values) {
      if (role.apiValue == normalized) return role;
    }
    return null;
  }
}

/// Fallback kanonik selaras migrasi 000007 (RBAC) + 000009 (6 izin EAM & ERP Bridge).
const Map<AppRole, List<String>> kFallbackRolePermissions = {
  AppRole.superAdmin: ['*'],
  AppRole.adminGa: [
    'dashboard:view', 'board:view', 'board:kiosk', 'map:view',
    'booking:view', 'booking:create', 'booking:create_on_behalf',
    'booking:approve', 'booking:dispatch', 'booking:swap_vehicle',
    'booking:cancel', 'booking:override',
    'handover:view', 'handover:execute',
    'driver:view', 'driver:manage',
    'asset:view', 'asset:manage', 'opname:view', 'opname:execute', 'erp_sync:view',
    'fleet:view', 'fleet:manage', 'vendor:view', 'vendor:manage',
    'issue:view', 'issue:report', 'issue:manage',
    'maintenance:view', 'maintenance:manage',
    'incident:view', 'incident:report', 'incident:manage',
    'fuel:view', 'fuel:manage', 'expense:view', 'expense:manage', 'report:view',
    'master:view', 'master:manage',
    'users:view', 'users:manage', 'delegation:manage_self',
    'integration:view', 'webhook:view', 'custom_field:view',
    'audit:view', 'pii:view',
  ],
  AppRole.approver: [
    'dashboard:view', 'board:view', 'map:view',
    'booking:view', 'booking:create', 'booking:approve', 'booking:cancel',
    'driver:view', 'asset:view', 'opname:view', 'fleet:view', 'vendor:view',
    'issue:view', 'issue:report', 'maintenance:view',
    'incident:view', 'incident:report',
    'fuel:view', 'expense:view', 'report:view',
    'master:view', 'users:view', 'delegation:manage_self',
    'audit:view', 'pii:view',
  ],
  AppRole.security: [
    'dashboard:view', 'board:view', 'board:kiosk', 'map:view',
    'booking:view', 'handover:view', 'handover:execute',
    'asset:view', 'opname:view', 'opname:execute',
    'fleet:view', 'issue:view', 'issue:report', 'maintenance:view',
    'incident:view', 'incident:report', 'pii:view',
  ],
  AppRole.driver: [
    'dashboard:view', 'board:view', 'booking:view',
    'handover:view', 'handover:execute', 'driver:view',
    'issue:report', 'fuel:manage', 'expense:manage', 'incident:report',
  ],
  AppRole.user: [
    'dashboard:view', 'board:view',
    'booking:view', 'booking:create', 'booking:cancel',
    'issue:report', 'incident:report',
  ],
};

class UserSession {
  const UserSession({
    required this.userId,
    required this.fullName,
    required this.role,
    this.isAuthenticated = false,
    this.authHydrated = false,
    this.employeeId,
    this.email,
    this.department,
    this.accessToken,
    this.refreshToken,
    this.roles = const [],
    this.effectivePermissions,
    this.deniedPermissions = const [],
    this.permVersion = 1,
    this.scopes = const [],
    this.activeDelegationsCount = 0,
    this.authSource = 'fallback',
  });

  final String userId;
  final String fullName;
  final AppRole role;
  final bool isAuthenticated;
  final bool authHydrated;
  final String? employeeId;
  final String? email;
  final String? department;
  final String? accessToken;
  final String? refreshToken;
  final List<String> roles;
  final List<String>? effectivePermissions;
  final List<String> deniedPermissions;
  final int permVersion;
  final List<UserScopeModel> scopes;
  final int activeDelegationsCount;
  final String authSource;

  List<String> get activeRoles =>
      roles.isNotEmpty ? roles : <String>[role.apiValue];

  bool get isSyncedFromBackend => authSource == 'backend';

  bool get isSuperAdmin =>
      role == AppRole.superAdmin ||
      activeRoles.any((r) => r.toUpperCase() == 'SUPER_ADMIN');

  bool get isDriverOnly {
    final upper = activeRoles.map((r) => r.toUpperCase()).toSet();
    if (!upper.contains('DRIVER')) return false;
    return !upper.contains('SUPER_ADMIN') &&
        !upper.contains('ADMIN_GA') &&
        !upper.contains('APPROVER') &&
        !upper.contains('SECURITY');
  }

  bool hasPermission(String code) {
    if (isSuperAdmin) return true;
    final target = code.trim().toLowerCase();
    if (target.isEmpty) return true;

    for (final d in deniedPermissions) {
      if (d.trim().toLowerCase() == target) return false;
    }

    final list = effectivePermissions ??
        kFallbackRolePermissions[role] ??
        const <String>[];
    for (final p in list) {
      final pl = p.trim().toLowerCase();
      if (pl == '*' || pl == target) return true;
    }
    return false;
  }

  bool hasAnyPermission(List<String> codes) {
    if (codes.isEmpty) return true;
    for (final code in codes) {
      if (hasPermission(code)) return true;
    }
    return false;
  }

  UserSession copyWith({
    String? userId,
    String? fullName,
    AppRole? role,
    bool? isAuthenticated,
    bool? authHydrated,
    String? employeeId,
    String? email,
    String? department,
    String? accessToken,
    bool clearAccessToken = false,
    String? refreshToken,
    bool clearRefreshToken = false,
    List<String>? roles,
    List<String>? effectivePermissions,
    bool clearEffectivePermissions = false,
    List<String>? deniedPermissions,
    int? permVersion,
    List<UserScopeModel>? scopes,
    int? activeDelegationsCount,
    String? authSource,
  }) {
    return UserSession(
      userId: userId ?? this.userId,
      fullName: fullName ?? this.fullName,
      role: role ?? this.role,
      isAuthenticated: isAuthenticated ?? this.isAuthenticated,
      authHydrated: authHydrated ?? this.authHydrated,
      employeeId: employeeId ?? this.employeeId,
      email: email ?? this.email,
      department: department ?? this.department,
      accessToken: clearAccessToken ? null : (accessToken ?? this.accessToken),
      refreshToken:
          clearRefreshToken ? null : (refreshToken ?? this.refreshToken),
      roles: roles ?? this.roles,
      effectivePermissions: clearEffectivePermissions
          ? null
          : (effectivePermissions ?? this.effectivePermissions),
      deniedPermissions: deniedPermissions ?? this.deniedPermissions,
      permVersion: permVersion ?? this.permVersion,
      scopes: scopes ?? this.scopes,
      activeDelegationsCount:
          activeDelegationsCount ?? this.activeDelegationsCount,
      authSource: authSource ?? this.authSource,
    );
  }
}

const List<AppRole> _kRolePrecedence = [
  AppRole.superAdmin,
  AppRole.adminGa,
  AppRole.approver,
  AppRole.security,
  AppRole.driver,
];

AppRole resolvePrimaryAppRole(List<String> roles, String? fallbackRole) {
  final parsed = <AppRole>{};
  for (final raw in roles) {
    final r = AppRole.tryParse(raw);
    if (r != null) parsed.add(r);
  }
  final fb = AppRole.tryParse(fallbackRole);
  if (fb != null) parsed.add(fb);

  for (final preferred in _kRolePrecedence) {
    if (parsed.contains(preferred)) return preferred;
  }
  return AppRole.user;
}

class SessionNotifier extends Notifier<UserSession> {
  @override
  UserSession build() {
    Future.microtask(_restoreFromStorage);
    return const UserSession(
      userId: '',
      fullName: '',
      role: AppRole.user,
      isAuthenticated: false,
      authHydrated: false,
    );
  }

  Future<void> _writeSecureTokens({
    String? accessToken,
    String? refreshToken,
  }) async {
    try {
      if (accessToken == null || accessToken.trim().isEmpty) {
        await _kSecureStorage.delete(key: _kSecureAccessTokenKey);
      } else {
        await _kSecureStorage.write(
          key: _kSecureAccessTokenKey,
          value: accessToken.trim(),
        );
      }
      if (refreshToken == null || refreshToken.trim().isEmpty) {
        await _kSecureStorage.delete(key: _kSecureRefreshTokenKey);
      } else {
        await _kSecureStorage.write(
          key: _kSecureRefreshTokenKey,
          value: refreshToken.trim(),
        );
      }
    } catch (_) {
      // ignore secure storage errors on unsupported desktop test runners
    }
  }

  Future<void> _writeProfilePrefs({
    required SharedPreferences prefs,
    required String userId,
    required String? employeeId,
    required String fullName,
    required String? email,
    required String? department,
    required AppRole role,
    required List<String> roles,
    required List<String> permissions,
    required int permVersion,
  }) async {
    await prefs.setString(
      _kMobileSessionKey,
      jsonEncode(<String, dynamic>{
        'user_id': userId,
        'employee_id': employeeId,
        'full_name': fullName,
        'email': email,
        'department': department,
        'role': role.apiValue,
        'roles': roles,
        'permissions': permissions,
        'perm_version': permVersion,
      }),
    );
  }

  Future<void> _restoreFromStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_kMobileSessionKey);
      if (raw == null || raw.isEmpty) {
        state = state.copyWith(isAuthenticated: false, authHydrated: true);
        return;
      }
      final map = jsonDecode(raw) as Map<String, dynamic>;

      String token = '';
      String refreshToken = '';
      try {
        token = (await _kSecureStorage.read(key: _kSecureAccessTokenKey)) ?? '';
        refreshToken =
            (await _kSecureStorage.read(key: _kSecureRefreshTokenKey)) ?? '';
      } catch (_) {}

      // Migrasi otomatis token lama dari SharedPreferences ke SecureStorage (tanpa menyimpan plaintext lagi).
      final legacyAccess = (map['access_token'] as String?) ?? '';
      final legacyRefresh = (map['refresh_token'] as String?) ?? '';
      if (token.isEmpty && legacyAccess.isNotEmpty) {
        token = legacyAccess;
        refreshToken = legacyRefresh;
        await _writeSecureTokens(
          accessToken: token,
          refreshToken: refreshToken.isEmpty ? null : refreshToken,
        );
      }
      if (map.containsKey('access_token') || map.containsKey('refresh_token')) {
        map.remove('access_token');
        map.remove('refresh_token');
        await prefs.setString(_kMobileSessionKey, jsonEncode(map));
      }

      if (token.isEmpty) {
        state = state.copyWith(isAuthenticated: false, authHydrated: true);
        return;
      }
      final matchedRole =
          AppRole.tryParse(map['role'] as String?) ?? AppRole.user;
      state = UserSession(
        userId: (map['user_id'] as String?) ?? '',
        fullName: (map['full_name'] as String?) ?? '',
        employeeId: map['employee_id'] as String?,
        email: map['email'] as String?,
        department: map['department'] as String?,
        role: matchedRole,
        isAuthenticated: true,
        authHydrated: true,
        accessToken: token,
        refreshToken: refreshToken.isEmpty ? null : refreshToken,
        roles: ((map['roles'] as List<dynamic>?) ?? const [])
            .map((e) => e.toString())
            .toList(),
        effectivePermissions: (map['permissions'] as List<dynamic>?)
            ?.map((e) => e.toString())
            .toList(),
        permVersion: (map['perm_version'] as num?)?.toInt() ?? 1,
        authSource: 'backend',
      );
    } catch (_) {
      state = state.copyWith(isAuthenticated: false, authHydrated: true);
    }
  }

  Future<void> loginSuccess(AuthLoginResult res) async {
    final matchedRole = resolvePrimaryAppRole(res.roles, res.primaryRole);

    state = UserSession(
      userId: res.userId,
      fullName: res.fullName,
      employeeId: res.employeeId,
      email: res.email,
      department: res.department,
      role: matchedRole,
      isAuthenticated: true,
      authHydrated: true,
      accessToken: res.accessToken,
      refreshToken: res.refreshToken,
      roles: res.roles.isNotEmpty ? res.roles : <String>[matchedRole.apiValue],
      effectivePermissions: res.permissions,
      deniedPermissions: const [],
      permVersion: res.permVersion,
      scopes: res.scopes,
      authSource: 'backend',
    );

    await _writeSecureTokens(
      accessToken: res.accessToken,
      refreshToken: res.refreshToken,
    );
    try {
      final prefs = await SharedPreferences.getInstance();
      await _writeProfilePrefs(
        prefs: prefs,
        userId: res.userId,
        employeeId: res.employeeId,
        fullName: res.fullName,
        email: res.email,
        department: res.department,
        role: matchedRole,
        roles: state.roles,
        permissions: res.permissions,
        permVersion: res.permVersion,
      );
    } catch (_) {
      // ignore storage error
    }
  }

  Future<void> logout() async {
    await _writeSecureTokens(accessToken: null, refreshToken: null);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_kMobileSessionKey);
    } catch (_) {
      // ignore
    }
    state = const UserSession(
      userId: '',
      fullName: '',
      role: AppRole.user,
      isAuthenticated: false,
      authHydrated: true,
    );
  }

  void applyAuthMe(AuthMeModel me) {
    if (me.userId.isNotEmpty && me.userId != state.userId) return;

    final matchedRole = resolvePrimaryAppRole(me.roles, me.primaryRole);
    state = state.copyWith(
      fullName: me.fullName.isNotEmpty ? me.fullName : state.fullName,
      email: me.email.isNotEmpty ? me.email : state.email,
      role: matchedRole,
      roles: me.roles.isNotEmpty ? me.roles : <String>[matchedRole.apiValue],
      effectivePermissions: me.permissions,
      deniedPermissions: me.deniedPermissions,
      permVersion: me.permVersion,
      scopes: me.scopes,
      activeDelegationsCount: me.activeDelegationsCount,
      authSource: 'backend',
    );
  }

  void markFallback() {
    state = state.copyWith(
      clearEffectivePermissions: true,
      deniedPermissions: const [],
      scopes: const [],
      activeDelegationsCount: 0,
      authSource: 'fallback',
    );
  }

  void setAccessToken(String? token) {
    final clean = token?.trim();
    if (clean == null || clean.isEmpty) {
      state = state.copyWith(clearAccessToken: true);
      _writeSecureTokens(accessToken: null, refreshToken: state.refreshToken);
    } else {
      state = state.copyWith(accessToken: clean);
      _writeSecureTokens(accessToken: clean, refreshToken: state.refreshToken);
    }
  }

  Future<void> updateTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    state = state.copyWith(
      accessToken: accessToken,
      refreshToken: refreshToken,
    );
    await _writeSecureTokens(
      accessToken: accessToken,
      refreshToken: refreshToken,
    );
    try {
      final prefs = await SharedPreferences.getInstance();
      await _writeProfilePrefs(
        prefs: prefs,
        userId: state.userId,
        employeeId: state.employeeId,
        fullName: state.fullName,
        email: state.email,
        department: state.department,
        role: state.role,
        roles: state.roles,
        permissions: state.effectivePermissions ?? const <String>[],
        permVersion: state.permVersion,
      );
    } catch (_) {
      // ignore storage errors
    }
  }
}

final sessionProvider = NotifierProvider<SessionNotifier, UserSession>(
  SessionNotifier.new,
);

final canPermissionProvider = Provider.family<bool, String>((ref, code) {
  return ref.watch(sessionProvider).hasPermission(code);
});
