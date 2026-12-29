import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_strings.dart';
import 'app_theme.dart';
import 'commons_photos.dart';
import 'equipment_page.dart';
import 'profile_page.dart';
import 'weekly_planner_page.dart';
import 'workout_page.dart';

const _appearanceKey = 'appearance.v1';
const _appName = 'Set & Station';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(GymReadyApp(preferences: await SharedPreferences.getInstance()));
}

class GymReadyApp extends StatefulWidget {
  const GymReadyApp({super.key, required this.preferences});
  final SharedPreferences preferences;

  @override
  State<GymReadyApp> createState() => _GymReadyAppState();
}

class _GymReadyAppState extends State<GymReadyApp> {
  late final _appearance = ValueNotifier(
    AppAppearance.values.asNameMap()[widget.preferences.getString(
          _appearanceKey,
        )] ??
        AppAppearance.logoBlue,
  );
  final _lightTheme = buildAppTheme(Brightness.light);
  final _darkTheme = buildAppTheme(Brightness.dark);

  @override
  void dispose() {
    _appearance.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<AppAppearance>(
    valueListenable: _appearance,
    child: _LoginPage(preferences: widget.preferences, appearance: _appearance),
    builder: (context, appearance, home) => MaterialApp(
      title: _appName,
      debugShowCheckedModeBanner: false,
      theme: appearance.palette == null
          ? _lightTheme
          : buildAppTheme(Brightness.light, appearance: appearance),
      darkTheme: _darkTheme,
      themeMode: appearance.themeMode,
      scrollBehavior: const AppScrollBehavior(),
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      supportedLocales: const [Locale('en'), Locale('ko')],
      home: home,
    ),
  );
}

class _Wordmark extends StatelessWidget {
  const _Wordmark({this.large = false});

  final bool large;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final enlarged = MediaQuery.textScalerOf(context).scale(22) > 32;
    final markSize = large ? 60.0 : 28.0;
    final colors = theme.colorScheme;
    final mark = DecoratedBox(
      key: const ValueKey('station-mark'),
      decoration: BoxDecoration(
        color: colors.primaryContainer,
        borderRadius: BorderRadius.circular(large ? 12 : AppLayout.radius),
      ),
      child: CustomPaint(
        size: Size.square(markSize),
        painter: _StationMarkPainter(colors.onPrimaryContainer),
      ),
    );
    final style = switch ((large, enlarged)) {
      (true, true) => theme.textTheme.headlineMedium,
      (true, false) => theme.textTheme.displaySmall,
      (false, true) => theme.textTheme.titleMedium,
      (false, false) => theme.textTheme.titleLarge,
    };
    final name = Text(
      _appName,
      style: style?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -.5),
    );
    if (large) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          mark,
          const SizedBox(height: AppLayout.gap),
          name,
        ],
      );
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        mark,
        const SizedBox(width: 8),
        Flexible(child: name),
      ],
    );
  }
}

class _StationMarkPainter extends CustomPainter {
  const _StationMarkPainter(this.color);

  final Color color;

  // Match the launcher mark's path, with the tighter crop of the wordmark.
  static final _path = Path()
    ..moveTo(76, 28)
    ..lineTo(45, 28)
    ..lineTo(30, 42)
    ..lineTo(30, 52)
    ..lineTo(42, 63)
    ..lineTo(64, 63)
    ..lineTo(64, 68)
    ..lineTo(30, 68)
    ..lineTo(30, 80)
    ..lineTo(63, 80)
    ..lineTo(78, 66)
    ..lineTo(78, 55)
    ..lineTo(66, 45)
    ..lineTo(44, 45)
    ..lineTo(44, 40)
    ..lineTo(76, 40)
    ..close();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.shortestSide / 74);
    canvas.translate(-17, -17);
    canvas.drawPath(_path, Paint()..color = color);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _StationMarkPainter oldDelegate) =>
      color != oldDelegate.color;
}

class _LoginPage extends StatefulWidget {
  const _LoginPage({required this.preferences, required this.appearance});
  final SharedPreferences preferences;
  final ValueNotifier<AppAppearance> appearance;

