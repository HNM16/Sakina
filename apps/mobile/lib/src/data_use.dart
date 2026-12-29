import 'dart:async';

import 'package:flutter/foundation.dart';

import 'local_store.dart';
import 'network.dart';
import 'settings.dart';
import 'still.dart';

/// What the app has used of the phone's mobile network, and what it may load
/// by itself.
///
/// **What is counted:** the bytes the app itself writes and reads. Requests and
/// answers with their headers, the frames of the socket, the bytes of photos,
/// videos, files and voices in both directions, also of a transfer that did not
/// finish.
///
/// **What is not:** what the network wraps them in on the way (the encryption,
/// the packets, what is sent twice), anything on Wi-Fi, and what the phone's own
/// notification service brings. So the phone company's number is a little
/// higher.
///
/// A network the phone has not named yet counts as a mobile one.
class DataUse extends ChangeNotifier with SaysWhenStill {
  DataUse({
    required this.store,
    required this.settings,
    required this.network,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now {
    settings.addListener(_onSettings);
  }

  final LocalStore store;
  final SakinaSettings settings;
  final PhoneNetwork network;
  final DateTime Function() _now;

  /// A bundle is paid for thirty days.
  static const bundleDays = 30;

  /// How long bytes stay in memory before they are written down.
  static const writeAfter = Duration(seconds: 10);

  /// Everything that is not a file.
  static const _words = 'words';

  /// The sums of the period that is shown, by the name of a sort.
  final _sums = <String, int>{};

  /// What is not written down yet, by day and sort.
  final _fresh = <String, Map<String, int>>{};

  DateTime? _since;
  DateTime? _until;
  DateTime? _bundle;
  Timer? _timer;
  Future<void> _writing = Future.value();
  bool _disposed = false;

  // --------------------------------------------------------------- the period

  static DateTime _day(DateTime at) => DateTime(at.year, at.month, at.day);
  static String _name(DateTime day) => day.toIso8601String().substring(0, 10);

  /// Whole days from one midnight to another, whatever the clocks did between.
  static int _daysBetween(DateTime from, DateTime to) => DateTime.utc(to.year, to.month, to.day)
      .difference(DateTime.utc(from.year, from.month, from.day))
      .inDays;

  /// The thirty days of the bundle that today is in, or the calendar month when
  /// nobody said when the bundle began.
  static ({DateTime since, DateTime until}) periodOf(DateTime today, DateTime? bundleStart) {
    if (bundleStart == null) {
      return (since: DateTime(today.year, today.month), until: DateTime(today.year, today.month + 1));
    }
    final passed = (_daysBetween(bundleStart, today) / bundleDays).floor() * bundleDays;
    DateTime after(int days) =>
        DateTime(bundleStart.year, bundleStart.month, bundleStart.day + days);
    return (since: after(passed), until: after(passed + bundleDays));
  }

  /// Moves on when the period is over or the bundle was named anew.
  void _look() {
    final today = _day(_now());
    final until = _until;
    if (until != null &&
        _bundle == settings.bundleStart &&
        today.isBefore(until) &&
        !today.isBefore(_since!)) {
      return;
    }
    final period = periodOf(today, _bundle = settings.bundleStart);
    _since = period.since;
    _until = period.until;
    _sums.clear();
    unawaited(load());
  }

  /// Reads what was counted before from the phone.
  Future<void> load() async {
    if (_since == null) {
      final period = periodOf(_day(_now()), _bundle = settings.bundleStart);
      _since = period.since;
      _until = period.until;
    }
    final (since, until) = (_since!, _until!);
    await write();
    // In turn with what is written, so that nothing is counted twice or missed.
    await (_writing = _writing.then((_) => _read(since, until)));
  }

  Future<void> _read(DateTime since, DateTime until) async {
    try {
      final sums = await store.usedSince(_name(since), until: _name(until));
      // Another period was asked for meanwhile, and reads its own.
      if (_disposed || _since != since || _until != until) return;
      _sums
        ..clear()
        ..addAll(sums);
      for (final MapEntry(key: day, value: bytes) in _fresh.entries) {
        if (day.compareTo(_name(since)) < 0) continue;
        bytes.forEach((sort, more) => _sums[sort] = (_sums[sort] ?? 0) + more);
      }
      notifyListeners();
      // Two periods are enough for every page there is.
      await store.forgetUseBefore(_name(DateTime(since.year, since.month, since.day - 62)));
    } catch (err) {
      debugPrint('what was used could not be read (${err.runtimeType})');
    }
  }

  void _onSettings() {
    if (_disposed) return;
    _look();
    notifyListeners();
  }

  // -------------------------------------------------------------- the counting

  /// Bytes of a file, in either direction.
  void count(LoadSort sort, int bytes) => _count(sort.name, bytes);

  /// Bytes of anything else: messages, lists, names.
  void countWords(int bytes) => _count(_words, bytes);

  void _count(String sort, int bytes) {
    if (_disposed || bytes <= 0 || network.kind == NetworkKind.wifi) return;
    _look();
    final today = _fresh[_name(_day(_now()))] ??= {};
    today[sort] = (today[sort] ?? 0) + bytes;
    _sums[sort] = (_sums[sort] ?? 0) + bytes;
    _timer ??= Timer(writeAfter, () {
      _timer = null;
      unawaited(write());
      if (!_disposed) notifyListeners();
    });
  }

  /// Writes down what was counted since the last time.
  Future<void> write() => _writing = _writing.then((_) async {
        final fresh = Map.of(_fresh);
        _fresh.clear();
        for (final MapEntry(key: day, value: bytes) in fresh.entries) {
          try {
            await store.addUse(day, bytes);
          } catch (err) {
            debugPrint('what was used could not be written (${err.runtimeType})');
          }
        }
      });

  // ---------------------------------------------------------------- the answers

  int of(LoadSort sort) {
    _look();
    return _sums[sort.name] ?? 0;
  }

  /// Everything that is not a file.
  int get words {
    _look();
    return _sums[_words] ?? 0;
  }

  int get total {
    _look();
    return _sums.values.fold(0, (sum, bytes) => sum + bytes);
  }

  /// The first day of the period.
  DateTime get since {
    _look();
    return _since!;
  }

  /// The first day of the next one.
  DateTime get until {
    _look();
    return _until!;
  }

  /// What is left of the limit, or null when there is none.
  int? get left {
    final limit = settings.monthLimit;
    if (limit == null) return null;
    final left = limit - total;
    return left > 0 ? left : 0;
  }

  /// A tenth of the limit is left, or less.
  bool get near {
    final limit = settings.monthLimit;
    return limit != null && left! * 10 <= limit;
  }

  bool get over => left == 0;

  /// What loads by itself on a mobile network now: what the person chose, and
  /// nothing once a tenth of the limit is left, unless they chose again.
  AutoLoad get autoLoad => near
      ? settings.autoLoadLow(since) ?? AutoLoad.nothing
      : settings.autoLoad;

  /// The choice for as long as things are as they are now.
  Future<void> setAutoLoad(AutoLoad v) =>
      near ? settings.setAutoLoadLow(v, since) : settings.setAutoLoad(v);

  /// Whether a file of this sort may be loaded without anybody asking for it.
  ///
  /// On Wi-Fi photos and voices; on a mobile network what [autoLoad] says.
  /// Videos and files never.
  bool mayLoadByItself(LoadSort sort) {
    if (sort == LoadSort.videos || sort == LoadSort.files) return false;
    return switch (network.kind) {
      NetworkKind.wifi => true,
      NetworkKind.none => false,
      NetworkKind.mobile || NetworkKind.unknown => switch (autoLoad) {
          AutoLoad.nothing => false,
          AutoLoad.voices => sort == LoadSort.voice,
          AutoLoad.voicesAndPhotos => true,
        },
    };
  }

  @override
  void dispose() {
    _timer?.cancel();
    unawaited(write());
    _disposed = true;
    settings.removeListener(_onSettings);
    super.dispose();
  }
}
