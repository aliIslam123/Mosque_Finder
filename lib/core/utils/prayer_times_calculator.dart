// lib/core/utils/prayer_times_calculator.dart
import 'dart:math' as math;
import '../../data/models/mosque_model.dart';

/// Calculates accurate daily prayer times using astronomical solar equations
/// (Egyptian General Authority of Survey: Fajr 19.5°, Isha 17.5°).
class PrayerTimesCalculator {
  static const double _fajrAngle = 19.5;
  static const double _ishaAngle = 17.5;

  /// Computes [PrayerTimes] for [lat], [lng] on [date] (defaults to today).
  static PrayerTimes calculate({
    required double lat,
    required double lng,
    DateTime? date,
    bool useArabicNumerals = true,
  }) {
    final now = date ?? DateTime.now();
    final jd = _julianDate(now.year, now.month, now.day) - lng / (15.0 * 24.0);
    final tzOffset = now.timeZoneOffset.inMinutes / 60.0;

    final fajrH = _computeAngleTime(jd, lat, 180.0 - _fajrAngle, ccw: true);
    final sunriseH = _computeAngleTime(jd, lat, 90.0 + 0.833, ccw: true);
    final dhuhrH = _computeMidDay(jd);
    final asrH = _computeAsrTime(jd, lat, factor: 1.0);
    final maghribH = _computeAngleTime(jd, lat, 90.0 + 0.833, ccw: false);
    final ishaH = _computeAngleTime(jd, lat, 180.0 - _ishaAngle, ccw: false);

    double shift(double h) => (h + tzOffset - lng / 15.0 + 24.0) % 24.0;

    return PrayerTimes(
      fajr: _formatTime(shift(fajrH), useArabicNumerals),
      sunrise: _formatTime(shift(sunriseH), useArabicNumerals),
      dhuhr: _formatTime(shift(dhuhrH), useArabicNumerals),
      asr: _formatTime(shift(asrH), useArabicNumerals),
      maghrib: _formatTime(shift(maghribH), useArabicNumerals),
      isha: _formatTime(shift(ishaH), useArabicNumerals),
    );
  }

  /// Computes estimated [IqamaTimes] by adding standard offsets to Adhan times.
  static IqamaTimes calculateIqama({
    required double lat,
    required double lng,
    DateTime? date,
    bool useArabicNumerals = true,
  }) {
    final now = date ?? DateTime.now();
    final jd = _julianDate(now.year, now.month, now.day) - lng / (15.0 * 24.0);
    final tzOffset = now.timeZoneOffset.inMinutes / 60.0;

    final fajrH = _computeAngleTime(jd, lat, 180.0 - _fajrAngle, ccw: true);
    final dhuhrH = _computeMidDay(jd);
    final asrH = _computeAsrTime(jd, lat, factor: 1.0);
    final maghribH = _computeAngleTime(jd, lat, 90.0 + 0.833, ccw: false);
    final ishaH = _computeAngleTime(jd, lat, 180.0 - _ishaAngle, ccw: false);

    double shift(double h, int addMinutes) =>
        (h + tzOffset - lng / 15.0 + addMinutes / 60.0 + 24.0) % 24.0;

    return IqamaTimes(
      fajr: _formatTime(shift(fajrH, 20), useArabicNumerals),
      dhuhr: _formatTime(shift(dhuhrH, 15), useArabicNumerals),
      asr: _formatTime(shift(asrH, 15), useArabicNumerals),
      maghrib: _formatTime(shift(maghribH, 7), useArabicNumerals),
      isha: _formatTime(shift(ishaH, 15), useArabicNumerals),
    );
  }

  static double _julianDate(int year, int month, int day) {
    var y = year;
    var m = month;
    if (m <= 2) {
      y -= 1;
      m += 12;
    }
    final a = (y / 100).floor();
    final b = 2 - a + (a / 4).floor();
    return (365.25 * (y + 4716)).floor() +
        (30.6001 * (m + 1)).floor() +
        day +
        b -
        1524.5;
  }

