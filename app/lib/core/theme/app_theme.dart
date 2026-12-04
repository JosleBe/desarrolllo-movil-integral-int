import 'package:flutter/material.dart';

/// Sistema visual de SRUU.
///
/// Identidad: verde esmeralda UTEZ como color de marca, un acento coral
/// cálido para favoritos, precios y llamadas de atención, y tinta casi
/// negra para el texto y los controles activos. Tarjetas amplias con
/// imagen protagonista (Airbnb), botones altos y contundentes (Uber),
/// chips y buscador en forma de píldora (Rappi / DiDi).
abstract final class AppTheme {
  /// Verde de marca.
  static const Color brand = Color(0xFF00A07A);

  /// Acento cálido (favoritos, precios, insignias).
  static const Color accent = Color(0xFFFF5A3C);

  /// Amarillo de calificaciones.
  static const Color star = Color(0xFFFFB400);

  /// Tinta de alto contraste.
  static const Color ink = Color(0xFF10151A);

  static final ThemeData light = _build(Brightness.light);
  static final ThemeData dark = _build(Brightness.dark);

  /// Radios compartidos para mantener un lenguaje coherente.
  static const double radiusCard = 22;
  static const double radiusField = 16;
  static const double radiusPill = 999;

  static ThemeData _build(Brightness brightness) {
    final isLight = brightness == Brightness.light;

    final base = ColorScheme.fromSeed(seedColor: brand, brightness: brightness);
    final colorScheme = isLight
        ? base.copyWith(
            primary: const Color(0xFF007A5E),
            onPrimary: Colors.white,
            primaryContainer: const Color(0xFFD7F5EA),
            onPrimaryContainer: const Color(0xFF00382B),
            secondary: ink,
            onSecondary: Colors.white,
            secondaryContainer: const Color(0xFFE9ECEF),
            onSecondaryContainer: ink,
            tertiary: const Color(0xFFC4321A),
            onTertiary: Colors.white,
            tertiaryContainer: const Color(0xFFFFE3DC),
            onTertiaryContainer: const Color(0xFF5C1100),
            surface: const Color(0xFFF7F8F6),
            onSurface: ink,
            onSurfaceVariant: const Color(0xFF55606A),
            surfaceContainerLowest: Colors.white,
            surfaceContainerLow: const Color(0xFFFFFFFF),
            surfaceContainer: const Color(0xFFFFFFFF),
            surfaceContainerHigh: const Color(0xFFF0F2EF),
            surfaceContainerHighest: const Color(0xFFE8EBE7),
            outline: const Color(0xFF8A949C),
            outlineVariant: const Color(0xFFE1E5E2),
          )
        : base.copyWith(
            primary: const Color(0xFF3DDBB0),
            onPrimary: const Color(0xFF00382B),
            primaryContainer: const Color(0xFF0B3B30),
            onPrimaryContainer: const Color(0xFFBFF5E4),
            secondary: const Color(0xFFF1F3F4),
            onSecondary: ink,
            tertiary: const Color(0xFFFF8A70),
            onTertiary: const Color(0xFF4A0E00),
            tertiaryContainer: const Color(0xFF4A1A10),
            onTertiaryContainer: const Color(0xFFFFDAD1),
            surface: const Color(0xFF0E1215),
            onSurface: const Color(0xFFF1F3F4),
            onSurfaceVariant: const Color(0xFFA7B0B7),
            surfaceContainerLowest: const Color(0xFF0A0D10),
            surfaceContainerLow: const Color(0xFF14191D),
            surfaceContainer: const Color(0xFF181E22),
            surfaceContainerHigh: const Color(0xFF1F262B),
            surfaceContainerHighest: const Color(0xFF283037),
            outline: const Color(0xFF6C7780),
            outlineVariant: const Color(0xFF2A3238),
          );

    final fieldRadius = BorderRadius.circular(radiusField);
    final cardRadius = BorderRadius.circular(radiusCard);

    // Jerarquía tipográfica marcada: titulares pesados y compactos.
    final baseText = ThemeData(brightness: brightness).textTheme;
    final textTheme = baseText
        .copyWith(
          displaySmall: baseText.displaySmall?.copyWith(
            fontWeight: FontWeight.w800,
            letterSpacing: -1,
          ),
          headlineLarge: baseText.headlineLarge?.copyWith(
            fontWeight: FontWeight.w800,
            letterSpacing: -0.8,
          ),
          headlineMedium: baseText.headlineMedium?.copyWith(
            fontWeight: FontWeight.w800,
            letterSpacing: -0.5,
          ),
          headlineSmall: baseText.headlineSmall?.copyWith(
            fontWeight: FontWeight.w800,
            letterSpacing: -0.3,
          ),
          titleLarge: baseText.titleLarge?.copyWith(
            fontWeight: FontWeight.w700,
            letterSpacing: -0.2,
          ),
          titleMedium: baseText.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
          titleSmall: baseText.titleSmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
          bodyLarge: baseText.bodyLarge?.copyWith(height: 1.45),
          bodyMedium: baseText.bodyMedium?.copyWith(height: 1.45),
          labelLarge: baseText.labelLarge?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        )
        .apply(
          bodyColor: colorScheme.onSurface,
          displayColor: colorScheme.onSurface,
        );

    return ThemeData(
      colorScheme: colorScheme,
      useMaterial3: true,
      textTheme: textTheme,
      scaffoldBackgroundColor: colorScheme.surface,
      visualDensity: VisualDensity.standard,
      splashFactory: InkSparkle.splashFactory,

      pageTransitionsTheme: const PageTransitionsTheme(
        builders: <TargetPlatform, PageTransitionsBuilder>{
          TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.iOS: FadeForwardsPageTransitionsBuilder(),
        },
      ),

      appBarTheme: AppBarTheme(
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: colorScheme.surface,
        foregroundColor: colorScheme.onSurface,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: textTheme.titleLarge?.copyWith(
          fontWeight: FontWeight.w800,
          color: colorScheme.onSurface,
        ),
      ),

      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isLight
            ? colorScheme.surfaceContainerLowest
            : colorScheme.surfaceContainerHigh,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 16,
        ),
        floatingLabelStyle: TextStyle(
          color: colorScheme.primary,
          fontWeight: FontWeight.w700,
        ),
        border: OutlineInputBorder(
          borderRadius: fieldRadius,
          borderSide: BorderSide(color: colorScheme.outlineVariant),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: fieldRadius,
          borderSide: BorderSide(color: colorScheme.outlineVariant),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: fieldRadius,
          borderSide: BorderSide(color: colorScheme.primary, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: fieldRadius,
          borderSide: BorderSide(color: colorScheme.error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: fieldRadius,
          borderSide: BorderSide(color: colorScheme.error, width: 2),
        ),
      ),

      // Botones altos y contundentes. minimumSize fija la altura sin forzar
      // ancho infinito, para funcionar a ancho completo o dentro de una Row.
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, 54),
          shape: RoundedRectangleBorder(borderRadius: fieldRadius),
          textStyle: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.1,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 48),
          side: BorderSide(color: colorScheme.outline.withValues(alpha: 0.6)),
          shape: RoundedRectangleBorder(borderRadius: fieldRadius),
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(48, 44),
          shape: RoundedRectangleBorder(borderRadius: fieldRadius),
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),

      // Tarjetas sin borde duro, con sombra suave en modo claro.
      cardTheme: CardThemeData(
        elevation: isLight ? 0 : 0,
        color: colorScheme.surfaceContainer,
        surfaceTintColor: Colors.transparent,
        shadowColor: Colors.black.withValues(alpha: 0.08),
        shape: RoundedRectangleBorder(
          borderRadius: cardRadius,
          side: BorderSide(
            color: colorScheme.outlineVariant.withValues(
              alpha: isLight ? 0.7 : 1,
            ),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        margin: EdgeInsets.zero,
      ),

      listTileTheme: ListTileThemeData(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusField),
        ),
      ),

      dividerTheme: DividerThemeData(
        color: colorScheme.outlineVariant,
        thickness: 1,
        space: 1,
      ),

      // Chips en píldora, seleccionado con relleno de tinta/marca.
      chipTheme: ChipThemeData(
        shape: const StadiumBorder(),
        side: WidgetStateBorderSide.resolveWith(
          (states) => BorderSide(
            color: states.contains(WidgetState.selected)
                ? colorScheme.primary
                : colorScheme.outlineVariant,
            width: states.contains(WidgetState.selected) ? 1.5 : 1,
          ),
        ),
        backgroundColor: colorScheme.surfaceContainerLowest,
        selectedColor: colorScheme.primaryContainer,
        checkmarkColor: colorScheme.onPrimaryContainer,
        labelStyle: textTheme.labelLarge?.copyWith(
          color: colorScheme.onSurface,
        ),
        secondaryLabelStyle: textTheme.labelLarge?.copyWith(
          color: colorScheme.onPrimaryContainer,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 6),
      ),

      dialogTheme: DialogThemeData(
        backgroundColor: colorScheme.surfaceContainerLowest,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        titleTextStyle: textTheme.titleLarge,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: colorScheme.surfaceContainerLowest,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),

      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: colorScheme.primary,
        foregroundColor: colorScheme.onPrimary,
        elevation: 3,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),

      // Barra inferior limpia: indicador en píldora y etiquetas legibles.
      navigationBarTheme: NavigationBarThemeData(
        elevation: 0,
        height: 70,
        backgroundColor: colorScheme.surfaceContainerLowest,
        surfaceTintColor: Colors.transparent,
        indicatorColor: colorScheme.primaryContainer,
        indicatorShape: const StadiumBorder(),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            size: 24,
            color: states.contains(WidgetState.selected)
                ? colorScheme.onPrimaryContainer
                : colorScheme.onSurfaceVariant,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            fontSize: 11.5,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w800
                : FontWeight.w500,
            color: states.contains(WidgetState.selected)
                ? colorScheme.onSurface
                : colorScheme.onSurfaceVariant,
          ),
        ),
      ),

      tabBarTheme: TabBarThemeData(
        dividerColor: colorScheme.outlineVariant,
        indicatorColor: colorScheme.primary,
        labelColor: colorScheme.onSurface,
        unselectedLabelColor: colorScheme.onSurfaceVariant,
        labelStyle: const TextStyle(fontWeight: FontWeight.w800),
        unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w500),
      ),

      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: colorScheme.primary,
        linearMinHeight: 6,
        borderRadius: BorderRadius.circular(6),
      ),

      switchTheme: SwitchThemeData(
        trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
      ),

      // SnackBars flotantes en tinta, como los avisos de Uber.
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: isLight ? ink : colorScheme.surfaceContainerHighest,
        contentTextStyle: TextStyle(
          color: isLight ? Colors.white : colorScheme.onSurface,
          fontWeight: FontWeight.w600,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusField),
        ),
      ),
    );
  }
}
