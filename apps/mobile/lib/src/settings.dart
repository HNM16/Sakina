import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The sorts of attachments, as the data page and the storage page count them.
enum LoadSort { photos, videos, files, voice }

/// What loads by itself on a mobile network.
enum AutoLoad { nothing, voices, voicesAndPhotos }

/// What a person chose for this phone and the app keeps for them.
///
/// The language, the theme and the text size are in `Session`: they are needed
/// before anybody is signed in.
class SakinaSettings extends ChangeNotifier {
  SakinaSettings._(this._prefs);

  final SharedPreferences _prefs;

  static Future<SakinaSettings> open() async =>
      SakinaSettings._(await SharedPreferences.getInstance());

  static const _kAutoLoad = 'auto_load';
  static const _kAutoLoadLow = 'auto_load_low';
  static const _kMonthLimit = 'month_limit';
  static const _kBundleStart = 'bundle_start';
  static const _kKeepAtMost = 'keep_at_most';
  static const _kSites = 'known_sites';
  static const _kAskedAboutAlerts = 'asked_about_alerts';

  /// How much is kept on the phone until somebody says otherwise: 500 MB.
  static const keepAtFirst = 500 * 1024 * 1024;

  /// What may load by itself on a mobile network. Voices, until somebody
  /// chooses: they are small, and are listened to.
  AutoLoad get autoLoad {
    final name = _prefs.getString(_kAutoLoad);
    return AutoLoad.values.firstWhere((v) => v.name == name, orElse: () => AutoLoad.voices);
  }

  Future<void> setAutoLoad(AutoLoad v) => _keep(() => _prefs.setString(_kAutoLoad, v.name));

  /// What may load by itself while little of the limit is left, in the period
  /// that began on [since]: a second answer, so that the first one is there again
  /// when the count starts anew. Null until somebody gives it.
  AutoLoad? autoLoadLow(DateTime since) {
    final kept = _prefs.getStringList(_kAutoLoadLow);
    if (kept == null || kept.first != since.toIso8601String()) return null;
    return AutoLoad.values.where((v) => v.name == kept.last).firstOrNull;
  }

  Future<void> setAutoLoadLow(AutoLoad v, DateTime since) => _keep(
      () => _prefs.setStringList(_kAutoLoadLow, [since.toIso8601String(), v.name]));

  /// How many bytes of a month's mobile data the app may use, or null for no
  /// limit, which is how it starts.
  int? get monthLimit => _prefs.getInt(_kMonthLimit);

  Future<void> setMonthLimit(int? bytes) => _keep(() => bytes == null
      ? _prefs.remove(_kMonthLimit)
      : _prefs.setInt(_kMonthLimit, bytes));

  /// The day the last bundle was paid for, or null when nobody said.
  DateTime? get bundleStart {
    final day = _prefs.getString(_kBundleStart);
    return day == null ? null : DateTime.tryParse(day);
  }

  Future<void> setBundleStart(DateTime? day) => _keep(() {
        if (day == null) return _prefs.remove(_kBundleStart);
        // The day alone: a bundle begins with a day wherever the phone is.
        final only = DateTime(day.year, day.month, day.day);
        return _prefs.setString(_kBundleStart, only.toIso8601String());
      });

  /// How many bytes of downloads stay on the phone, or null for no limit.
  int? get keepAtMost {
    final bytes = _prefs.getInt(_kKeepAtMost) ?? keepAtFirst;
    return bytes == 0 ? null : bytes;
  }

  Future<void> setKeepAtMost(int? bytes) =>
      _keep(() => _prefs.setInt(_kKeepAtMost, bytes ?? 0));

  /// The sites this person opened from a message and said yes to.
  Set<String>? _sites;

  bool knowsSite(String host) =>
      (_sites ??= {...?_prefs.getStringList(_kSites)}).contains(host.toLowerCase());

  Future<void> rememberSite(String host) async {
    if (knowsSite(host)) return;
    _sites!.add(host.toLowerCase());
    await _keep(() => _prefs.setStringList(_kSites, _sites!.toList()));
  }

  /// Whether the question about alerts was asked once.
  bool get askedAboutAlerts => _prefs.getBool(_kAskedAboutAlerts) ?? false;

  Future<void> markAskedAboutAlerts() =>
      _keep(() => _prefs.setBool(_kAskedAboutAlerts, true));

  /// Forgets what is about the person who signs out: the sites they opened and
  /// that they were asked about alerts. How the phone's line and its storage are
  /// used is about the phone, and stays like its language and its theme.
  Future<void> clear() async {
    _sites = null;
    for (final key in const [_kSites, _kAskedAboutAlerts]) {
      await _prefs.remove(key);
    }
    notifyListeners();
  }

  Future<void> _keep(Future<bool> Function() write) async {
    // The preferences answer with the new value at once; the disk follows.
    final written = write();
    notifyListeners();
    await written;
  }
}