  static ({double decl, double eqTime}) _sunPosition(double jd) {
    final d = jd - 2451545.0;
    final g = _fixAngle(357.529 + 0.98560028 * d);
    final q = _fixAngle(280.459 + 0.98564736 * d);
    final l = _fixAngle(
      q + 1.915 * _dSin(g) + 0.020 * _dSin(2 * g),
    );
    final e = 23.439 - 0.00000036 * d;
    final ra = _dAtan2(_dCos(e) * _dSin(l), _dCos(l)) / 15.0;
    final decl = _dAsin(_dSin(e) * _dSin(l));
    final eqTime = q / 15.0 - _fixHour(ra);
    return (decl: decl, eqTime: eqTime);
  }

  static double _computeMidDay(double jd) {
    final sun = _sunPosition(jd + 0.5);
    return _fixHour(12.0 - sun.eqTime);
  }

  static double _computeAngleTime(
    double jd,
    double lat,
    double angle, {
    required bool ccw,
  }) {
    final sun = _sunPosition(jd + (ccw ? 0.25 : 0.75));
    final midDay = _fixHour(12.0 - sun.eqTime);
    final cosT = (_dCos(angle) - _dSin(sun.decl) * _dSin(lat)) /
        (_dCos(sun.decl) * _dCos(lat));
    if (cosT < -1.0 || cosT > 1.0) return midDay;
    final t = _dAcos(cosT) / 15.0;
    return midDay + (ccw ? -t : t);
  }

  static double _computeAsrTime(double jd, double lat, {double factor = 1.0}) {
    final sun = _sunPosition(jd + 0.625);
    final midDay = _fixHour(12.0 - sun.eqTime);
    final angle = -_dArccot(factor + _dTan((lat - sun.decl).abs()));
    final cosT = (_dSin(angle) - _dSin(sun.decl) * _dSin(lat)) /
        (_dCos(sun.decl) * _dCos(lat));
    if (cosT < -1.0 || cosT > 1.0) return midDay + 3.5;
    final t = _dAcos(cosT) / 15.0;
    return midDay + t;
  }

  static String _formatTime(double hours24, bool useArabicNumerals) {
    var totalMinutes = (hours24 * 60).round() % (24 * 60);
    if (totalMinutes < 0) totalMinutes += 24 * 60;
    final h24 = totalMinutes ~/ 60;
    final m = totalMinutes % 60;
    final isPm = h24 >= 12;
    var h12 = h24 % 12;
    if (h12 == 0) h12 = 12;
    final minStr = m.toString().padLeft(2, '0');
    final suffix = isPm ? 'م' : 'ص';
    final raw = '$h12:$minStr $suffix';
    return useArabicNumerals ? _toArabicDigits(raw) : raw;
  }

  static String _toArabicDigits(String input) {
    const western = ['0', '1', '2', '3', '4', '5', '6', '7', '8', '9'];
    const eastern = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
    var out = input;
    for (var i = 0; i < 10; i++) {
      out = out.replaceAll(western[i], eastern[i]);
    }
    return out;
  }

  static double _dSin(double d) => math.sin(d * math.pi / 180.0);
  static double _dCos(double d) => math.cos(d * math.pi / 180.0);
  static double _dTan(double d) => math.tan(d * math.pi / 180.0);
  static double _dAsin(double x) => math.asin(x.clamp(-1.0, 1.0)) * 180.0 / math.pi;
  static double _dAcos(double x) => math.acos(x.clamp(-1.0, 1.0)) * 180.0 / math.pi;
  static double _dAtan2(double y, double x) => math.atan2(y, x) * 180.0 / math.pi;
  static double _dArccot(double x) => math.atan(1.0 / x) * 180.0 / math.pi;

  static double _fixAngle(double a) {
    var res = a - 360.0 * (a / 360.0).floor();
    return res < 0 ? res + 360.0 : res;
  }

  static double _fixHour(double h) {
    var res = h - 24.0 * (h / 24.0).floor();
    return res < 0 ? res + 24.0 : res;
  }
}
