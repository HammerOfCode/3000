import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_strings.dart';
import 'app_theme.dart';

enum _Avatar {
  smile('🙂', 'Smiling face'),
  strong('💪', 'Flexed arm'),
  cat('🐱', 'Cat'),
  dog('🐶', 'Dog'),
  fox('🦊', 'Fox'),
  panda('🐼', 'Panda'),
  robot('🤖', 'Robot');

  const _Avatar(this.emoji, this.label);

  final String emoji;
  final String label;
}

enum _Mood {
  none('No mood'),
  energized('Energized'),
  focused('Focused'),
  calm('Calm'),
  tired('Tired'),
  stressed('Stressed');

  const _Mood(this.label);

  final String label;
}

class ProfileIdentity extends StatefulWidget {
  const ProfileIdentity({super.key, required this.preferences});

  final SharedPreferences preferences;

  @override
  State<ProfileIdentity> createState() => _ProfileIdentityState();
}

class _ProfileIdentityState extends State<ProfileIdentity> {
  static const _storageKey = 'profile.identity.v1';
  _Avatar _avatar = _Avatar.smile;
  _Mood _mood = _Mood.none;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final saved = widget.preferences.getString(_storageKey);
    if (saved == null) return;
    try {
      if (jsonDecode(saved) case {
        'avatar': final String avatar,
        'mood': final String mood,
      }) {
        _avatar = _Avatar.values.asNameMap()[avatar] ?? _Avatar.smile;
        _mood = _Mood.values.asNameMap()[mood] ?? _Mood.none;
      }
    } on FormatException {
      // Keep the default icon if the record cannot be decoded.
    }
  }

  Future<void> _save(_Avatar avatar, _Mood mood) async {
    if (_saving || (avatar == _avatar && mood == _mood)) return;
    setState(() => _saving = true);
    var saved = false;
    try {
      saved = await widget.preferences.setString(
        _storageKey,
        jsonEncode({'avatar': avatar.name, 'mood': mood.name}),
      );
    } on Exception {
      // Keep the current selection until the save succeeds.
    }
    if (!saved) {
      try {
        await widget.preferences.reload();
      } on Exception {
        // The last displayed selection remains available here.
      }
    }
    if (!mounted) return;
    setState(() {
      _saving = false;
      if (saved) {
        _avatar = avatar;
        _mood = mood;
      }
    });
    if (!saved) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.tr('Could not save your profile. Try again.')),
        ),
      );
    }
  }

  Future<T?> _choose<T>(
    String title,
    List<T> options,
    T selected, {
    required String Function(T) label,
    String Function(T)? emoji,
  }) => showDialog<T>(
    context: context,
    builder: (context) => SimpleDialog(
      title: Text(context.tr(title)),
      children: [
        for (final option in options)
          SimpleDialogOption(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
            onPressed: () => Navigator.of(context).pop(option),
            child: Semantics(
              selected: selected == option,
              child: Row(
                children: [
                  if (emoji != null) ...[
                    ExcludeSemantics(child: Text(emoji(option))),
                    const SizedBox(width: 12),
                  ],
                  Expanded(child: Text(context.tr(label(option)))),
                  if (selected == option) const Icon(Icons.check),
                ],
              ),
            ),
          ),
      ],
    ),
  );

  Future<void> _chooseAvatar() async {
    final avatar = await _choose(
      'Choose emoji',
      _Avatar.values,
      _avatar,
      label: (avatar) => avatar.label,
      emoji: (avatar) => avatar.emoji,
    );
    if (mounted && avatar != null) await _save(avatar, _mood);
  }

  Future<void> _chooseMood() async {
    final mood = await _choose(
      'Choose mood',
      _Mood.values,
      _mood,
      label: (mood) => mood.label,
    );
    if (mounted && mood != null) await _save(_avatar, mood);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final radius = BorderRadius.circular(AppLayout.radius);
    final moodLabel = _mood == _Mood.none
        ? context.tr('Set mood')
        : context.tr('Mood · {mood}', {'mood': context.tr(_mood.label)});
    final onMoodTap = _saving ? null : _chooseMood;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              context.tr('Profile icon'),
              style: theme.textTheme.titleMedium,
            ),
            TextButton(
              onPressed: _saving ? null : _chooseAvatar,
              child: Text(context.tr('Change emoji')),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            Tooltip(
              message: context.tr('Choose mood'),
              child: Material(
                color: colors.surfaceContainer,
                borderRadius: radius,
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: onMoodTap,
                  child: SizedBox.square(
                    dimension: 64,
                    child: Padding(
                      padding: const EdgeInsets.all(6),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          _avatar.emoji,
                          semanticsLabel: context.tr(_avatar.label),
                          style: const TextStyle(fontSize: 36),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 4),
            CustomPaint(
              size: const Size(9, 14),
              painter: _MoodBubbleTail(
                color: colors.primaryContainer,
                direction: Directionality.of(context),
              ),
            ),
            Flexible(
              child: Material(
                color: colors.primaryContainer,
                borderRadius: radius,
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: onMoodTap,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 48),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      child: Text(
                        moodLabel,
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: colors.onPrimaryContainer,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _MoodBubbleTail extends CustomPainter {
  const _MoodBubbleTail({required this.color, required this.direction});

  final Color color;
  final TextDirection direction;

  @override
  void paint(Canvas canvas, Size size) {
    final pointsLeft = direction == TextDirection.ltr;
    final tip = pointsLeft ? 0.0 : size.width;
    final base = pointsLeft ? size.width : 0.0;
    final tail = Path()
      ..moveTo(tip, size.height / 2)
      ..lineTo(base, 0)
      ..lineTo(base, size.height)
      ..close();
    canvas.drawPath(tail, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _MoodBubbleTail oldDelegate) =>
      color != oldDelegate.color || direction != oldDelegate.direction;
}
