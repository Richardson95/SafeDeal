import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_colors.dart';
import 'app_dimens.dart';
import 'app_typography.dart';

/// Builds the [ThemeData] SafeDeal runs on.
///
/// Material's own widgets (dialogs, snackbars, pickers, text selection) resolve
/// against [ColorScheme]. So we mirror our semantic tokens into the scheme —
/// otherwise a stock `AlertDialog` would show up wearing default Material
/// purple in the middle of a banking flow.
abstract final class SdTheme {
  static ThemeData light() => _build(SdColors.light);
  static ThemeData dark() => _build(SdColors.dark);

  static ThemeData _build(SdColors c) {
    final isDark = c.isDark;
    final text = SdType.textTheme(c.textPrimary, c.textSecondary);

    final scheme = ColorScheme(
      brightness: c.brightness,
      primary: c.primary,
      onPrimary: c.onPrimary,
      primaryContainer: c.primarySubtle,
      onPrimaryContainer: c.onPrimarySubtle,
      secondary: c.secondary,
      onSecondary: c.onSecondary,
      secondaryContainer: c.secondarySubtle,
      onSecondaryContainer: c.onSecondarySubtle,
      tertiary: c.accent,
      onTertiary: c.onAccent,
      tertiaryContainer: c.accentSubtle,
      onTertiaryContainer: c.onAccentSubtle,
      error: c.error,
      onError: c.onError,
      errorContainer: c.errorSubtle,
      onErrorContainer: c.onErrorSubtle,
      surface: c.surface,
      onSurface: c.textPrimary,
      surfaceContainerLowest: c.background,
      surfaceContainerLow: c.surface,
      surfaceContainer: c.surface,
      surfaceContainerHigh: c.surfaceElevated,
      surfaceContainerHighest: c.surfaceElevated,
      onSurfaceVariant: c.textSecondary,
      outline: c.border,
      outlineVariant: c.borderStrong,
      shadow: c.shadowColor,
      scrim: c.scrim,
      inverseSurface: c.surfaceInverse,
      onInverseSurface: c.textInverse,
      inversePrimary: c.primaryEmphasis,
    );

    OutlineInputBorder inputBorder(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: Radii.rMd,
          borderSide: BorderSide(color: color, width: width),
        );

    return ThemeData(
      useMaterial3: true,
      brightness: c.brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: c.background,
      canvasColor: c.background,
      fontFamily: SdType.family,
      textTheme: text,
      splashFactory: InkSparkle.splashFactory,
      shadowColor: c.shadowColor,
      dividerColor: c.border,

      // Our own tokens ride along so widgets can read `context.colors`.
      extensions: <ThemeExtension<dynamic>>[c],

      appBarTheme: AppBarTheme(
        backgroundColor: c.background,
        surfaceTintColor: Colors.transparent,
        foregroundColor: c.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        toolbarHeight: Sizes.appBarHeight,
        titleTextStyle: SdType.titleLarge.copyWith(color: c.textPrimary),
        iconTheme: IconThemeData(color: c.textPrimary, size: Sizes.iconLg),
        // Status bar icons must contrast with the scaffold, not the app bar's
        // (transparent) fill.
        systemOverlayStyle: isDark
            ? SystemUiOverlayStyle.light.copyWith(
                statusBarColor: Colors.transparent,
                systemNavigationBarColor: c.background,
                systemNavigationBarIconBrightness: Brightness.light,
              )
            : SystemUiOverlayStyle.dark.copyWith(
                statusBarColor: Colors.transparent,
                systemNavigationBarColor: c.background,
                systemNavigationBarIconBrightness: Brightness.dark,
              ),
      ),

      dividerTheme: DividerThemeData(
        color: c.border,
        thickness: Sizes.hairline,
        space: Sizes.hairline,
      ),

      cardTheme: CardThemeData(
        color: c.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: Radii.rLg,
          side: BorderSide(color: c.border),
        ),
      ),

      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: c.surfaceSunken,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: Gap.lg,
          vertical: Gap.lg,
        ),
        border: inputBorder(c.border),
        enabledBorder: inputBorder(c.border),
        focusedBorder: inputBorder(c.focusRing, 2),
        errorBorder: inputBorder(c.error),
        focusedErrorBorder: inputBorder(c.error, 2),
        disabledBorder: inputBorder(c.border),
        hintStyle: SdType.bodyLarge.copyWith(color: c.textTertiary),
        labelStyle: SdType.bodyMedium.copyWith(color: c.textSecondary),
        floatingLabelStyle: SdType.labelMedium.copyWith(
          color: c.primaryEmphasis,
        ),
        errorStyle: SdType.bodySmall.copyWith(color: c.error),
        prefixIconColor: c.textSecondary,
        suffixIconColor: c.textSecondary,
      ),

      // SafeDeal ships its own SdButton; these keep any stock Material button
      // (e.g. inside a date picker) on-brand.
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: c.primary,
          foregroundColor: c.onPrimary,
          minimumSize: const Size.fromHeight(Sizes.buttonHeightMd),
          shape: const RoundedRectangleBorder(borderRadius: Radii.rMd),
          textStyle: SdType.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: c.primaryEmphasis,
          textStyle: SdType.labelLarge,
          shape: const RoundedRectangleBorder(borderRadius: Radii.rSm),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: c.textPrimary,
          side: BorderSide(color: c.borderStrong),
          minimumSize: const Size.fromHeight(Sizes.buttonHeightMd),
          shape: const RoundedRectangleBorder(borderRadius: Radii.rMd),
          textStyle: SdType.labelLarge,
        ),
      ),

      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: c.surfaceInverse,
        contentTextStyle: SdType.bodyMedium.copyWith(color: c.textInverse),
        actionTextColor: c.accent,
        elevation: 0,
        insetPadding: const EdgeInsets.all(Gap.lg),
        shape: const RoundedRectangleBorder(borderRadius: Radii.rMd),
      ),

      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: c.surface,
        surfaceTintColor: Colors.transparent,
        modalBackgroundColor: c.surface,
        showDragHandle: true,
        dragHandleColor: c.borderStrong,
        elevation: 0,
        shape: const RoundedRectangleBorder(borderRadius: Radii.rSheet),
      ),

      dialogTheme: DialogThemeData(
        backgroundColor: c.surfaceElevated,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: const RoundedRectangleBorder(borderRadius: Radii.rXl),
        titleTextStyle: SdType.headlineSmall.copyWith(color: c.textPrimary),
        contentTextStyle: SdType.bodyMedium.copyWith(color: c.textSecondary),
      ),

      chipTheme: ChipThemeData(
        backgroundColor: c.surfaceSunken,
        side: BorderSide(color: c.border),
        labelStyle: SdType.labelMedium.copyWith(color: c.textPrimary),
        shape: const RoundedRectangleBorder(borderRadius: Radii.rFull),
        padding: const EdgeInsets.symmetric(
          horizontal: Gap.md,
          vertical: Gap.sm,
        ),
      ),

      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? c.onPrimary : c.surface,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? c.primary : c.surfaceSunken,
        ),
        trackOutlineColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? c.primary : c.borderStrong,
        ),
      ),

      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: c.primaryEmphasis,
        linearTrackColor: c.surfaceSunken,
        circularTrackColor: c.surfaceSunken,
      ),

      iconTheme: IconThemeData(color: c.textSecondary, size: Sizes.iconLg),

      textSelectionTheme: TextSelectionThemeData(
        cursorColor: c.primaryEmphasis,
        selectionColor: c.primaryEmphasis.withValues(alpha: 0.24),
        selectionHandleColor: c.primaryEmphasis,
      ),

      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: c.surfaceInverse,
          borderRadius: Radii.rSm,
        ),
        textStyle: SdType.bodySmall.copyWith(color: c.textInverse),
      ),

      // Sliding into a page should feel like paper, not like a video game.
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        },
      ),
    );
  }
}

