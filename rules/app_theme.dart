import 'package:flutter/material.dart';

// ============================================================================
// PALET WARNA (mengikuti Tailwind CSS)
// Pemakaian: AppColors.pink[600], AppColors.slate[200], AppColors.success
// ============================================================================
class AppColors {
  AppColors._();

  static const MaterialColor pink = MaterialColor(0xFFEC4899, <int, Color>{
    50: Color(0xFFFDF2F8),
    100: Color(0xFFFCE7F3),
    200: Color(0xFFFBCFE8),
    300: Color(0xFFF9A8D4),
    400: Color(0xFFF472B6),
    500: Color(0xFFEC4899),
    600: Color(0xFFDB2777),
    700: Color(0xFFBE185D),
    800: Color(0xFF9D174D),
    900: Color(0xFF831843),
    950: Color(0xFF500724),
  });

  static const MaterialColor slate = MaterialColor(0xFF64748B, <int, Color>{
    50: Color(0xFFF8FAFC),
    100: Color(0xFFF1F5F9),
    200: Color(0xFFE2E8F0),
    300: Color(0xFFCBD5E1),
    400: Color(0xFF94A3B8),
    500: Color(0xFF64748B),
    600: Color(0xFF475569),
    700: Color(0xFF334155),
    800: Color(0xFF1E293B),
    900: Color(0xFF0F172A),
    950: Color(0xFF020617),
  });

  // Warna status
  static const success = Color(0xFF16A34A); // green-600
  static const warning = Color(0xFFF59E0B); // amber-500
  static const danger = Color(0xFFDC2626); // red-600
  static const info = Color(0xFF0EA5E9); // sky-500
}

// ============================================================================
// SPACING, RADIUS, SHADOW (skala Tailwind: 1 unit = 4px)
// Pemakaian: SizedBox(height: AppSpacing.s4), AppRadius.lgAll
// ============================================================================
class AppSpacing {
  AppSpacing._();
  static const s1 = 4.0;
  static const s2 = 8.0;
  static const s3 = 12.0;
  static const s4 = 16.0;
  static const s5 = 20.0;
  static const s6 = 24.0;
  static const s8 = 32.0;
  static const s10 = 40.0;
  static const s12 = 48.0;
}

class AppRadius {
  AppRadius._();
  static const sm = 4.0; // rounded-sm
  static const md = 6.0; // rounded-md
  static const lg = 8.0; // rounded-lg
  static const xl = 12.0; // rounded-xl
  static const xxl = 16.0; // rounded-2xl

  static final smAll = BorderRadius.circular(sm);
  static final mdAll = BorderRadius.circular(md);
  static final lgAll = BorderRadius.circular(lg);
  static final xlAll = BorderRadius.circular(xl);
  static final xxlAll = BorderRadius.circular(xxl);
}

class AppShadows {
  AppShadows._();

  /// shadow-sm
  static const sm = [
    BoxShadow(color: Color(0x0D000000), blurRadius: 2, offset: Offset(0, 1)),
  ];

  /// shadow-md
  static const md = [
    BoxShadow(color: Color(0x1A000000), blurRadius: 6, offset: Offset(0, 4)),
    BoxShadow(color: Color(0x1A000000), blurRadius: 4, offset: Offset(0, 2)),
  ];

  /// shadow-lg
  static const lg = [
    BoxShadow(color: Color(0x1A000000), blurRadius: 15, offset: Offset(0, 10)),
    BoxShadow(color: Color(0x1A000000), blurRadius: 6, offset: Offset(0, 4)),
  ];
}

// ============================================================================
// RESPONSIVE (breakpoint Tailwind)
// Pemakaian:
//   context.isMobile / isTablet / isDesktop
//   context.responsive(mobile: 1, tablet: 2, desktop: 4)
//   context.pagePadding, context.gridColumns
//   AppContainer(child: ...)  -> konten full width + padding responsive
//   AppContainer(maxWidth: Breakpoints.md, child: ...) -> lebar dibatasi
// ============================================================================
class Breakpoints {
  Breakpoints._();
  static const sm = 640.0;
  static const md = 768.0;
  static const lg = 1024.0;
  static const xl = 1280.0;
  static const xxl = 1536.0;
}

