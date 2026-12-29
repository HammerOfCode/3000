import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_strings.dart';
import 'app_theme.dart';

class WeeklyPlannerPage extends StatefulWidget {
  const WeeklyPlannerPage({super.key, required this.preferences, this.today});

  final SharedPreferences preferences;
  final DateTime? today;

  @override
  State<WeeklyPlannerPage> createState() => _WeeklyPlannerPageState();
}

DateTime _moveDays(DateTime date, int offset) =>
    DateTime(date.year, date.month, date.day + offset);

DateTime _monday(DateTime date) =>
    _moveDays(date, DateTime.monday - date.weekday);

DateTime _firstOfMonth(DateTime date) => DateTime(date.year, date.month);

String _dateKey(DateTime date) => date.toIso8601String().split('T').first;

class _GymDay {
  const _GymDay({this.planned = false, this.visits = 0});

  factory _GymDay.read(String? value) {
    if (value != null) {
      try {
        final data = jsonDecode(value);
        if (data case {
          'planned': final bool planned,
          'visits': final int visits,
        } when visits >= 0) {
          return _GymDay(planned: planned, visits: visits);
        }
      } on FormatException {
        // An unreadable record should not prevent the rest of the week loading.
      }
    }
    return const _GymDay();
  }

  final bool planned;
  final int visits;

  String encode() => jsonEncode({'planned': planned, 'visits': visits});
}

class _WeeklyPlannerPageState extends State<WeeklyPlannerPage> {
  final _records = <String, _GymDay>{};
  late DateTime _selected = _today;
  late DateTime _month = _firstOfMonth(_selected);
  DateTime get _today => _moveDays(widget.today ?? DateTime.now(), 0);
  bool _saving = false;

  String _storageKey(DateTime date) => 'planner.day.v1.${_dateKey(date)}';

  _GymDay _record(DateTime date) => _records.putIfAbsent(
    _dateKey(date),
    () => _GymDay.read(widget.preferences.getString(_storageKey(date))),
  );

