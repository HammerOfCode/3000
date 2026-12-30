import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_strings.dart';
import 'app_theme.dart';
import 'gym_membership.dart';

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

class _WeeklyPlannerPageState extends State<WeeklyPlannerPage>
    with TickerProviderStateMixin {
  static const _dailyVisitLimit = 2;
  static const _membershipKey = 'planner.membership.v1';

  final _records = <String, _GymDay>{};
  late final AnimationController _monthSlide;
  late final AnimationController _visitHighlight;
  late DateTime _selected = _today;
  late DateTime _month = _firstOfMonth(_selected);
  (DateTime month, DateTime selected)? _outgoingMonth;
  DateTime? _highlightedDay;
  late GymMembership? _membership = GymMembership.decode(
    widget.preferences.getString(_membershipKey),
  );
  DateTime get _today => _moveDays(widget.today ?? DateTime.now(), 0);
  bool _saving = false;
  bool _editingMembership = false;

  @override
  void initState() {
    super.initState();
    _monthSlide =
        AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 240),
        )..addStatusListener((status) {
          if (status == AnimationStatus.completed) {
            setState(() => _outgoingMonth = null);
          }
        });
    _visitHighlight = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    );
  }

  @override
  void dispose() {
    _monthSlide.dispose();
    _visitHighlight.dispose();
    super.dispose();
  }

  String _storageKey(DateTime date) => 'planner.day.v1.${_dateKey(date)}';

  _GymDay _record(DateTime date) => _records.putIfAbsent(
    _dateKey(date),
    () => _GymDay.read(widget.preferences.getString(_storageKey(date))),
  );

  Future<void> _save(_GymDay next) async {
    if (_saving) return;
    final date = _selected;
    setState(() => _saving = true);
    final saved = await _writeRecord(_storageKey(date), next.encode());
    if (!mounted) return;
    final highlightVisit =
        saved &&
        next.visits > _record(date).visits &&
        !MediaQuery.disableAnimationsOf(context);
    setState(() {
      _saving = false;
      if (saved) _records[_dateKey(date)] = next;
      if (highlightVisit) _highlightedDay = date;
    });
    if (highlightVisit) _visitHighlight.forward(from: 0);
    if (!saved) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.tr('Could not save this day. Try again.')),
        ),
      );
    }
  }

  Future<bool> _writeRecord(String key, String value) async {
    try {
      if (await widget.preferences.setString(key, value)) return true;
    } on Exception {
      // Refresh the cache after a failed write.
    }
    try {
      await widget.preferences.reload();
    } on Exception {
      // Keep the last displayed record if the cache cannot be refreshed.
    }
    return false;
  }

  void _showDate(DateTime date) {
    final month = _firstOfMonth(date);
    final monthChanged = month != _month;
    final slide = monthChanged && !MediaQuery.disableAnimationsOf(context);
    setState(() {
      if (monthChanged) _outgoingMonth = slide ? (_month, _selected) : null;
      _month = month;
      _selected = _moveDays(date, 0);
    });
    if (slide) _monthSlide.forward(from: 0);
  }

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

  Future<void> _editMembership() async {
    if (_editingMembership) return;
    _editingMembership = true;
    try {
      final membership = await showDialog<GymMembership>(
        context: context,
        builder: (_) =>
            MembershipDialog(today: _today, membership: _membership),
      );
      if (!mounted || membership == null) return;
      final saved = await _writeRecord(_membershipKey, membership.encode());
      if (!mounted) return;
      if (saved) {
        setState(() => _membership = membership);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(context.tr('Could not save membership. Try again.')),
          ),
        );
      }
    } finally {
      _editingMembership = false;
    }
  }

  String _membershipStatus(
    GymMembership membership,
    DateTime today,
    MaterialLocalizations dates,
  ) {
    if (today.isBefore(membership.start)) {
      return context.tr('Starts {date}', {
        'date': dates.formatShortDate(membership.start),
      });
    }
    final remaining = membership.daysUntilEnd(today);
    return switch (remaining) {
      < 0 => context.tr('Expired'),
      0 => context.tr('Ends today'),
      1 => context.tr('1 day left'),
      _ => context.tr('{count} days left', {
        'count': dates.formatDecimal(remaining),
      }),
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dates = MaterialLocalizations.of(context);
    final today = _today;
    final selectedWeek = _monday(_selected);
    var total = 0;
    for (var day = 0; day < DateTime.daysPerWeek; day++) {
      total += _record(_moveDays(selectedWeek, day)).visits;
    }
    final daysInMonth = DateTime(_month.year, _month.month + 1, 0).day;
    var daysAttended = 0;
    for (var day = 0; day < daysInMonth; day++) {
      if (_record(_moveDays(_month, day)).visits > 0) daysAttended++;
    }
    final selected = _record(_selected);
    final futureDay = _selected.isAfter(today);
    final atVisitLimit = selected.visits >= _dailyVisitLimit;
    final membership = _membership;
    final expiry = membership?.end;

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
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.card_membership_outlined),
              title: Text(
                context.tr(
                  membership == null ? 'Add membership' : 'Membership',
                ),
              ),
              subtitle: membership == null
                  ? null
                  : Text(
                      '${context.tr('Ends {date}', {'date': dates.formatShortDate(membership.end)})}\n'
                      '${_membershipStatus(membership, today, dates)}',
                    ),
              isThreeLine: membership != null,
              trailing: Icon(
                membership == null ? Icons.add : Icons.chevron_right,
              ),
              onTap: _editMembership,
            ),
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
            Semantics(
              liveRegion: true,
              child: Text(
                context.tr(
                  daysAttended == 1
                      ? '{count} day attended'
                      : '{count} days attended',
                  {'count': dates.formatDecimal(daysAttended)},
                ),
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium,
              ),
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
            _calendar(expiry),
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
                    if (_selected == expiry)
                      Text(context.tr('Membership ends on this date.')),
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
                          dates.formatDecimal(selected.visits),
                          style: theme.textTheme.titleLarge,
                        ),
                        const SizedBox(width: 8),
                        IconButton.filledTonal(
                          tooltip: context.tr('Log a visit'),
                          onPressed: _saving || futureDay || atVisitLimit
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
                      Text(context.tr('Log visits on or after this date.'))
                    else if (atVisitLimit)
                      Text(context.tr('Daily visit limit reached.')),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _calendar(DateTime? expiry) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final current = _monthGrid(
      _month,
      _selected,
      expiry,
      highlight: reduceMotion ? null : _highlightedDay,
    );
    final outgoing = _outgoingMonth;
    if (reduceMotion || outgoing == null) return current;

    final (previousMonth, previousSelection) = outgoing;
    final direction = _month.isAfter(previousMonth) ? 1.0 : -1.0;
    final distance = Offset(direction, 0);
    final progress = _monthSlide.drive(
      CurveTween(curve: Curves.easeInOutCubic),
    );
    return ClipRect(
      child: Stack(
        alignment: Alignment.topCenter,
        children: [
          ExcludeFocus(
            child: ExcludeSemantics(
              child: IgnorePointer(
                child: SlideTransition(
                  position: Tween(
                    begin: Offset.zero,
                    end: distance,
                  ).animate(progress),
                  textDirection: Directionality.of(context),
                  child: _monthGrid(previousMonth, previousSelection, expiry),
                ),
              ),
            ),
          ),
          SlideTransition(
            position: Tween(
              begin: -distance,
              end: Offset.zero,
            ).animate(progress),
            textDirection: Directionality.of(context),
            child: current,
          ),
        ],
      ),
    );
  }

  Widget _monthGrid(
    DateTime month,
    DateTime selected,
    DateTime? expiry, {
    DateTime? highlight,
  }) {
    final lastWeek = _monday(DateTime(month.year, month.month + 1, 0));
    return Column(
      key: ValueKey(month),
      children: [
        for (
          var week = _monday(month);
          !week.isAfter(lastWeek);
          week = _moveDays(week, DateTime.daysPerWeek)
        )
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var day = 0; day < DateTime.daysPerWeek; day++)
                Expanded(
                  child: _calendarDay(
                    _moveDays(week, day),
                    month: month,
                    selected: selected,
                    expiry: expiry,
                    highlight: highlight,
                  ),
                ),
            ],
          ),
      ],
    );
  }

  Widget _calendarDay(
    DateTime date, {
    required DateTime month,
    required DateTime selected,
    DateTime? expiry,
    DateTime? highlight,
  }) {
    final dates = MaterialLocalizations.of(context);
    final theme = Theme.of(context);
    final record = _record(date);
    final isSelected = date == selected;
    final inMonth = date.month == month.month;
    final isExpiry = date == expiry;
    final colors = theme.colorScheme;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppLayout.radius),
      side: isSelected || date == _today
          ? BorderSide(color: colors.primary, width: isSelected ? 2 : 1)
          : BorderSide.none,
    );
    final cell = Material(
      shape: shape,
      color: isSelected ? colors.primaryContainer : Colors.transparent,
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
                    color: isSelected
                        ? colors.onPrimaryContainer
                        : inMonth
                        ? colors.onSurface
                        : colors.onSurfaceVariant,
                    fontWeight: inMonth ? FontWeight.w700 : FontWeight.w400,
                  ),
                ),
                ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: MediaQuery.textScalerOf(context).scale(13) * 1.3,
                  ),
                  child: Wrap(
                    alignment: WrapAlignment.center,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (record.planned)
                        const Icon(Icons.event_available, size: 13),
                      if (isExpiry)
                        Icon(
                          Icons.flag_outlined,
                          size: 13,
                          color: colors.primary,
                        ),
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
    );
    return Semantics(
      key: ValueKey(_dateKey(date)),
      button: true,
      selected: isSelected,
      label: [
        dates.formatFullDate(date),
        if (record.planned) context.tr('planned gym day'),
        if (isExpiry) context.tr('Membership ends on this date.'),
        context.tr(record.visits == 1 ? '{count} visit' : '{count} visits', {
          'count': dates.formatDecimal(record.visits),
        }),
      ].join(', '),
      child: date == highlight
          ? AnimatedBuilder(
              animation: _visitHighlight,
              child: cell,
              builder: (context, child) => DecoratedBox(
                position: DecorationPosition.foreground,
                decoration: ShapeDecoration(
                  shape: shape.copyWith(
                    side: BorderSide(
                      color: colors.primary.withValues(
                        alpha:
                            1 - Curves.easeIn.transform(_visitHighlight.value),
                      ),
                      width: 4,
                    ),
                  ),
                ),
                child: child,
              ),
            )
          : cell,
    );
  }
}
