import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'app_strings.dart';
import 'app_theme.dart';
import 'commons_photos.dart';
import 'equipment_page.dart';
import 'gemma_routine_ai.dart';
import 'repdb_assets.dart';
import 'repdb_image.dart';
import 'routine.dart';
import 'routine_ai.dart';

class WorkoutPage extends StatefulWidget {
  const WorkoutPage({
    super.key,
    required this.available,
    this.ai = const GemmaRoutineAi(),
  });

  final Set<Equipment> available;
  final RoutineAi ai;

  @override
  State<WorkoutPage> createState() => _WorkoutPageState();
}

class _WorkoutPageState extends State<WorkoutPage>
    with SingleTickerProviderStateMixin {
  static const _revealDuration = Duration(milliseconds: 220);
  static const _swapDuration = Duration(milliseconds: 180);
  static const _exerciseImageSize = 56.0;

  final Set<BodyArea> _areas = {};
  Experience _experience = Experience.beginner;
  int _minutes = 25;
  int? _preferredExerciseCount;
  List<RoutineItem> _routine = [];
  bool _useAi = false;
  bool? _modelReady;
  double? _downloadProgress;
  String? _downloadError;
  bool _buildingAi = false;
  int _routineVersion = 0;
  String? _routineStatus;
  final _routineHeading = GlobalKey();
  final _firstExercise = GlobalKey();
  late final AnimationController _routineFade;

  @override
  void initState() {
    super.initState();
    _routineFade = AnimationController(
      vsync: this,
      duration: _revealDuration,
      value: 1,
    );
  }

  @override
  void dispose() {
    _routineFade.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant WorkoutPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!setEquals(oldWidget.available, widget.available)) _clearRoutine();
  }

  void _update(VoidCallback change) => setState(() {
    change();
    _clearRoutine();
  });

  void _clearRoutine() {
    _routine = [];
    _routineStatus = null;
    _routineVersion++;
  }

  Future<void> _toggleAi(bool enabled) async {
    _update(() {
      _useAi = enabled;
      _downloadError = null;
      if (enabled && _downloadProgress == null) _modelReady = null;
    });
    if (!enabled || _downloadProgress != null) return;
    var ready = false;
    try {
      ready = await widget.ai.hasModel();
    } catch (_) {
      // A model check can fail if the device's app storage is unavailable.
    }
    if (mounted) setState(() => _modelReady = ready);
  }

  Future<void> _downloadModel() async {
    setState(() {
      _downloadProgress = 0;
      _downloadError = null;
    });
    try {
      await widget.ai.downloadModel((progress) {
        if (mounted) setState(() => _downloadProgress = progress);
      });
      if (mounted) setState(() => _modelReady = true);
    } catch (_) {
      if (mounted) {
        setState(() {
          _downloadError =
              'Download failed. Try again or use the regular builder.';
          _modelReady = false;
        });
      }
    } finally {
      if (mounted) setState(() => _downloadProgress = null);
    }
  }

  List<RoutineItem> _buildBaseline({int? exerciseCount}) => buildRoutine(
    areas: _areas,
    available: widget.available,
    minutes: _minutes,
    experience: _experience,
    exerciseCount: exerciseCount,
  );

  Future<void> _buildRoutine() async {
    if (_useAi && _buildingAi) return;
    final baseline = _buildBaseline(exerciseCount: _preferredExerciseCount);
    if (!_useAi || _modelReady != true) {
      _showRoutine(
        baseline,
        status: _useAi
            ? 'Gemma is unavailable. Used the regular builder.'
            : null,
      );
      return;
    }

    setState(() {
      _clearRoutine();
      _buildingAi = true;
    });
    final version = _routineVersion;
    List<RoutineItem>? result;
    try {
      result = await chooseAiRoutine(
        baseline: baseline,
        available: widget.available,
        minutes: _minutes,
        experience: _experience,
        generate: widget.ai.generate,
      ).timeout(const Duration(seconds: 75));
    } catch (error) {
      if (kDebugMode) debugPrint('Gemma routine failed: $error');
    }
    if (!mounted) return;
    setState(() => _buildingAi = false);
    if (version != _routineVersion) return;
    _showRoutine(
      result ?? baseline,
      status: result == null
          ? 'Gemma could not finish. Used the regular builder.'
          : 'Exercise choices by Gemma',
      fromAi: true,
    );
  }

  void _showRoutine(
    List<RoutineItem> routine, {
    String? status,
    bool fromAi = false,
  }) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (fromAi && !reduceMotion) {
      _routineFade.forward(from: 0);
    } else {
      _routineFade.value = 1;
    }
    setState(() {
      _routine = routine;
      _routineStatus = status;
    });
    final version = _routineVersion;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || version != _routineVersion) return;
      final target = (fromAi ? _firstExercise : _routineHeading).currentContext;
      if (target != null) {
        Scrollable.ensureVisible(
          target,
          alignment: fromAi ? .16 : 0,
          duration: reduceMotion ? Duration.zero : _revealDuration,
          curve: Curves.easeOut,
        );
      }
    });
  }

  List<Exercise> _alternatives(RoutineItem item) => item.movement.options
      .where(
        (option) =>
            option.isAvailable(widget.available) &&
            !_routine.any((entry) => entry.exercise.name == option.name),
      )
      .toList();

  Future<void> _swap(int index, List<Exercise> alternatives) async {
    final item = _routine[index];
    ModalRoute<Exercise>? sheet;
    final replacement = await showModalBottomSheet<Exercise>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) {
        sheet = ModalRoute.of<Exercise>(context);
        return SafeArea(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: AppLayout.gap),
                child: Text(
                  context.tr('Choose a replacement'),
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              for (final option in alternatives)
                ListTile(
                  title: Text(context.tr(option.name)),
                  subtitle: Text(_equipmentLabel(context, option)),
                  onTap: () => Navigator.pop(context, option),
                ),
            ],
          ),
        );
      },
    );
    if (replacement == null) return;
    await sheet?.completed;
    if (!mounted || index >= _routine.length || _routine[index] != item) {
      return;
    }
    setState(() => _routine[index] = RoutineItem(item.movement, replacement));
  }

  String _equipmentLabel(BuildContext context, Exercise exercise) =>
      exercise.equipment.isEmpty
      ? context.tr('Bodyweight')
      : exercise.equipment.map((entry) => context.tr(entry.label)).join(' + ');

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      primary: false,
      slivers: [
        SliverPadding(
          padding: _routine.isEmpty
              ? AppLayout.pagePadding
              : AppLayout.pagePadding.copyWith(bottom: 0),
          sliver: _workoutOptions(context),
        ),
        if (_routine.isNotEmpty) _routineResults(context),
      ],
    );
  }

  Widget _workoutOptions(BuildContext context) {
    final theme = Theme.of(context);
    final areaCount = _areas.length;
    final equipmentCount = widget.available.length;
    return SliverList.list(
      children: [
        Semantics(
          header: true,
          child: Text(
            context.tr('Build a workout'),
            style: theme.textTheme.headlineMedium,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          equipmentCount == 0
              ? context.tr('Bodyweight only. Add gear in Equipment anytime.')
              : context.tr(
                  equipmentCount == 1
                      ? '{count} equipment type available'
                      : '{count} equipment types available',
                  {'count': equipmentCount},
                ),
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: AppLayout.gap),
        const Divider(),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              context.tr('Target areas'),
              style: theme.textTheme.titleMedium,
            ),
            TextButton(
              onPressed: () => _update(() {
                _areas
                  ..clear()
                  ..addAll(fullBodyAreas);
              }),
              child: Text(context.tr('Full body')),
            ),
          ],
        ),
        Text(
          context.tr('Choose {min}–{max} areas. {count} selected.', {
            'min': minTargetAreas,
            'max': maxTargetAreas,
            'count': areaCount,
          }),
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 4),
        LayoutBuilder(
          builder: (context, constraints) {
            const gap = 8.0;
            final labels = [
              for (final area in BodyArea.values) context.tr(area.label),
            ];
            final widestLabel = labels
                .map(
                  (label) => TextPainter.computeWidth(
                    text: TextSpan(
                      text: label,
                      style: theme.textTheme.labelLarge,
                    ),
                    textDirection: Directionality.of(context),
                    textScaler: MediaQuery.textScalerOf(context),
                    maxLines: 1,
                  ),
                )
                .reduce((first, second) => first > second ? first : second);
            // Keep enough space for the checkmark without moving the controls.
            final minWidth = widestLabel + 52;
            final columns = ((constraints.maxWidth + gap) / (minWidth + gap))
                .floor()
                .clamp(1, 3);
            final width =
                (constraints.maxWidth - gap * (columns - 1)) / columns;
            return Wrap(
              spacing: gap,
              children: [
                for (final (index, area) in BodyArea.values.indexed)
                  SizedBox(
                    width: width,
                    child: FilterChip(
                      label: Align(
                        heightFactor: 1,
                        child: Text(labels[index], textAlign: TextAlign.center),
                      ),
                      selected: _areas.contains(area),
                      onSelected:
                          _areas.contains(area) || areaCount < maxTargetAreas
                          ? (selected) => _update(() {
                              if (selected) {
                                _areas.add(area);
                              } else {
                                _areas.remove(area);
                              }
                            })
                          : null,
                    ),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 16),
        Text(context.tr('Experience'), style: theme.textTheme.titleMedium),
        const SizedBox(height: 4),
        Wrap(
          spacing: 8,
          children: [
            for (final level in Experience.values)
              ChoiceChip(
                label: Text(context.tr(level.label)),
                selected: _experience == level,
                onSelected: (selected) {
                  if (selected) _update(() => _experience = level);
                },
              ),
          ],
        ),
        const SizedBox(height: 16),
        Text(context.tr('Time limit'), style: theme.textTheme.titleMedium),
        const SizedBox(height: 4),
        Wrap(
          spacing: 8,
          children: [
            for (final minutes in routineTimeLimits)
              ChoiceChip(
                label: Text(switch (minutes) {
                  60 => context.tr('1 hour'),
                  120 => context.tr('2 hours'),
                  _ => context.tr('{minutes} min', {'minutes': minutes}),
                }),
                selected: _minutes == minutes,
                onSelected: (selected) {
                  if (selected) _update(() => _minutes = minutes);
                },
              ),
          ],
        ),
        if (areaCount >= minTargetAreas) ...[
          const SizedBox(height: 12),
          _exerciseCountPicker(context),
        ],
        const SizedBox(height: AppLayout.gap),
        const Divider(),
        const SizedBox(height: 4),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(context.tr('Use AI')),
          subtitle: Text(
            context.tr(
              widget.ai.supported
                  ? 'Choose exercises with on-device Gemma.'
                  : 'Gemma requires a compatible 64-bit device.',
            ),
          ),
          value: _useAi,
          onChanged: widget.ai.supported ? _toggleAi : null,
        ),
        if (_useAi) ...[
          if (_downloadProgress case final progress?) ...[
            LinearProgressIndicator(value: progress),
            Text(
              context.tr('Downloading Gemma · {progress}%', {
                'progress': (progress * 100).round(),
              }),
            ),
          ] else if (_modelReady == null)
            Text(context.tr('Checking for a downloaded model…'))
          else if (_modelReady == false)
            OutlinedButton.icon(
              onPressed: _downloadModel,
              icon: const Icon(Icons.download_outlined),
              label: Text(context.tr('Download Gemma · 2.4 GiB')),
            ),
          if (_downloadError case final error?)
            Text(
              context.tr(error),
              style: TextStyle(color: theme.colorScheme.error),
            ),
        ],
        const SizedBox(height: 12),
        _buildButton(context),
      ],
    );
  }

  Widget _exerciseCountPicker(BuildContext context) {
    final maximum = _buildBaseline().length;
    final minimum = _areas.length;
    final count = (_preferredExerciseCount ?? maximum).clamp(minimum, maximum);
    final localizations = MaterialLocalizations.of(context);
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                context.tr('Number of exercises'),
                style: theme.textTheme.titleMedium,
              ),
            ),
            IconButton(
              tooltip: context.tr('Fewer exercises'),
              onPressed: count > minimum
                  ? () => _update(() => _preferredExerciseCount = count - 1)
                  : null,
              icon: const Icon(Icons.remove),
            ),
            Semantics(
              liveRegion: true,
              child: Text(
                localizations.formatDecimal(count),
                style: theme.textTheme.titleLarge,
                semanticsLabel: context.tr('{count} exercises selected', {
                  'count': localizations.formatDecimal(count),
                }),
              ),
            ),
            IconButton(
              tooltip: context.tr('More exercises'),
              onPressed: count < maximum
                  ? () => _update(() => _preferredExerciseCount = count + 1)
                  : null,
              icon: const Icon(Icons.add),
            ),
          ],
        ),
        Text(
          context.tr('Up to {count} for this workout', {
            'count': localizations.formatDecimal(maximum),
          }),
          style: theme.textTheme.bodySmall,
        ),
      ],
    );
  }

  Widget _buildButton(BuildContext context) {
    final building = _useAi && _buildingAi;
    final colors = Theme.of(context).colorScheme;
    return FilledButton(
      onPressed: _areas.length >= minTargetAreas && !building
          ? _buildRoutine
          : null,
      style: building
          ? FilledButton.styleFrom(
              disabledBackgroundColor: colors.primaryContainer,
              disabledForegroundColor: colors.onPrimaryContainer,
            )
          : null,
      child: building
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ExcludeSemantics(
                  child: SizedBox.square(
                    dimension: 18,
                    child: MediaQuery.disableAnimationsOf(context)
                        ? Icon(
                            Icons.hourglass_top,
                            color: colors.onPrimaryContainer,
                            size: 18,
                          )
                        : CircularProgressIndicator(
                            strokeWidth: 2,
                            color: colors.onPrimaryContainer,
                          ),
                  ),
                ),
                const SizedBox(width: 12),
                Flexible(
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      context.tr('Building your routine…'),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ],
            )
          : Text(context.tr('Build routine')),
    );
  }

  Widget _routineResults(BuildContext context) {
    final theme = Theme.of(context);
    final areaCount = _areas.length;
    final sets = setsPerExercise(_minutes, _experience, areaCount: areaCount);
    return SliverPadding(
      padding: AppLayout.pagePadding.copyWith(top: 0),
      sliver: SliverFadeTransition(
        opacity: _routineFade,
        alwaysIncludeSemantics: true,
        sliver: SliverMainAxisGroup(
          slivers: [
            // Keep the first exercise laid out as a scroll target even when
            // the user scrolls back up while Gemma is building the routine.
            SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 16),
                  const Divider(),
                  const SizedBox(height: 8),
                  Text(
                    context.tr('Your routine'),
                    key: _routineHeading,
                    style: theme.textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 4),
                  if (_routineStatus case final status?)
                    Text(context.tr(status)),
                  Text(
                    context.tr(
                      '{count} exercises · {sets} sets each · {rest}s rest between sets',
                      {
                        'count': _routine.length,
                        'sets': sets,
                        'rest': restBetweenSets(_minutes, _experience),
                      },
                    ),
                  ),
                  if (_minutes >= 60)
                    Text(
                      context.tr('Estimated workout time: {minutes} min', {
                        'minutes':
                            (_routine.length *
                                    secondsPerExercise(
                                      _minutes,
                                      _experience,
                                      areaCount: areaCount,
                                    ) /
                                    60)
                                .round(),
                      }),
                    ),
                  const SizedBox(height: 12),
                  const Divider(),
                  KeyedSubtree(
                    key: _firstExercise,
                    child: _exerciseTile(0, _routine.first),
                  ),
                ],
              ),
            ),
            SliverList.builder(
              itemCount: _routine.length - 1,
              itemBuilder: (context, index) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Divider(),
                  _exerciseTile(index + 1, _routine[index + 1]),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _exerciseTile(int index, RoutineItem item) {
    final exercise = item.exercise;
    final photo = exercise.photo;
    final alternatives = _alternatives(item);
    final current = RepDbImageChoice(
      key: ValueKey(exercise.name),
      asset: repDbAsset('flat', repDbExerciseImages[exercise.name]),
      builder: (context, illustration) => _exerciseTileContent(
        item.movement.area,
        exercise,
        leading: illustration == null && photo == null
            ? null
            : _exercisePhoto(exercise.name, photo, illustration),
        trailing: alternatives.isEmpty
            ? null
            : IconButton(
                tooltip: context.tr('Swap {name}', {
                  'name': context.tr(exercise.name),
                }),
                icon: const Icon(Icons.swap_horiz),
                onPressed: () => _swap(index, alternatives),
              ),
      ),
    );

    // Size the slot for any of its available exercises, including longer
    // translated labels, without loading offstage photos or moving other rows.
    return IndexedStack(
      alignment: Alignment.topCenter,
      children: [
        if (MediaQuery.disableAnimationsOf(context))
          current
        else
          AnimatedSwitcher(
            duration: _swapDuration,
            layoutBuilder: _swapLayout,
            child: current,
          ),
        for (final option in item.movement.options)
          if (option.isAvailable(widget.available))
            _exerciseTileContent(
              item.movement.area,
              option,
              leading:
                  option.photo != null ||
                      repDbExerciseImages.containsKey(option.name)
                  ? const SizedBox.square(dimension: _exerciseImageSize)
                  : null,
              trailing: const IconButton(
                onPressed: null,
                icon: Icon(Icons.swap_horiz),
              ),
            ),
      ],
    );
  }

  static Widget _swapLayout(Widget? current, List<Widget> outgoing) => Stack(
    alignment: Alignment.topCenter,
    children: [
      for (final child in outgoing)
        ExcludeSemantics(
          key: child.key,
          child: ExcludeFocus(child: IgnorePointer(child: child)),
        ),
      ?current,
    ],
  );

  Widget _exerciseTileContent(
    BodyArea area,
    Exercise exercise, {
    Widget? leading,
    Widget? trailing,
  }) {
    final reps = context.tr('{min}–{max} reps', {
      'min': _experience.minReps,
      'max': _experience.maxReps,
    });
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: leading,
      title: Text(context.tr(exercise.name)),
      subtitle: Text(
        '${context.tr(area.label)} · ${_equipmentLabel(context, exercise)}\n'
        '${exercise.perSide ? context.tr('{reps} per side', {'reps': reps}) : reps}',
      ),
      isThreeLine: true,
      trailing: trailing,
    );
  }

  Widget _exercisePhoto(
    String name,
    CommonsPhoto? photo,
    String? illustration,
  ) {
    final radius = BorderRadius.circular(AppLayout.radius);
    return Tooltip(
      message: context.tr('View {name} photo', {'name': context.tr(name)}),
      child: InkWell(
        borderRadius: radius,
        onTap: () => showDialog<void>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(context.tr(name)),
            scrollable: true,
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Image.asset(
                  illustration ?? photo!.assetPath,
                  width: 340,
                  cacheWidth: illustration == null ? 960 : 512,
                ),
                const SizedBox(height: 12),
                if (illustration != null)
                  const RepDbCredit()
                else
                  SelectableText(photo!.credit),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(context.tr('Close')),
              ),
            ],
          ),
        ),
        child: illustration == null
            ? CommonsThumbnail(photo!, size: _exerciseImageSize)
            : ClipRRect(
                borderRadius: radius,
                child: Image.asset(
                  illustration,
                  width: _exerciseImageSize,
                  height: _exerciseImageSize,
                  cacheWidth: 168,
                  fit: BoxFit.contain,
                ),
              ),
      ),
    );
  }
}
