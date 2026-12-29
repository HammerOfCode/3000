import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_strings.dart';
import 'app_theme.dart';
import 'profile_photo.dart';
import 'skeletal_muscle_estimate.dart';

enum _Team {
  rose('Rose', Color(0xfff5cbd7)),
  peach('Peach', Color(0xffffd5bc)),
  lemon('Lemon', Color(0xfff8ebb0)),
  mint('Mint', Color(0xffc9ead9)),
  lavender('Lavender', Color(0xffded1f3));

  const _Team(this.label, this.color);
  final String label;
  final Color color;
}

class ProfilePage extends StatefulWidget {
  const ProfilePage({
    super.key,
    required this.preferences,
    required this.onSaved,
  });

  static const storageKey = 'profile.v1';
  final SharedPreferences preferences;
  final VoidCallback onSaved;

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final _form = GlobalKey<FormState>();
  final _height = TextEditingController();
  final _weight = TextEditingController();
  final _muscle = TextEditingController();
  final _age = TextEditingController();
  MuscleModelSex? _sex;
  _Team? _team;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final saved = widget.preferences.getString(ProfilePage.storageKey);
    if (saved == null) return;
    final values = jsonDecode(saved) as Map<String, dynamic>;
    _height.text = values['height'] as String? ?? '';
    _weight.text = values['weight'] as String? ?? '';
    _muscle.text = values['muscle'] as String? ?? '';
    _age.text = values['age'] as String? ?? '';
    _sex = MuscleModelSex.values
        .where((sex) => sex.name == values['sex'])
        .firstOrNull;
    _team = _Team.values
        .where((team) => team.name == values['team'])
        .firstOrNull;
  }

  @override
  void dispose() {
    _height.dispose();
    _weight.dispose();
    _muscle.dispose();
    _age.dispose();
    super.dispose();
  }

  double? _number(String value) =>
      double.tryParse(value.trim().replaceAll(',', '.'));

  String? _positive(String? value) {
    final number = _number(value ?? '');
    return number != null && number.isFinite && number > 0
        ? null
        : 'Enter a positive number.';
  }

  String? _validateMuscle(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    final error = _positive(value);
    if (error != null) return error;
    final weight = _number(_weight.text);
    if (weight != null && _number(value)! > weight) {
      return 'Enter a value at or below your weight.';
    }
    return null;
  }

  String? _validateAge(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    final age = int.tryParse(value.trim());
    return age == null || age <= 0 ? 'Enter a whole number of years.' : null;
  }

  Future<void> _save() async {
    if (_saving || !_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => _saving = true);
    var saved = false;
    try {
      saved = await widget.preferences.setString(
        ProfilePage.storageKey,
        jsonEncode({
          'height': _height.text.trim(),
          'weight': _weight.text.trim(),
          'muscle': _muscle.text.trim(),
          'age': _age.text.trim(),
          'sex': _sex?.name,
          'team': _team?.name,
        }),
      );
    } on Exception {
      // Leave the form editable so the user can retry.
    }
    if (!mounted) return;
    setState(() => _saving = false);
    if (saved) {
      widget.onSaved();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.tr('Could not save your profile. Try again.')),
        ),
      );
    }
  }

  Widget _field(
    TextEditingController controller,
    String label,
    FormFieldValidator<String> validator, {
    bool refreshEstimate = false,
    bool decimal = true,
  }) {
    return TextFormField(
      controller: controller,
      validator: (value) {
        final error = validator(value);
        return error == null ? null : context.tr(error);
      },
      onChanged: refreshEstimate ? (_) => setState(() {}) : null,
      keyboardType: TextInputType.numberWithOptions(decimal: decimal),
      decoration: InputDecoration(labelText: context.tr(label)),
    );
  }

  Widget _estimateCard(ThemeData theme) {
    final height = _number(_height.text);
    final weight = _number(_weight.text);
    final age = int.tryParse(_age.text.trim());
    String? result;
    String detail;
    if (_positive(_height.text) != null || _positive(_weight.text) != null) {
      detail = 'Enter your height and weight to get an adult estimate.';
    } else if (_validateAge(_age.text) != null) {
      detail = 'Enter an age in whole years or leave it blank.';
    } else if (age != null &&
        (age < muscleModelMinAge || age > muscleModelMaxAge)) {
      detail = 'This model covers ages {min}–{max}.';
    } else if (weight! / ((height! / 100) * (height / 100)) >=
        muscleModelMaxBmi) {
      detail = 'This model uses a BMI below 30.';
    } else {
      final range = estimateSkeletalMuscle(
        heightCm: height,
        weightKg: weight,
        age: age,
        sex: _sex,
      );
      if (range == null) {
        detail = 'These measurements are outside the model’s range.';
      } else {
        result = '${range.low.round()}–${range.high.round()} kg';
        detail = age == null || _sex == null
            ? 'This is a broad adult range. Add age and sex to narrow it.'
            : 'The range reflects variation in the study model. Individual results can vary.';
      }
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        border: Border(
          left: BorderSide(color: theme.colorScheme.primary, width: 3),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              context.tr('Estimated skeletal muscle mass'),
              style: theme.textTheme.titleMedium,
            ),
            if (result != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  result,
                  style: theme.textTheme.headlineMedium?.copyWith(
                    color: theme.colorScheme.primary,
                  ),
                ),
              ),
            const SizedBox(height: 4),
            Text(
              context.tr(detail, {
                'min': muscleModelMinAge,
                'max': muscleModelMaxAge,
              }),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Form(
      key: _form,
      child: SingleChildScrollView(
        primary: false,
        padding: AppLayout.pagePadding,
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const ProfilePhoto(),
            const SizedBox(height: AppLayout.gap),
            Text(
              context.tr('Choose your team'),
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 8,
              children: [
                for (final team in _Team.values)
                  ChoiceChip(
                    avatar: CircleAvatar(backgroundColor: team.color),
                    label: Text(context.tr(team.label)),
                    selected: team == _team,
                    onSelected: _saving
                        ? null
                        : (selected) =>
                              setState(() => _team = selected ? team : null),
                  ),
              ],
            ),
            const SizedBox(height: AppLayout.gap),
            const Divider(),
            const SizedBox(height: AppLayout.gap),
            Semantics(
              header: true,
              child: Text(
                context.tr('Your measurements'),
                style: theme.textTheme.headlineSmall,
              ),
            ),
            const SizedBox(height: AppLayout.gap),
            _field(_height, 'Height (cm)', _positive, refreshEstimate: true),
            const SizedBox(height: 16),
            _field(_weight, 'Weight (kg)', _positive, refreshEstimate: true),
            const SizedBox(height: 16),
            _estimateCard(theme),
            const SizedBox(height: 16),
            _field(
              _age,
              'Age (optional)',
              _validateAge,
              refreshEstimate: true,
              decimal: false,
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<MuscleModelSex>(
              initialValue: _sex,
              isExpanded: true,
              itemHeight: null,
              decoration: InputDecoration(
                labelText: context.tr('Sex used by formula'),
              ),
              items: [
                DropdownMenuItem(
                  value: null,
                  child: Text(context.tr('Prefer not to say')),
                ),
                DropdownMenuItem(
                  value: MuscleModelSex.female,
                  child: Text(context.tr('Female')),
                ),
                DropdownMenuItem(
                  value: MuscleModelSex.male,
                  child: Text(context.tr('Male')),
                ),
              ],
              onChanged: _saving ? null : (sex) => setState(() => _sex = sex),
            ),
            const SizedBox(height: 16),
            _field(
              _muscle,
              'Measured skeletal muscle mass (kg, optional)',
              _validateMuscle,
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: Text(context.tr('Save profile')),
            ),
          ],
        ),
      ),
    );
  }
}