  @override
  State<_LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<_LoginPage> {
  final _id = TextEditingController();
  final _password = TextEditingController();
  String? _error;

  void _signIn() {
    if (_id.text.trim() != 'user' || _password.text != 'user') {
      setState(() => _error = 'Use the demo ID and password.');
      return;
    }
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => _GymHome(
          preferences: widget.preferences,
          appearance: widget.appearance,
        ),
      ),
    );
  }

  @override
  void dispose() {
    _id.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 40, 24, 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: AutofillGroup(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const _Wordmark(large: true),
                    const SizedBox(height: AppLayout.gap),
                    Text(
                      context.tr(
                        'Plan a workout around the equipment you have.',
                      ),
                    ),
                    const SizedBox(height: AppLayout.section),
                    const Divider(),
                    const SizedBox(height: AppLayout.section),
                    TextFormField(
                      controller: _id,
                      decoration: InputDecoration(
                        labelText: context.tr('User ID'),
                      ),
                      textInputAction: TextInputAction.next,
                      autocorrect: false,
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _password,
                      decoration: InputDecoration(
                        labelText: context.tr('Password'),
                      ),
                      obscureText: true,
                      onFieldSubmitted: (_) => _signIn(),
                    ),
                    if (_error case final error?) ...[
                      const SizedBox(height: 12),
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          context.tr(error),
                          style: TextStyle(color: theme.colorScheme.error),
                        ),
                      ),
                    ],
                    const SizedBox(height: 20),
                    FilledButton(
                      onPressed: _signIn,
                      child: Text(context.tr('Sign in')),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      context.tr('Demo ID and password are both user.'),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GymHome extends StatefulWidget {
  const _GymHome({required this.preferences, required this.appearance});
  final SharedPreferences preferences;
  final ValueNotifier<AppAppearance> appearance;

  @override
  State<_GymHome> createState() => _GymHomeState();
}

class _GymHomeState extends State<_GymHome> {
  late int _selected = widget.preferences.containsKey(ProfilePage.storageKey)
      ? 0
      : 2;

  static const _equipmentKey = 'equipment.v1';
  static const _namedKey = 'equipment.named.v1';
  late List<NamedEquipment> _namedEquipment =
      (widget.preferences.getStringList(_namedKey) ?? [])
          .map(NamedEquipment.fromStorage)
          .toList();
  late Set<Equipment> _equipment = Equipment.values
      .where(
        (item) => (widget.preferences.getStringList(_equipmentKey) ?? [])
            .contains(item.name),
      )
      .toSet();
  bool _savingEquipment = false;
  bool _choosingAppearance = false;

  Future<void> _chooseAppearance() async {
    if (_choosingAppearance) return;
    _choosingAppearance = true;
    final current = widget.appearance.value;
    try {
      final selected = await showDialog<AppAppearance>(
        context: context,
        builder: (context) => SimpleDialog(
          title: Text(context.tr('Appearance')),
          children: [
            for (final appearance in AppAppearance.values)
              SimpleDialogOption(
                onPressed: () => Navigator.of(context).pop(appearance),
                child: Semantics(
                  selected: current == appearance,
                  child: Row(
                    children: [
                      if (appearance.palette case final palette?) ...[
                        Container(
                          width: 20,
                          height: 20,
                          decoration: BoxDecoration(
                            color: palette.tint,
                            border: Border.all(
                              color: Theme.of(context).colorScheme.outline,
                            ),
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                        const SizedBox(width: 12),
                      ],
                      Expanded(child: Text(context.tr(appearance.label))),
                      if (current == appearance) const Icon(Icons.check),
                    ],
                  ),
                ),
              ),
          ],
        ),
      );
      if (selected == null || selected == current || !mounted) return;
      if (!await widget.preferences.setString(_appearanceKey, selected.name)) {
        _showAppearanceSaveError();
        return;
      }
      if (mounted) widget.appearance.value = selected;
    } on Exception {
      _showAppearanceSaveError();
    } finally {
      _choosingAppearance = false;
    }
  }

  void _showAppearanceSaveError() {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          context.tr('Could not save your appearance setting. Try again.'),
        ),
      ),
    );
  }

  void _logOut() {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(
        builder: (_) => _LoginPage(
          preferences: widget.preferences,
          appearance: widget.appearance,
        ),
      ),
      (_) => false,
    );
  }

  Future<void> _setAvailable(Equipment item, bool checked) async {
    final next = {..._equipment};
    if (checked) {
      next.add(item);
    } else {
      next.remove(item);
    }
    await _saveEquipment(
      _equipmentKey,
      next.map((entry) => entry.name).toList(),
      () => _equipment = next,
    );
  }

  Future<void> _setNamed(List<NamedEquipment> next) => _saveEquipment(
    _namedKey,
    next.map((item) => item.toStorage()).toList(),
    () => _namedEquipment = next,
  );

  Future<void> _saveEquipment(
    String key,
    List<String> entries,
    VoidCallback onSaved,
  ) async {
    setState(() => _savingEquipment = true);
    var saved = false;
    try {
      saved = await widget.preferences.setStringList(key, entries);
    } on Exception {
      // Preserve the previous selection and let the user retry.
    }
    if (!mounted) return;
    setState(() {
      _savingEquipment = false;
      if (saved) onSaved();
    });
    if (!saved) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.tr('Could not save your equipment. Try again.'),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final textScaler = MediaQuery.textScalerOf(context);
    final compactLabels =
        MediaQuery.sizeOf(context).width < 370 && textScaler.scale(14) > 19;
    return Scaffold(
      drawer: Drawer(
        child: SafeArea(
          child: ListView(
            primary: false,
            padding: EdgeInsets.zero,
            children: [
              ListTile(
                leading: const Icon(Icons.calendar_month_outlined),
                title: Text(context.tr('Week planner')),
                onTap: () {
                  final navigator = Navigator.of(context);
                  navigator.pop();
                  navigator.push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          WeeklyPlannerPage(preferences: widget.preferences),
                    ),
                  );
                },
              ),
              ListTile(
                leading: const Icon(Icons.contrast),
                title: Text(context.tr('Appearance')),
                onTap: () {
                  Navigator.of(context).pop();
                  _chooseAppearance();
                },
              ),
              const Divider(),
              ListTile(
                leading: const Icon(Icons.logout),
                title: Text(context.tr('Log out')),
                onTap: _logOut,
              ),
            ],
          ),
        ),
      ),
      appBar: AppBar(
        toolbarHeight: textScaler.scale(22) > 32 ? textScaler.scale(54) : null,
        title: const _Wordmark(),
        actions: [
          IconButton(
            tooltip: context.tr('Photo credits'),
            icon: const Icon(Icons.info_outline),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const PhotoCreditsPage()),
            ),
          ),
        ],
      ),
      body: PageFrame(
        child: IndexedStack(
          index: _selected,
          children: [
            ExcludeFocus(
              excluding: _selected != 0,
              child: WorkoutPage(
                available: {
                  ..._equipment,
                  ..._namedEquipment.map((item) => item.match).nonNulls,
                },
              ),
            ),
            ExcludeFocus(
              excluding: _selected != 1,
              child: EquipmentPage(
                available: _equipment,
                named: _namedEquipment,
                onNamedChanged: _savingEquipment ? null : _setNamed,
                onChanged: _savingEquipment ? null : _setAvailable,
              ),
            ),
            ExcludeFocus(
              excluding: _selected != 2,
              child: ProfilePage(
                preferences: widget.preferences,
                onSaved: () => setState(() => _selected = 0),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(
              color: Theme.of(context).colorScheme.outlineVariant,
            ),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.only(top: 1),
          child: NavigationBar(
            labelBehavior: compactLabels
                ? NavigationDestinationLabelBehavior.onlyShowSelected
                : NavigationDestinationLabelBehavior.alwaysShow,
            selectedIndex: _selected,
            onDestinationSelected: (index) => setState(() => _selected = index),
            destinations: [
              NavigationDestination(
                icon: const Icon(Icons.fitness_center_outlined),
                selectedIcon: const Icon(Icons.fitness_center),
                label: context.tr('Workout'),
              ),
              NavigationDestination(
                icon: const Icon(Icons.checklist),
                label: context.tr('Equipment'),
              ),
              NavigationDestination(
                icon: const Icon(Icons.person_outline),
                selectedIcon: const Icon(Icons.person),
                label: context.tr('Profile'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