extension ResponsiveContext on BuildContext {
  double get screenWidth => MediaQuery.sizeOf(this).width;

  bool get isMobile => screenWidth < Breakpoints.md;
  bool get isTablet =>
      screenWidth >= Breakpoints.md && screenWidth < Breakpoints.lg;
  bool get isDesktop => screenWidth >= Breakpoints.lg;

  /// Pilih nilai sesuai ukuran layar. tablet/desktop jatuh ke nilai sebelumnya
  /// bila tidak diisi.
  T responsive<T>({required T mobile, T? tablet, T? desktop}) {
    if (isDesktop) return desktop ?? tablet ?? mobile;
    if (isTablet) return tablet ?? mobile;
    return mobile;
  }

  /// Padding halaman: p-4 / p-6 / p-8
  double get pagePadding => responsive(
        mobile: AppSpacing.s4,
        tablet: AppSpacing.s6,
        desktop: AppSpacing.s8,
      );

  /// Jumlah kolom grid kartu (dashboard, ringkasan laporan).
  int get gridColumns {
    final w = screenWidth;
    if (w < Breakpoints.sm) return 1;
    if (w < Breakpoints.lg) return 2;
    if (w < Breakpoints.xl) return 3;
    return 4;
  }
}

/// Memberi padding responsive pada isi halaman index/create/edit/show.
///
/// Secara bawaan konten FULL WIDTH (mengisi seluruh lebar di sebelah sidebar).
/// Bila suatu halaman ingin dibatasi lebarnya (misalnya form create/edit),
/// isi [maxWidth], contoh: AppContainer(maxWidth: Breakpoints.md, child: ...)
class AppContainer extends StatelessWidget {
  final Widget child;
  final double maxWidth;

  const AppContainer({
    super.key,
    required this.child,
    this.maxWidth = double.infinity, // bawaan: tanpa batas lebar (full width)
  });

  @override
  Widget build(BuildContext context) {
    // Full width: cukup beri padding, tanpa Align/ConstrainedBox.
    if (maxWidth == double.infinity) {
      return Padding(
        padding: EdgeInsets.all(context.pagePadding),
        child: child,
      );
    }

    // Lebar dibatasi: konten ditaruh di tengah atas.
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Padding(
          padding: EdgeInsets.all(context.pagePadding),
          child: child,
        ),
      ),
    );
  }
}

// ============================================================================
// THEME
// Pemasangan di main.dart:
//   MaterialApp.router(
//     routerConfig: appRouter,
//     theme: AppTheme.light,
//     darkTheme: AppTheme.dark,
//     themeMode: ThemeMode.light,
//   );
// ============================================================================
class AppTheme {
  AppTheme._();

  static final ColorScheme _lightScheme = ColorScheme(
    brightness: Brightness.light,
    primary: AppColors.pink[600]!,
    onPrimary: Colors.white,
    primaryContainer: AppColors.pink[100]!,
    onPrimaryContainer: AppColors.pink[900]!,
    secondary: AppColors.slate[700]!,
    onSecondary: Colors.white,
    secondaryContainer: AppColors.slate[100]!,
    onSecondaryContainer: AppColors.slate[900]!,
    error: AppColors.danger,
    onError: Colors.white,
    surface: Colors.white,
    onSurface: AppColors.slate[900]!,
    onSurfaceVariant: AppColors.slate[500]!,
    outline: AppColors.slate[300]!,
    outlineVariant: AppColors.slate[200]!,
    surfaceContainerLowest: Colors.white,
    surfaceContainerLow: AppColors.slate[50]!,
    surfaceContainer: AppColors.slate[100]!,
    surfaceContainerHigh: AppColors.slate[100]!,
    surfaceContainerHighest: AppColors.slate[200]!,
  );

