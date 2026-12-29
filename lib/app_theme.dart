import 'package:flutter/material.dart';

abstract final class AppLayout {
  static const gutter = 20.0;
  static const section = 24.0;
  static const gap = 12.0;
  static const radius = 6.0;
  static const iconSize = 28.0;
  static const contentWidth = 640.0;
  static const pagePadding = EdgeInsets.fromLTRB(gutter, 20, gutter, section);
}

// The transparent equipment drawings use dark ink across appearances.
const equipmentImageSurface = Color(0xfff1f2f0);
const onEquipmentImageSurface = Color(0xff34403f);

const powderBlue = Color(0xffbedaf4);
const onPowderBlue = Color(0xff142f47);

enum AppAppearance {
  logoBlue('Powder blue', (
    canvas: Color(0xfff2f8fc),
    tint: powderBlue,
    accent: Color(0xff315b80),
  )),
  rose('Rose', (
    canvas: Color(0xfffff4f7),
    tint: Color(0xfff5cbd7),
    accent: Color(0xff83384f),
  )),
  peach('Peach', (
    canvas: Color(0xfffff6f0),
    tint: Color(0xffffd5bc),
    accent: Color(0xff864221),
  )),
  lemon('Lemon', (
    canvas: Color(0xfffffbec),
    tint: Color(0xfff8ebb0),
    accent: Color(0xff71580f),
  )),
  mint('Mint', (
    canvas: Color(0xfff2faf5),
    tint: Color(0xffc9ead9),
    accent: Color(0xff285c46),
  )),
  lavender('Lavender', (
    canvas: Color(0xfff8f4fd),
    tint: Color(0xffded1f3),
    accent: Color(0xff624682),
  )),
  light('Light'),
  dark('Dark'),
  system('Use device setting');

  const AppAppearance(this.label, [this.palette]);

  final String label;
  final ({Color canvas, Color accent, Color tint})? palette;

  ThemeMode get themeMode => switch (this) {
    dark => ThemeMode.dark,
    system => ThemeMode.system,
    _ => ThemeMode.light,
  };
}

const _light = ColorScheme.light(
  primary: Color(0xff315b80),
  onPrimary: Colors.white,
  primaryContainer: Color(0xffd7e8f8),
  onPrimaryContainer: onPowderBlue,
  secondary: Color(0xff315b80),
  secondaryContainer: Color(0xffd7e8f8),
  onSecondaryContainer: onPowderBlue,
  surface: Color(0xfff7f5f1),
  surfaceContainerLowest: Colors.white,
  surfaceContainerLow: Color(0xfff0f3f5),
  surfaceContainer: Color(0xffe9eef2),
  surfaceContainerHigh: Color(0xffe3eaf0),
  surfaceContainerHighest: Color(0xffdce6ee),
  onSurface: Color(0xff171d26),
  onSurfaceVariant: Color(0xff475363),
  outline: Color(0xff6c7787),
  outlineVariant: Color(0xffc8cfd9),
  error: Color(0xffa32031),
  onError: Colors.white,
  errorContainer: Color(0xffffdadb),
  onErrorContainer: Color(0xff641021),
);

const _dark = ColorScheme.dark(
  primary: powderBlue,
  onPrimary: onPowderBlue,
  primaryContainer: Color(0xff2b4055),
  onPrimaryContainer: Color(0xffe0effb),
  secondary: powderBlue,
  secondaryContainer: Color(0xff2b4055),
  onSecondaryContainer: Color(0xffe0effb),
  surface: Color(0xff15181d),
  surfaceContainerLowest: Color(0xff101318),
  surfaceContainerLow: Color(0xff1d2229),
  surfaceContainer: Color(0xff252b33),
  surfaceContainerHigh: Color(0xff2c333d),
  surfaceContainerHighest: Color(0xff35404d),
  onSurface: Color(0xffedf0f4),
  onSurfaceVariant: Color(0xffb8c2cf),
  outline: Color(0xff93a0af),
  outlineVariant: Color(0xff45515f),
  error: Color(0xffffb4ab),
  onError: Color(0xff601323),
  errorContainer: Color(0xff601323),
  onErrorContainer: Color(0xffffdadb),
);

