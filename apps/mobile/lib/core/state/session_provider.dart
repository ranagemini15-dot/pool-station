import 'package:flutter_riverpod/flutter_riverpod.dart';

enum AppRole {
  user('USER', 'Karyawan'),
  driver('DRIVER', 'Supir'),
  security('SECURITY', 'Security Pool'),
  approver('APPROVER', 'Atasan / Approver'),
  adminGa('ADMIN_GA', 'Admin / GA');

  const AppRole(this.apiValue, this.displayName);

  final String apiValue;
  final String displayName;
}

class UserSession {
  const UserSession({
    required this.userId,
    required this.fullName,
    required this.role,
  });

  final String userId;
  final String fullName;
  final AppRole role;
}

const Map<AppRole, UserSession> kSeedSessions = {
  AppRole.user: UserSession(
    userId: '33333333-3333-3333-3333-333333333305',
    fullName: 'Siti Rahma',
    role: AppRole.user,
  ),
  AppRole.driver: UserSession(
    userId: '33333333-3333-3333-3333-333333333306',
    fullName: 'Asep Supriatna',
    role: AppRole.driver,
  ),
  AppRole.security: UserSession(
    userId: '33333333-3333-3333-3333-333333333304',
    fullName: 'Dadan Security',
    role: AppRole.security,
  ),
  AppRole.approver: UserSession(
    userId: '33333333-3333-3333-3333-333333333303',
    fullName: 'Dewi Kartika',
    role: AppRole.approver,
  ),
  AppRole.adminGa: UserSession(
    userId: '33333333-3333-3333-3333-333333333302',
    fullName: 'Budi Santoso',
    role: AppRole.adminGa,
  ),
};

class SessionNotifier extends Notifier<UserSession> {
  @override
  UserSession build() => kSeedSessions[AppRole.user]!;

  void switchRole(AppRole role) {
    state = kSeedSessions[role]!;
  }
}

final sessionProvider = NotifierProvider<SessionNotifier, UserSession>(
  SessionNotifier.new,
);