  static final ColorScheme _darkScheme = ColorScheme(
    brightness: Brightness.dark,
    primary: AppColors.pink[400]!,
    onPrimary: AppColors.pink[950]!,
    primaryContainer: AppColors.pink[900]!,
    onPrimaryContainer: AppColors.pink[100]!,
    secondary: AppColors.slate[300]!,
    onSecondary: AppColors.slate[900]!,
    secondaryContainer: AppColors.slate[800]!,
    onSecondaryContainer: AppColors.slate[100]!,
    error: const Color(0xFFF87171), // red-400
    onError: AppColors.slate[950]!,
    surface: AppColors.slate[900]!,
    onSurface: AppColors.slate[50]!,
    onSurfaceVariant: AppColors.slate[400]!,
    outline: AppColors.slate[600]!,
    outlineVariant: AppColors.slate[700]!,
    surfaceContainerLowest: AppColors.slate[950]!,
    surfaceContainerLow: AppColors.slate[900]!,
    surfaceContainer: AppColors.slate[800]!,
    surfaceContainerHigh: AppColors.slate[800]!,
    surfaceContainerHighest: AppColors.slate[700]!,
  );

  static ThemeData get light => _build(_lightScheme);
  static ThemeData get dark => _build(_darkScheme);

  // --------------------------------------------------------------------------

  static ThemeData _build(ColorScheme cs) {
    final isDark = cs.brightness == Brightness.dark;
    final scaffoldBg = isDark ? AppColors.slate[950]! : AppColors.slate[50]!;
    final borderColor = cs.outlineVariant;
    final inputBorderColor = cs.outline;
    final selectedTile = isDark
        ? AppColors.pink[950]!.withValues(alpha: 0.6)
        : AppColors.pink[50]!;

    final inputBorder = OutlineInputBorder(
      borderRadius: AppRadius.lgAll,
      borderSide: BorderSide(color: inputBorderColor),
    );

    final buttonShape = RoundedRectangleBorder(borderRadius: AppRadius.lgAll);
    const buttonPadding =
        EdgeInsets.symmetric(horizontal: AppSpacing.s4, vertical: AppSpacing.s3);
    const buttonMinSize = Size(0, 44);
    const buttonText = TextStyle(fontSize: 14, fontWeight: FontWeight.w600);

    return ThemeData(
      useMaterial3: true,
      colorScheme: cs,
      brightness: cs.brightness,
      scaffoldBackgroundColor: scaffoldBg,
      visualDensity: VisualDensity.adaptivePlatformDensity,
      textTheme: _textTheme(cs),

      // ---- AppBar: putih, rata, garis bawah tipis (border-b)
      appBarTheme: AppBarTheme(
        backgroundColor: cs.surface,
        foregroundColor: cs.onSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        shape: Border(bottom: BorderSide(color: borderColor)),
        titleTextStyle: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w600,
          color: cs.onSurface,
        ),
      ),

      // ---- Card: rounded-xl + border + shadow-sm
      cardTheme: CardThemeData(
        color: cs.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.xlAll,
          side: BorderSide(color: borderColor),
        ),
      ),