  Future<void> _save(_GymDay next) async {
    if (_saving) return;
    final date = _selected;
    setState(() => _saving = true);
    var saved = false;
    try {
      saved = await widget.preferences.setString(
        _storageKey(date),
        next.encode(),
      );
    } on Exception {
      // Keep the displayed record until the write succeeds.
    }
    if (!saved) {
      try {
        await widget.preferences.reload();
      } on Exception {
        // The last displayed record is still available on this page.
      }
    }
    if (!mounted) return;
    setState(() {
      _saving = false;
      if (saved) _records[_dateKey(date)] = next;
    });
    if (!saved) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.tr('Could not save this day. Try again.')),
        ),
      );
    }
  }

  void _showDate(DateTime date) => setState(() {
    _month = _firstOfMonth(date);
    _selected = _moveDays(date, 0);
  });

  void _changeMonth(int offset) {
    final next = DateTime(_month.year, _month.month + offset);
    _showDate(next == _firstOfMonth(_today) ? _today : next);
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selected,
      firstDate: DateTime(_selected.year - 100),
      lastDate: DateTime(_selected.year + 100, 12, 31),
    );
    if (mounted && picked != null) _showDate(picked);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dates = MaterialLocalizations.of(context);
    final today = _today;
    final selectedWeek = _monday(_selected);
    final firstWeek = _monday(_month);
    final lastWeek = _monday(DateTime(_month.year, _month.month + 1, 0));
    var total = 0;
    for (var day = 0; day < DateTime.daysPerWeek; day++) {
      total += _record(_moveDays(selectedWeek, day)).visits;
    }
    final selected = _record(_selected);
    final futureDay = _selected.isAfter(today);

    return Scaffold(
      appBar: AppBar(title: Text(context.tr('Week planner'))),
      body: PageFrame(
        child: ListView(
          padding: AppLayout.pagePadding,
          children: [
            Row(
              children: [
                Expanded(
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      context.tr(
                        total == 1
                            ? '{count} visit this week'
                            : '{count} visits this week',
                        {'count': dates.formatDecimal(total)},
                      ),
                      style: theme.textTheme.titleLarge,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => _showDate(today),
                  child: Text(context.tr('Today')),
                ),
              ],
            ),
            const SizedBox(height: AppLayout.gap),
            const Divider(),
            Row(
              children: [
                IconButton(
                  tooltip: context.tr('Previous month'),
                  icon: const Icon(Icons.chevron_left),
                  onPressed: () => _changeMonth(-1),
                ),
                Expanded(
                  child: TextButton(
                    onPressed: _pickDate,
                    child: Text(
                      dates.formatMonthYear(_month),
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: context.tr('Next month'),
                  icon: const Icon(Icons.chevron_right),
                  onPressed: () => _changeMonth(1),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ExcludeSemantics(
              child: Row(
                children: [
                  for (var day = 0; day < DateTime.daysPerWeek; day++)
                    Expanded(
                      child: Text(
                        dates.narrowWeekdays[(day + 1) % DateTime.daysPerWeek],
                        textAlign: TextAlign.center,
                        style: theme.textTheme.labelMedium,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Column(
              children: [
                for (
                  var week = firstWeek;
                  !week.isAfter(lastWeek);
                  week = _moveDays(week, DateTime.daysPerWeek)
                )
                  Row(
                    children: [
                      for (var day = 0; day < DateTime.daysPerWeek; day++)
                        Expanded(child: _calendarDay(_moveDays(week, day))),
                    ],
                  ),
              ],
            ),
            const SizedBox(height: AppLayout.gap),
            const Divider(),
            const SizedBox(height: AppLayout.gap),
            Material(
              color: theme.colorScheme.surfaceContainerLow,
              child: Padding(
                padding: const EdgeInsets.all(AppLayout.gap),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      dates.formatFullDate(_selected),
                      style: theme.textTheme.titleMedium,
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(context.tr('Plan gym day')),
                      value: selected.planned,
                      onChanged: _saving
                          ? null
                          : (planned) => _save(
                              _GymDay(
                                planned: planned,
                                visits: selected.visits,
                              ),
                            ),
                    ),
                    const Divider(),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            context.tr('Visits'),
                            style: theme.textTheme.titleMedium,
                          ),
                        ),
                        IconButton(
                          tooltip: context.tr('Remove a visit'),
                          onPressed: _saving || selected.visits == 0
                              ? null
                              : () => _save(
                                  _GymDay(
                                    planned: selected.planned,
                                    visits: selected.visits - 1,
                                  ),
                                ),
                          icon: const Icon(Icons.remove),
                        ),
                        Text(
                          '${selected.visits}',
                          style: theme.textTheme.titleLarge,
                        ),
                        const SizedBox(width: 8),
                        IconButton.filledTonal(
                          tooltip: context.tr('Log a visit'),
                          onPressed: _saving || futureDay
                              ? null
                              : () => _save(
                                  _GymDay(
                                    planned: selected.planned,
                                    visits: selected.visits + 1,
                                  ),
                                ),
                          icon: const Icon(Icons.add),
                        ),
                      ],
                    ),
                    if (futureDay)
                      Text(context.tr('Log visits on or after this date.')),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _calendarDay(DateTime date) {
    final dates = MaterialLocalizations.of(context);
    final theme = Theme.of(context);
    final record = _record(date);
    final selected = date == _selected;
    final inMonth = date.month == _month.month;
    final colors = theme.colorScheme;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppLayout.radius),
      side: selected || date == _today
          ? BorderSide(color: colors.primary, width: selected ? 2 : 1)
          : BorderSide.none,
    );
    return Semantics(
      key: ValueKey(_dateKey(date)),
      button: true,
      selected: selected,
      label:
          '${dates.formatFullDate(date)}${record.planned ? ', ${context.tr('planned gym day')}' : ''}, '
          '${context.tr(record.visits == 1 ? '{count} visit' : '{count} visits', {'count': dates.formatDecimal(record.visits)})}',
      child: Material(
        shape: shape,
        color: selected ? colors.primaryContainer : Colors.transparent,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => setState(() => _selected = date),
          child: ExcludeSemantics(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(
                children: [
                  Text(
                    dates.formatDecimal(date.day),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: selected
                          ? colors.onPrimaryContainer
                          : inMonth
                          ? colors.onSurface
                          : colors.onSurfaceVariant,
                      fontWeight: inMonth ? FontWeight.w700 : FontWeight.w400,
                    ),
                  ),
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight:
                          MediaQuery.textScalerOf(context).scale(13) * 1.3,
                    ),
                    child: Wrap(
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (record.planned)
                          const Icon(Icons.event_available, size: 13),
                        if (record.visits > 0)
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              dates.formatDecimal(record.visits),
                              style: theme.textTheme.labelSmall,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
