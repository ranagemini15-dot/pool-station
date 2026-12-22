import 'package:material_ui/material_ui.dart';

/// Centralized Design Tokens for Pool Station Mobile.
/// Hex colors MUST ONLY live here; feature screens consume semantic tokens.
class AppTokens {
  const AppTokens._();

  // Brand & Neutrals
  static const Color primary = Color(0xFF1D4ED8);
  static const Color primarySoft = Color(0xFFEFF6FF);
  static const Color background = Color(0xFFF8FAFC);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color border = Color(0xFFE2E8F0);
  static const Color textPrimary = Color(0xFF0F172A);
  static const Color textSecondary = Color(0xFF64748B);

  // Semantic Status Colors (consistent with Web & PRD)
  static const Color available = Color(0xFF10B981);
  static const Color availableSoft = Color(0xFFECFDF5);

  static const Color dueSoon = Color(0xFFF59E0B);
  static const Color dueSoonSoft = Color(0xFFFFFBEB);

  static const Color booked = Color(0xFF3B82F6);
  static const Color bookedSoft = Color(0xFFEFF6FF);

  static const Color maintenance = Color(0xFFF97316);
  static const Color maintenanceSoft = Color(0xFFFFF7ED);

  static const Color overdue = Color(0xFFEF4444);
  static const Color overdueSoft = Color(0xFFFEF2F2);

  static const Color outOfService = Color(0xFF64748B);
  static const Color outOfServiceSoft = Color(0xFFF1F5F9);

  // Spacing Scale (4px)
  static const double s1 = 4;
  static const double s2 = 8;
  static const double s3 = 12;
  static const double s4 = 16;
  static const double s5 = 20;
  static const double s6 = 24;

  // Radius
  static const double rSm = 8;
  static const double rMd = 12;
  static const double rLg = 16;
}

class StatusVisual {
  const StatusVisual({
    required this.label,
    required this.foreground,
    required this.background,
  });

  final String label;
  final Color foreground;
  final Color background;
}

StatusVisual statusVisualFor(String status) {
  switch (status.toUpperCase()) {
    case 'AVAILABLE':
      return const StatusVisual(
        label: 'Tersedia',
        foreground: AppTokens.available,
        background: AppTokens.availableSoft,
      );
    case 'DUE_SOON':
      return const StatusVisual(
        label: 'Segera Servis',
        foreground: AppTokens.dueSoon,
        background: AppTokens.dueSoonSoft,
      );
    case 'BOOKED':
      return const StatusVisual(
        label: 'Dipesan',
        foreground: AppTokens.booked,
        background: AppTokens.bookedSoft,
      );
    case 'IN_USE':
      return const StatusVisual(
        label: 'Sedang Dipakai',
        foreground: AppTokens.booked,
        background: AppTokens.bookedSoft,
      );
    case 'MAINTENANCE':
      return const StatusVisual(
        label: 'Maintenance',
        foreground: AppTokens.maintenance,
        background: AppTokens.maintenanceSoft,
      );
    case 'OVERDUE':
      return const StatusVisual(
        label: 'Terlambat',
        foreground: AppTokens.overdue,
        background: AppTokens.overdueSoft,
      );
    case 'OUT_OF_SERVICE':
      return const StatusVisual(
        label: 'Nonaktif',
        foreground: AppTokens.outOfService,
        background: AppTokens.outOfServiceSoft,
      );
    case 'PENDING_APPROVAL':
      return const StatusVisual(
        label: 'Menunggu Approval',
        foreground: AppTokens.dueSoon,
        background: AppTokens.dueSoonSoft,
      );
    case 'APPROVED':
      return const StatusVisual(
        label: 'Disetujui',
        foreground: AppTokens.booked,
        background: AppTokens.bookedSoft,
      );
    case 'REJECTED':
      return const StatusVisual(
        label: 'Ditolak',
        foreground: AppTokens.overdue,
        background: AppTokens.overdueSoft,
      );
    case 'CHECKED_OUT':
      return const StatusVisual(
        label: 'Sedang Jalan',
        foreground: AppTokens.booked,
        background: AppTokens.bookedSoft,
      );
    case 'CHECKED_IN':
    case 'COMPLETED':
      return const StatusVisual(
        label: 'Selesai',
        foreground: AppTokens.available,
        background: AppTokens.availableSoft,
      );
    case 'CANCELLED':
      return const StatusVisual(
        label: 'Dibatalkan',
        foreground: AppTokens.outOfService,
        background: AppTokens.outOfServiceSoft,
      );
    case 'OWNED':
      return const StatusVisual(
        label: 'Milik Sendiri',
        foreground: AppTokens.available,
        background: AppTokens.availableSoft,
      );
    case 'RENTED':
      return const StatusVisual(
        label: 'Rental Vendor',
        foreground: AppTokens.booked,
        background: AppTokens.bookedSoft,
      );
    default:
      return StatusVisual(
        label: status,
        foreground: AppTokens.outOfService,
        background: AppTokens.outOfServiceSoft,
      );
  }
}

class AppTheme {
  const AppTheme._();

  static ThemeData get lightTheme {
    final scheme = ColorScheme.fromSeed(
      seedColor: AppTokens.primary,
      surface: AppTokens.surface,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppTokens.background,
      appBarTheme: const AppBarTheme(
        backgroundColor: AppTokens.surface,
        foregroundColor: AppTokens.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 1,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: AppTokens.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTokens.rMd),
          side: const BorderSide(color: AppTokens.border),
        ),
        margin: EdgeInsets.zero,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppTokens.surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppTokens.s3,
          vertical: AppTokens.s3,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppTokens.rSm),
          borderSide: const BorderSide(color: AppTokens.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppTokens.rSm),
          borderSide: const BorderSide(color: AppTokens.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppTokens.rSm),
          borderSide: const BorderSide(color: AppTokens.primary, width: 1.5),
        ),
      ),
      navigationBarTheme: const NavigationBarThemeData(
        backgroundColor: AppTokens.surface,
        indicatorColor: AppTokens.primarySoft,
        elevation: 2,
      ),
    );
  }
}