      // ---- Tombol
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: buttonMinSize,
          padding: buttonPadding,
          shape: buttonShape,
          textStyle: buttonText,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: cs.primary,
          foregroundColor: cs.onPrimary,
          elevation: 0,
          minimumSize: buttonMinSize,
          padding: buttonPadding,
          shape: buttonShape,
          textStyle: buttonText,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: cs.onSurface,
          side: BorderSide(color: inputBorderColor),
          minimumSize: buttonMinSize,
          padding: buttonPadding,
          shape: buttonShape,
          textStyle: buttonText,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: cs.primary,
          minimumSize: buttonMinSize,
          padding: buttonPadding,
          shape: buttonShape,
          textStyle: buttonText,
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          shape: RoundedRectangleBorder(borderRadius: AppRadius.lgAll),
        ),
      ),

      // ---- Input: border slate-300, fokus ring pink
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: cs.surface,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.s3,
          vertical: AppSpacing.s3,
        ),
        border: inputBorder,
        enabledBorder: inputBorder,
        focusedBorder: inputBorder.copyWith(
          borderSide: BorderSide(color: cs.primary, width: 2),
        ),
        errorBorder: inputBorder.copyWith(
          borderSide: BorderSide(color: cs.error),
        ),
        focusedErrorBorder: inputBorder.copyWith(
          borderSide: BorderSide(color: cs.error, width: 2),
        ),
        disabledBorder: inputBorder.copyWith(
          borderSide: BorderSide(color: borderColor),
        ),
        hintStyle: TextStyle(color: AppColors.slate[400]),
        labelStyle: TextStyle(color: cs.onSurfaceVariant),
        errorStyle: TextStyle(color: cs.error, fontSize: 12),
      ),

      // ---- Tabel (DataTable)
      dataTableTheme: DataTableThemeData(
        headingRowColor: WidgetStatePropertyAll(cs.surfaceContainerLow),
        headingTextStyle: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: cs.onSurfaceVariant,
        ),
        dataTextStyle: TextStyle(fontSize: 14, color: cs.onSurface),
        dividerThickness: 1,
        horizontalMargin: AppSpacing.s4,
        columnSpacing: AppSpacing.s6,
      ),

      // ---- Chip / badge
      chipTheme: ChipThemeData(
        backgroundColor: cs.surfaceContainer,
        selectedColor: cs.primaryContainer,
        side: BorderSide(color: borderColor),
        shape: const StadiumBorder(),
        labelStyle: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w500,
          color: cs.onSurface,
        ),
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s1),
      ),

      // ---- Dialog (quickalert memakai bentuknya sendiri)
      dialogTheme: DialogThemeData(
        backgroundColor: cs.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 8,
        shape: RoundedRectangleBorder(borderRadius: AppRadius.xxlAll),
      ),

      // ---- Menu samping / drawer
      drawerTheme: DrawerThemeData(
        backgroundColor: cs.surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(),
      ),
      listTileTheme: ListTileThemeData(
        selectedColor: cs.primary,
        selectedTileColor: selectedTile,
        iconColor: cs.onSurfaceVariant,
        shape: RoundedRectangleBorder(borderRadius: AppRadius.lgAll),
        contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.s3),
      ),

      // ---- Lain-lain
      dividerTheme: DividerThemeData(color: borderColor, thickness: 1, space: 1),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: cs.primary),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.slate[800],
        contentTextStyle: const TextStyle(color: Colors.white),
        shape: RoundedRectangleBorder(borderRadius: AppRadius.lgAll),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: cs.primary,
        foregroundColor: cs.onPrimary,
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: AppRadius.xlAll),
      ),
    );
  }

  /// Ukuran font mengikuti skala Tailwind:
  /// xs 12, sm 14, base 16, lg 18, xl 20, 2xl 24, 3xl 30, 4xl 36
  static TextTheme _textTheme(ColorScheme cs) {
    final main = cs.onSurface;
    final muted = cs.onSurfaceVariant;

    return TextTheme(
      displayLarge: TextStyle(fontSize: 36, fontWeight: FontWeight.w800, height: 1.2, color: main),
      displayMedium: TextStyle(fontSize: 30, fontWeight: FontWeight.w700, height: 1.2, color: main),
      displaySmall: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, height: 1.3, color: main),
      headlineLarge: TextStyle(fontSize: 30, fontWeight: FontWeight.w700, height: 1.2, color: main),
      headlineMedium: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, height: 1.3, color: main),
      headlineSmall: TextStyle(fontSize: 20, fontWeight: FontWeight.w600, height: 1.4, color: main),
      titleLarge: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, height: 1.4, color: main),
      titleMedium: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, height: 1.5, color: main),
      titleSmall: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, height: 1.5, color: main),
      bodyLarge: TextStyle(fontSize: 16, height: 1.5, color: main),
      bodyMedium: TextStyle(fontSize: 14, height: 1.5, color: main),
      bodySmall: TextStyle(fontSize: 12, height: 1.5, color: muted),
      labelLarge: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: main),
      labelMedium: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: muted),
      labelSmall: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: muted),
    );
  }
}