/// Status-bar icon styles.
///
/// [AppBarTheme.systemOverlayStyle] only takes effect on routes that actually
/// have an [AppBar]. SafeDeal's navy hero screens (splash, welcome, lock) are
/// full-bleed and have none, so without an explicit [AnnotatedRegion] they
/// inherit the light-theme style and render *dark* clock and battery icons on
/// a navy background — effectively invisible.
abstract final class SdOverlay {
  /// Screens that are navy from edge to edge: splash, lock.
  static const onNavy = SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    // Android and iOS name this axis in opposite directions: Android asks for
    // the brightness *of the icons*, iOS for the brightness *of the content
    // behind them*. Both lines below mean "white icons".
    statusBarIconBrightness: Brightness.light,
    statusBarBrightness: Brightness.dark,
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarIconBrightness: Brightness.light,
  );

  /// Navy at the top, light surface at the bottom: the welcome screen. Light
  /// status icons, dark navigation icons.
  static const navyHeader = SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    statusBarBrightness: Brightness.dark,
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarIconBrightness: Brightness.dark,
  );
}

/// Terse, safe access to SafeDeal tokens from any [BuildContext].
///
/// `context.colors.escrowHeld` reads better at the call site than
/// `Theme.of(context).extension<SdColors>()!.escrowHeld`, and the fallback
/// means a widget rendered outside an [SdTheme] (a lone test pump, a
/// `MaterialApp` without our theme) degrades instead of throwing a null check.
extension SdThemeContext on BuildContext {
  SdColors get colors =>
      Theme.of(this).extension<SdColors>() ??
      (Theme.of(this).brightness == Brightness.dark
          ? SdColors.dark
          : SdColors.light);

  TextTheme get text => Theme.of(this).textTheme;

  bool get isDarkMode => Theme.of(this).brightness == Brightness.dark;

  /// Screen width minus the standard horizontal screen padding.
  double get contentWidth => MediaQuery.sizeOf(this).width - Gap.xl * 2;
}