ThemeData buildAppTheme(
  Brightness brightness, {
  AppAppearance appearance = AppAppearance.light,
}) {
  final colors = switch ((brightness, appearance.palette)) {
    (Brightness.dark, _) => _dark,
    (_, final palette?) => _light.copyWith(
      primary: palette.accent,
      primaryContainer: palette.tint,
      onPrimaryContainer: palette.accent,
      secondary: palette.accent,
      secondaryContainer: palette.tint,
      onSecondaryContainer: palette.accent,
      inversePrimary: palette.tint,
      surface: palette.canvas,
      surfaceContainerLow: Color.lerp(Colors.white, palette.tint, .3),
      surfaceContainer: Color.lerp(Colors.white, palette.tint, .48),
      surfaceContainerHigh: Color.lerp(Colors.white, palette.tint, .63),
      surfaceContainerHighest: Color.lerp(Colors.white, palette.tint, .78),
      surfaceTint: palette.accent,
      outlineVariant: Color.lerp(palette.canvas, palette.accent, .26),
    ),
    _ => _light,
  };
  const corners = BorderRadius.all(Radius.circular(AppLayout.radius));
  const shape = RoundedRectangleBorder(borderRadius: corners);
  final base = ThemeData(colorScheme: colors, useMaterial3: true);
  final typography = base.textTheme
      .copyWith(
        displaySmall: const TextStyle(
          fontSize: 46,
          fontWeight: FontWeight.w800,
          height: 1.08,
        ),
        headlineMedium: const TextStyle(
          fontSize: 34,
          fontWeight: FontWeight.w800,
          height: 1.18,
        ),
        headlineSmall: const TextStyle(
          fontSize: 28,
          fontWeight: FontWeight.w700,
          height: 1.22,
        ),
        titleLarge: const TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.w700,
          height: 1.3,
        ),
        titleMedium: const TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          height: 1.35,
        ),
        bodyLarge: const TextStyle(fontSize: 18, height: 1.4),
        bodyMedium: const TextStyle(fontSize: 17, height: 1.4),
        bodySmall: const TextStyle(fontSize: 15, height: 1.4),
        labelLarge: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          height: 1.3,
        ),
        labelMedium: const TextStyle(fontSize: 14, height: 1.25),
      )
      .apply(bodyColor: colors.onSurface, displayColor: colors.onSurface);
  final border = OutlineInputBorder(
    borderRadius: corners,
    borderSide: BorderSide(color: colors.outline),
  );
  final button = ButtonStyle(
    minimumSize: const WidgetStatePropertyAll(Size(48, 48)),
    iconSize: const WidgetStatePropertyAll(24),
    padding: const WidgetStatePropertyAll(
      EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    ),
    shape: const WidgetStatePropertyAll(shape),
    textStyle: WidgetStatePropertyAll(typography.labelLarge),
  );
  final outline = WidgetStateBorderSide.resolveWith(
    (states) => BorderSide(
      color:
          states.contains(WidgetState.focused) ||
              states.contains(WidgetState.selected)
          ? colors.primary
          : colors.outline,
      width: states.contains(WidgetState.focused) ? 2 : 1,
    ),
  );
  return base.copyWith(
    textTheme: typography,
    iconTheme: IconThemeData(
      size: AppLayout.iconSize,
      color: colors.onSurfaceVariant,
    ),
    iconButtonTheme: const IconButtonThemeData(
      style: ButtonStyle(
        iconSize: WidgetStatePropertyAll(AppLayout.iconSize),
        minimumSize: WidgetStatePropertyAll(Size(48, 48)),
      ),
    ),
    scaffoldBackgroundColor: colors.surface,
    focusColor: colors.primary.withValues(alpha: .22),
    appBarTheme: AppBarThemeData(
      backgroundColor: colors.surface,
      foregroundColor: colors.onSurface,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleTextStyle: typography.titleLarge,
      iconTheme: const IconThemeData(size: AppLayout.iconSize),
      shape: Border(bottom: BorderSide(color: colors.outlineVariant)),
    ),
    drawerTheme: DrawerThemeData(
      backgroundColor: colors.surface,
      shape: const RoundedRectangleBorder(),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: colors.surface,
      elevation: 0,
      height: 80,
      indicatorColor: colors.primaryContainer,
      indicatorShape: shape,
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          size: AppLayout.iconSize,
          color: states.contains(WidgetState.selected)
              ? colors.onPrimaryContainer
              : colors.onSurfaceVariant,
        ),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return typography.labelMedium!.copyWith(
          color: selected ? colors.primary : colors.onSurfaceVariant,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
        );
      }),
      overlayColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.focused)
            ? colors.primary.withValues(alpha: .24)
            : null,
      ),
    ),
    scrollbarTheme: ScrollbarThemeData(
      thumbColor: WidgetStatePropertyAll(colors.outline),
      thickness: const WidgetStatePropertyAll(6),
      radius: const Radius.circular(3),
      crossAxisMargin: 4,
      mainAxisMargin: 8,
      minThumbLength: 32,
    ),
    dividerTheme: DividerThemeData(color: colors.outlineVariant, space: 1),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: colors.surfaceContainerLowest,
      border: border,
      enabledBorder: border,
      focusedBorder: border.copyWith(
        borderSide: BorderSide(color: colors.primary, width: 2),
      ),
      errorBorder: border.copyWith(borderSide: BorderSide(color: colors.error)),
      focusedErrorBorder: border.copyWith(
        borderSide: BorderSide(color: colors.error, width: 2),
      ),
      labelStyle: typography.bodyMedium!.copyWith(
        color: colors.onSurfaceVariant,
      ),
      errorMaxLines: 3,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: button.copyWith(
        backgroundColor: WidgetStateProperty.resolveWith(
          (states) =>
              states.contains(WidgetState.disabled) ? null : colors.primary,
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (states) =>
              states.contains(WidgetState.disabled) ? null : colors.onPrimary,
        ),
        side: WidgetStateBorderSide.resolveWith(
          (states) => states.contains(WidgetState.focused)
              ? BorderSide(color: colors.onPrimary, width: 2)
              : BorderSide.none,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: button.copyWith(side: outline),
    ),
    textButtonTheme: TextButtonThemeData(
      style: button.copyWith(
        side: WidgetStateBorderSide.resolveWith(
          (states) => states.contains(WidgetState.focused)
              ? BorderSide(width: 2, color: colors.primary)
              : BorderSide.none,
        ),
      ),
    ),
    chipTheme: ChipThemeData(
      shape: shape,
      side: outline,
      backgroundColor: colors.surfaceContainerLowest,
      selectedColor: colors.primaryContainer,
      checkmarkColor: colors.onPrimaryContainer,
      labelStyle: typography.labelLarge,
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
    ),
    checkboxTheme: const CheckboxThemeData(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(3)),
      ),
    ),
    dialogTheme: DialogThemeData(
      shape: shape,
      backgroundColor: colors.surface,
      titleTextStyle: typography.titleLarge,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: colors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppLayout.radius),
        ),
      ),
    ),
    datePickerTheme: DatePickerThemeData(
      backgroundColor: colors.surface,
      shape: shape,
      dayShape: const WidgetStatePropertyAll(shape),
    ),
  );
}

class AppScrollBehavior extends MaterialScrollBehavior {
  const AppScrollBehavior();

  @override
  Widget buildScrollbar(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    if (axisDirectionToAxis(details.direction) != Axis.vertical ||
        details.controller == null) {
      return super.buildScrollbar(context, child, details);
    }
    return Scrollbar(
      controller: details.controller,
      thumbVisibility: true,
      child: child,
    );
  }
}

class PageFrame extends StatelessWidget {
  const PageFrame({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: AppLayout.contentWidth),
      child: child,
    ),
  );
}
