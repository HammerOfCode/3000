enum MuscleModelSex { female, male }

const muscleModelMinAge = 20;
const muscleModelMaxAge = 81;
const muscleModelMaxBmi = 30.0;

/// Lee et al. (2000), whole-body skeletal muscle mass, equation 6.
/// https://pubmed.ncbi.nlm.nih.gov/10966902/
/// Missing inputs span the study coefficients. This is a range of model
/// outputs, not a prediction interval for an individual.
({double low, double high})? estimateSkeletalMuscle({
  required double heightCm,
  required double weightKg,
  int? age,
  MuscleModelSex? sex,
}) {
  final heightM = heightCm / 100;
  final bmi = weightKg / (heightM * heightM);
  if (!heightM.isFinite ||
      heightM <= 0 ||
      !weightKg.isFinite ||
      weightKg <= 0 ||
      bmi >= muscleModelMaxBmi ||
      (age != null && (age < muscleModelMinAge || age > muscleModelMaxAge))) {
    return null;
  }

  final base = 0.244 * weightKg + 7.80 * heightM - 3.3;
  final minSexTerm = sex == MuscleModelSex.male ? 6.6 : 0.0;
  final maxSexTerm = sex == MuscleModelSex.female ? 0.0 : 6.6;
  // Span the study's ethnicity terms without collecting an ethnicity field.
  final low = base - 0.098 * (age ?? muscleModelMaxAge) + minSexTerm - 1.2;
  final high = base - 0.098 * (age ?? muscleModelMinAge) + maxSexTerm + 1.4;
  if (low <= 0 || high > weightKg) return null;
  return (low: low, high: high);
}
