import 'package:material_ui/material_ui.dart';

/// Centralized Design Tokens for Pool Station Mobile (MedServ Deep Teal v2.7).
/// Hex colors MUST ONLY live here; feature screens and widgets consume tokens.
class AppTokens {
  const AppTokens._();

  // Brand & Neutrals
  static const Color transparent = Color(0x00000000);
  static const Color primary = Color(0xFF0E7C86);
  static const Color primaryHover = Color(0xFF0B666F);
  static const Color primarySoft = Color(0xFFEDF7F8);

  static const Color decline = Color(0xFFE34F26);
  static const Color declineSoft = Color(0xFFFFF5F2);

  static const Color background = Color(0xFFF6F9FA);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color subtle = Color(0xFFF8FAFB);
  static const Color border = Color(0xFFE2ECEF);

  static const Color textPrimary = Color(0xFF0F172A);
  static const Color textSecondary = Color(0xFF475569);
  static const Color textMuted = Color(0xFF8DA0B5);
  static const Color tooltipDark = Color(0xFF111827);

  // Semantic Status Colors (terpisah tegas dari Brand Deep Teal)
  static const Color available = Color(0xFF16A34A);
  static const Color availableSoft = Color(0xFFECFDF5);

  static const Color dueSoon = Color(0xFFF59E0B);
  static const Color dueSoonSoft = Color(0xFFFFFBEB);

  static const Color booked = Color(0xFF2563EB);
  static const Color bookedSoft = Color(0xFFEFF6FF);

  static const Color maintenance = Color(0xFFF97316);
  static const Color maintenanceSoft = Color(0xFFFFF7ED);

  static const Color overdue = Color(0xFFDC2626);
  static const Color overdueSoft = Color(0xFFFEF2F2);

  static const Color outOfService = Color(0xFF64748B);
  static const Color outOfServiceSoft = Color(0xFFF1F5F7);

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
        label: 'Due Soon',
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
        label: 'Digunakan',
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
        label: 'Overdue',
        foreground: AppTokens.overdue,
        background: AppTokens.overdueSoft,
      );
    case 'OUT_OF_SERVICE':
      return const StatusVisual(
        label: 'Nonaktif',
        foreground: AppTokens.outOfService,
        background: AppTokens.outOfServiceSoft,
      );
    case 'DRAFT':
      return const StatusVisual(
        label: 'Draft',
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
    case 'RESOLVED':
      return const StatusVisual(
        label: 'Selesai',
        foreground: AppTokens.available,
        background: AppTokens.availableSoft,
      );
    case 'CANCELLED':
    case 'CLOSED':
      return const StatusVisual(
        label: 'Ditutup',
        foreground: AppTokens.outOfService,
        background: AppTokens.outOfServiceSoft,
      );
    case 'AUTO_RELEASED':
      return const StatusVisual(
        label: 'Rilis Otomatis',
        foreground: AppTokens.maintenance,
        background: AppTokens.maintenanceSoft,
      );
    case 'OWNED':
      return const StatusVisual(
        label: 'OWNED',
        foreground: AppTokens.available,
        background: AppTokens.availableSoft,
      );
    case 'RENTED':
      return const StatusVisual(
        label: 'RENTED',
        foreground: AppTokens.booked,
        background: AppTokens.bookedSoft,
      );
    case 'CRITICAL':
      return const StatusVisual(
        label: 'CRITICAL',
        foreground: AppTokens.overdue,
        background: AppTokens.overdueSoft,
      );
    case 'HIGH':
    case 'OPEN':
    case 'IN_WORK_ORDER':
      return StatusVisual(
        label: status.toUpperCase() == 'IN_WORK_ORDER'
            ? 'Di Work Order'
            : status.toUpperCase(),
        foreground: AppTokens.maintenance,
        background: AppTokens.maintenanceSoft,
      );
    case 'MEDIUM':
    case 'TRIAGED':
    case 'IN_PROGRESS':
    case 'WAITING_PARTS':
      return StatusVisual(
        label: status.toUpperCase(),
        foreground: AppTokens.dueSoon,
        background: AppTokens.dueSoonSoft,
      );
    case 'LOW':
      return const StatusVisual(
        label: 'LOW',
        foreground: AppTokens.outOfService,
        background: AppTokens.outOfServiceSoft,
      );
    case 'GO':
      return const StatusVisual(
        label: 'GO · Layak Jalan',
        foreground: AppTokens.available,
        background: AppTokens.availableSoft,
      );
    case 'GO_WITH_DEFECT':
      return const StatusVisual(
        label: 'GO + Defect',
        foreground: AppTokens.dueSoon,
        background: AppTokens.dueSoonSoft,
      );
    case 'NO_GO':
      return const StatusVisual(
        label: 'NO GO · Terkunci',
        foreground: AppTokens.overdue,
        background: AppTokens.overdueSoft,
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
      primary: AppTokens.primary,
      onPrimary: AppTokens.surface,
      primaryContainer: AppTokens.primarySoft,
      onPrimaryContainer: AppTokens.primary,
      surface: AppTokens.surface,
      onSurface: AppTokens.textPrimary,
      error: AppTokens.overdue,
      onError: AppTokens.surface,
      outline: AppTokens.border,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppTokens.background,
      appBarTheme: const AppBarTheme(
        backgroundColor: AppTokens.primary,
        foregroundColor: AppTokens.surface,
        elevation: 0,
        scrolledUnderElevation: 0,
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
      dividerTheme: const DividerThemeData(
        color: AppTokens.border,
        thickness: 1,
        space: 1,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppTokens.surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppTokens.s3,
          vertical: AppTokens.s3,
        ),
        labelStyle: const TextStyle(
          fontSize: 13,
          color: AppTokens.textSecondary,
        ),
        hintStyle: const TextStyle(
          fontSize: 13,
          color: AppTokens.textMuted,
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
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppTokens.rSm),
          borderSide: const BorderSide(color: AppTokens.overdue),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppTokens.primary,
          foregroundColor: AppTokens.surface,
          minimumSize: const Size(0, 44),
          textStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppTokens.rSm),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppTokens.primary,
          side: const BorderSide(color: AppTokens.primary),
          minimumSize: const Size(0, 44),
          textStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppTokens.rSm),
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: AppTokens.surface,
        selectedColor: AppTokens.primarySoft,
        side: const BorderSide(color: AppTokens.border),
        labelStyle: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: AppTokens.textSecondary,
        ),
        secondaryLabelStyle: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: AppTokens.primary,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTokens.rSm),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: AppTokens.primary,
        foregroundColor: AppTokens.surface,
        elevation: 2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTokens.rMd),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTokens.rSm),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppTokens.surface,
        indicatorColor: AppTokens.primarySoft,
        elevation: 0,
        height: 68,
        indicatorShape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTokens.rMd),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith<TextStyle>((states) {
          final isSelected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 11,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
            color: isSelected ? AppTokens.primary : AppTokens.textMuted,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith<IconThemeData>((states) {
          final isSelected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 22,
            color: isSelected ? AppTokens.primary : AppTokens.textMuted,
          );
        }),
      ),
    );
  }
}
