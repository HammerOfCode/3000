import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_ready/app_theme.dart';
import 'package:gym_ready/main.dart';

import 'widget_test.dart' show preferences, signIn;

double contrast(Color first, Color second) {
  final a = first.computeLuminance();
  final b = second.computeLuminance();
  return (math.max(a, b) + .05) / (math.min(a, b) + .05);
}

void main() {
  test('theme text and control borders meet AA contrast targets', () {
    for (final theme in [
      buildAppTheme(Brightness.dark),
      for (final appearance in AppAppearance.values)
        if (appearance.themeMode == ThemeMode.light)
          buildAppTheme(Brightness.light, appearance: appearance),
    ]) {
      final colors = theme.colorScheme;
      for (final (foreground, background) in [
        (colors.onSurface, colors.surface),
        (colors.onSurface, colors.surfaceContainerLow),
        (colors.onSurfaceVariant, colors.surface),
        (colors.onSurfaceVariant, colors.surfaceContainerLowest),
        (colors.primary, colors.surface),
        (colors.onPrimary, colors.primary),
        (colors.onPrimaryContainer, colors.primaryContainer),
        (colors.onSecondaryContainer, colors.secondaryContainer),
        (colors.onSurface, colors.secondaryContainer),
        (colors.error, colors.surface),
      ]) {
        expect(contrast(foreground, background), greaterThanOrEqualTo(4.5));
      }
      expect(contrast(colors.outline, colors.surface), greaterThanOrEqualTo(3));
      expect(
        contrast(colors.outline, colors.surfaceContainerLowest),
        greaterThanOrEqualTo(3),
      );
      expect(contrast(onPowderBlue, powderBlue), greaterThanOrEqualTo(4.5));
      final action = theme.filledButtonTheme.style!;
      expect(action.backgroundColor!.resolve({}), colors.primary);
      expect(action.foregroundColor!.resolve({}), colors.onPrimary);
      expect(theme.chipTheme.selectedColor, colors.primaryContainer);
      expect(theme.navigationBarTheme.indicatorColor, colors.primaryContainer);
    }

    for (final appearance in AppAppearance.values) {
      if (appearance.palette case final palette?) {
        final colors = buildAppTheme(
          Brightness.light,
          appearance: appearance,
        ).colorScheme;
        expect(colors.surface, palette.canvas);
        expect(colors.primary, palette.accent);
        expect(colors.primaryContainer, palette.tint);
        expect(
          colors.surface.computeLuminance(),
          greaterThan(colors.primaryContainer.computeLuminance()),
        );
      }
    }
  });

  testWidgets('sign-in can be completed using keyboard focus order', (
    tester,
  ) async {
    await tester.pumpWidget(GymReadyApp(preferences: await preferences()));
    await tester.pumpAndSettle();
    final fields = find.byType(EditableText);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(
      tester.widget<EditableText>(fields.at(0)).focusNode.hasFocus,
      isTrue,
    );
    await tester.testTextInput.receiveAction(TextInputAction.next);
    await tester.pump();
    expect(
      tester.widget<EditableText>(fields.at(1)).focusNode.hasFocus,
      isTrue,
    );
  });

  testWidgets('appearance defaults to powder blue and saves the chosen color', (
    tester,
  ) async {
    final platform = tester.platformDispatcher;
    platform.platformBrightnessTestValue = Brightness.dark;
    addTearDown(platform.clearPlatformBrightnessTestValue);
    final prefs = await preferences();
    await signIn(tester, prefs);

    Brightness brightness() =>
        Theme.of(tester.element(find.text('Set & Station'))).brightness;
    ColorScheme colors() =>
        Theme.of(tester.element(find.text('Set & Station'))).colorScheme;
    Color? logoTile() {
      final mark = tester.widget<DecoratedBox>(
        find.byKey(const ValueKey('station-mark')),
      );
      return (mark.decoration as BoxDecoration).color;
    }

    Future<void> choose(String label) async {
      await tester.tap(find.byTooltip('Open navigation menu'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Appearance'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text(label));
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }

    expect(colors().surface, AppAppearance.logoBlue.palette!.canvas);
    expect(logoTile(), powderBlue);
    expect(brightness(), Brightness.light);
    await choose('Rose');
    expect(colors().primary, AppAppearance.rose.palette!.accent);
    expect(logoTile(), AppAppearance.rose.palette!.tint);
    await choose('Mint');
    expect(colors().surface, AppAppearance.mint.palette!.canvas);
    await tester.pumpWidget(const SizedBox.shrink());
    await signIn(tester, prefs);
    expect(colors().surface, AppAppearance.mint.palette!.canvas);
    expect(logoTile(), AppAppearance.mint.palette!.tint);
    await choose('Dark');
    expect(brightness(), Brightness.dark);
    platform.platformBrightnessTestValue = Brightness.light;
    await tester.pumpAndSettle();
    expect(brightness(), Brightness.dark);
    await choose('Use device setting');
    expect(brightness(), Brightness.light);
    platform.platformBrightnessTestValue = Brightness.dark;
    await tester.pumpAndSettle();
    expect(brightness(), Brightness.dark);
  });

  testWidgets(
    'the equipment list shows a scrollbar and keeps its position between tabs',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(412, 720);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      await signIn(tester, await preferences());
      await tester.tap(find.text('Equipment'));
      await tester.pumpAndSettle();

      final bar = tester.widget<Scrollbar>(find.byType(Scrollbar));
      final list = bar.controller!;
      expect(bar.thumbVisibility, isTrue);
      expect(list.positions, hasLength(1));
      expect(list.position.maxScrollExtent, greaterThan(200));
      list.jumpTo(200);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Profile'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<Scrollbar>(find.byType(Scrollbar)).controller,
        isNot(same(list)),
      );
      await tester.tap(find.text('Equipment'));
      await tester.pumpAndSettle();
      expect(list.offset, 200);
    },
  );

  testWidgets('Korean dark layout handles a narrow screen with enlarged text', (
    tester,
  ) async {
    final platform = tester.platformDispatcher;
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 690);
    platform.localesTestValue = const [Locale('ko', 'KR')];
    platform.platformBrightnessTestValue = Brightness.dark;
    platform.textScaleFactorTestValue = 2;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(platform.clearLocalesTestValue);
    addTearDown(platform.clearPlatformBrightnessTestValue);
    addTearDown(platform.clearTextScaleFactorTestValue);
    final prefs = await preferences();
    await prefs.setString('appearance.v1', 'dark');
    await tester.pumpWidget(GymReadyApp(preferences: prefs));
    await tester.pumpAndSettle();

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'user');
    await tester.enterText(fields.at(1), 'user');
    await tester.ensureVisible(find.text('로그인'));
    await tester.tap(find.text('로그인'));
    await tester.pumpAndSettle();
    expect(find.text('신체 정보'), findsOneWidget);
    expect(
      Theme.of(tester.element(find.text('신체 정보'))).brightness,
      Brightness.dark,
    );

    await tester.tap(find.byIcon(Icons.fitness_center_outlined));
    await tester.pumpAndSettle();
    expect(find.text('Set & Station'), findsOneWidget);
    expect(find.text('나의 운동 구성'), findsOneWidget);
    final pageScroll = find.byWidgetPredicate(
      (widget) =>
          widget is Scrollable && widget.axisDirection == AxisDirection.down,
    );
    final fullBody = find.widgetWithText(TextButton, '전신');
    await tester.scrollUntilVisible(fullBody, 130, scrollable: pageScroll);
    tester.widget<TextButton>(fullBody).onPressed!();
    await tester.pumpAndSettle();
    expect(
      find.byWidgetPredicate(
        (widget) => widget is FilterChip && widget.selected,
      ),
      findsNWidgets(4),
    );

    await tester.tap(find.byIcon(Icons.checklist));
    await tester.pumpAndSettle();
    expect(find.text('운동 기구 목록'), findsOneWidget);
    final search = find.widgetWithText(TextField, '운동 기구 검색');
    await tester.scrollUntilVisible(search, 130, scrollable: pageScroll);
    await tester.enterText(search, '레그 프레스');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    final catalog = tester.state<ScrollableState>(pageScroll);
    catalog.position.jumpTo(catalog.position.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(find.text('레그 프레스 머신'), findsOneWidget);
    catalog.position.jumpTo(0);
    await tester.pumpAndSettle();
    final add = find.widgetWithText(OutlinedButton, '기구 추가');
    await tester.scrollUntilVisible(add, 140, scrollable: pageScroll);
    tester.widget<OutlinedButton>(add).onPressed!();
    await tester.pumpAndSettle();
    expect(find.text('기구 이름'), findsOneWidget);

    await tester.tap(find.text('취소'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();
    await tester.tap(find.text('주간 계획'));
    await tester.pumpAndSettle();
    expect(find.text('오늘'), findsOneWidget);
    await tester.tap(find.byTooltip('다음 달'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
