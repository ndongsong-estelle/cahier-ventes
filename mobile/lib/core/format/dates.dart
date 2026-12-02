import '../../l10n/strings.dart';

/// Dates en français ou en anglais (langue de l'app), sans initialisation asynchrone d'intl.
const _days = [
  'Lundi',
  'Mardi',
  'Mercredi',
  'Jeudi',
  'Vendredi',
  'Samedi',
  'Dimanche',
];
const _daysEn = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];
const _monthsEn = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];
const _months = [
  'janvier',
  'février',
  'mars',
  'avril',
  'mai',
  'juin',
  'juillet',
  'août',
  'septembre',
  'octobre',
  'novembre',
  'décembre',
];

List<String> get _dayNames => S.current.isEn ? _daysEn : _days;
List<String> get _monthNames => S.current.isEn ? _monthsEn : _months;

/// "Lundi 16 novembre" / "Monday 16 November"
String formatDay(DateTime d) {
  final l = d.toLocal();
  return '${_dayNames[l.weekday - 1]} ${l.day} ${_monthNames[l.month - 1]}';
}

/// "16 novembre 2026" / "16 November 2026"
String formatDate(DateTime d) {
  final l = d.toLocal();
  return '${l.day} ${_monthNames[l.month - 1]} ${l.year}';
}

/// "10:42"
String formatTime(DateTime d) {
  final l = d.toLocal();
  return '${l.hour.toString().padLeft(2, '0')}:${l.minute.toString().padLeft(2, '0')}';
}

bool sameDay(DateTime a, DateTime b) {
  final x = a.toLocal(), y = b.toLocal();
  return x.year == y.year && x.month == y.month && x.day == y.day;
}
