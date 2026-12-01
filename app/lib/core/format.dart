import 'package:intl/intl.dart';

String isoDate(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

DateTime parseIso(String iso) {
  final p = iso.split('-').map(int.parse).toList();
  return DateTime(p[0], p[1], p[2]);
}

String capitalize(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

String fmtDateLong(String iso) => capitalize(DateFormat('EEEE d MMMM yyyy', 'fr_CA').format(parseIso(iso)));
String fmtDateMedium(String iso) => capitalize(DateFormat('EEE d MMM', 'fr_CA').format(parseIso(iso)));
String fmtDay(DateTime d) => capitalize(DateFormat('EEEE d MMMM', 'fr_CA').format(d));

String fmtMoney(num n) => NumberFormat.currency(locale: 'fr_CA', symbol: r'$', decimalDigits: 2).format(n);

/// 2.5 → « 2 h 30 », 3 → « 3 h ».
String fmtHours(num h) {
  final total = (h * 60).round();
  final hh = total ~/ 60;
  final mm = total % 60;
  return mm == 0 ? '$hh h' : '$hh h ${mm.toString().padLeft(2, '0')}';
}

/// Heure de fin prévue à partir de l'heure de début « HH:MM » et de la durée en heures.
String endTime(String heure, num duree) {
  final p = heure.split(':').map(int.parse).toList();
  final total = p[0] * 60 + p[1] + (duree * 60).round();
  final h = (total ~/ 60) % 24;
  final m = total % 60;
  return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';
}

String fmtTimeOfDay(int hour, int minute) =>
    '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';

DateTime mondayOf(DateTime d) {
  final day = DateTime(d.year, d.month, d.day);
  return day.subtract(Duration(days: day.weekday - 1));
}

String initials(String prenom, String nom) {
  String f(String s) => s.isEmpty ? '' : s[0].toUpperCase();
  return '${f(prenom)}${f(nom)}';
}

String monthAbbr(String iso) => DateFormat('MMM', 'fr_CA').format(parseIso(iso)).replaceAll('.', '');
String dayNum(String iso) => parseIso(iso).day.toString();
