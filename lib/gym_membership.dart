import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'app_strings.dart';
import 'app_theme.dart';

class GymMembership {
  const GymMembership({required this.start, required this.months});

  final DateTime start;
  final int months;

  DateTime get end {
    final month = DateTime(start.year, start.month + months);
    final lastDay = DateTime(month.year, month.month + 1, 0).day;
    return DateTime(month.year, month.month, math.min(start.day, lastDay));
  }

  int daysUntilEnd(DateTime today) {
    final expiry = end;
    return DateTime.utc(
      expiry.year,
      expiry.month,
      expiry.day,
    ).difference(DateTime.utc(today.year, today.month, today.day)).inDays;
  }

  static bool supportsTerm(DateTime start, int months) =>
      months > 0 && months <= (9999 - start.year) * 12 + 12 - start.month;

  static GymMembership? decode(String? value) {
    if (value == null) return null;
    try {
      if (jsonDecode(value) case {
        'start': final String date,
        'months': final int months,
      }) {
        final start = DateTime.tryParse(date);
        if (start != null &&
            start.year >= 1 &&
            date == _dateKey(start) &&
            supportsTerm(start, months)) {
          return GymMembership(start: start, months: months);
        }
      }
    } on FormatException {
      return null;
    }
    return null;
  }

  String encode() => jsonEncode({'start': _dateKey(start), 'months': months});

  static String _dateKey(DateTime date) =>
      date.toIso8601String().split('T').first;
}

class MembershipDialog extends StatefulWidget {
  const MembershipDialog({super.key, required this.today, this.membership});

  final DateTime today;
  final GymMembership? membership;

  @override
  State<MembershipDialog> createState() => _MembershipDialogState();
}

class _MembershipDialogState extends State<MembershipDialog> {
  final _form = GlobalKey<FormState>();
  late DateTime _start = widget.membership?.start ?? widget.today;
  late final _months = TextEditingController(
    text: widget.membership?.months.toString(),
  );

  GymMembership? get _draft {
    final months = int.tryParse(_months.text.trim());
    return months != null && GymMembership.supportsTerm(_start, months)
        ? GymMembership(start: _start, months: months)
        : null;
  }

  @override
  void dispose() {
    _months.dispose();
    super.dispose();
  }

  Future<void> _pickStart() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _start,
      firstDate: DateTime(math.max(_start.year - 100, 1)),
      lastDate: DateTime(math.min(_start.year + 100, 9999), 12, 31),
    );
    if (mounted && picked != null) setState(() => _start = picked);
  }

  @override
  Widget build(BuildContext context) {
    final dates = MaterialLocalizations.of(context);
    final draft = _draft;
    return AlertDialog(
      title: Text(
        context.tr(
          widget.membership == null ? 'Add membership' : 'Edit membership',
        ),
      ),
      scrollable: true,
      content: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(context.tr('Start date')),
            const SizedBox(height: 4),
            OutlinedButton(
              onPressed: _pickStart,
              child: Text(dates.formatMediumDate(_start)),
            ),
            const SizedBox(height: AppLayout.gap),
            TextFormField(
              controller: _months,
              decoration: InputDecoration(
                labelText: context.tr('Duration (months)'),
              ),
              keyboardType: TextInputType.number,
              onChanged: (_) => setState(() {}),
              validator: (_) => _draft == null
                  ? context.tr('Enter a valid duration in whole months.')
                  : null,
            ),
            if (draft != null) ...[
              const SizedBox(height: AppLayout.gap),
              Text(
                context.tr('Ends {date}', {
                  'date': dates.formatShortDate(draft.end),
                }),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(context.tr('Cancel')),
        ),
        FilledButton(
          onPressed: () {
            if (_form.currentState!.validate()) {
              Navigator.of(context).pop(_draft);
            }
          },
          child: Text(context.tr('Save membership')),
        ),
      ],
    );
  }
}
