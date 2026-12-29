// The mobile internet: what the app has used of it, whether the bundle lasts,
// and what may load by itself.
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../../../data_use.dart';
import '../../../../l10n.dart';
import '../../../../layout.dart';
import '../../../../settings.dart';
import '../../../../still.dart';
import '../../../../theme.dart';
import '../../../../when.dart';
import '../../../page.dart';
import '../../../row.dart';
import '../../../sheet.dart';
import '../../section.dart';
import 'parts.dart';

/// Whole megabytes for each of [bytes] which together are exactly the whole
/// megabytes of their sum, so that the rows of the bill add up to the number
/// over them. What is left over after each was cut down goes to those that were
/// cut the most.
List<int> wholeMegabytes(List<int> bytes) {
  final parts = [for (final one in bytes) one ~/ megabyte];
  var over = bytes.fold(0, (sum, one) => sum + one) ~/ megabyte -
      parts.fold(0, (sum, one) => sum + one);
  final cut = List.generate(bytes.length, (i) => i)
    ..sort((a, b) {
      final by = (bytes[b] % megabyte).compareTo(bytes[a] % megabyte);
      return by != 0 ? by : a.compareTo(b);
    });
  for (final i in cut) {
    if (over == 0) break;
    parts[i] += 1;
    over -= 1;
  }
  return parts;
}

/// Calendar days from one day to another, whatever the clocks did between.
int _days(DateTime from, DateTime to) => DateTime.utc(to.year, to.month, to.day)
    .difference(DateTime.utc(from.year, from.month, from.day))
    .inDays;

/// The day on which [limit] is used up if the days up to [until] are like those
/// from [base] to [today], or null when it lasts.
DateTime? dayItRunsOut({
  required int total,
  required int limit,
  required DateTime base,
  required DateTime today,
  required DateTime until,
}) {
  if (total <= 0) return null;
  final gone = _days(base, today) + 1;
  final aDay = total / gone;
  final span = _days(base, until);
  if (aDay * span <= limit) return null;
  final last = (limit / aDay).ceil().clamp(gone, span);
  return DateTime(base.year, base.month, base.day + last - 1);
}

/// What the phone has behind it, which a forecast needs.
class _Behind {
  const _Behind({this.days = 0, this.from, this.photo, this.voice});

  /// The days of this period on which something was counted.
  final int days;

  /// The day the counting of this period begins at: its first day when the app
  /// was in use before it, else the first day something was counted.
  final DateTime? from;

  /// What one photo and one voice message weigh on average, of those that are
  /// on the phone, or null when there is none.
  final double? photo;
  final double? voice;
}

/// A forecast is made from no fewer days than this.
const _enoughDays = 3;

/// What the mobile internet is used for.
class DataPage extends StatefulWidget {
  const DataPage({super.key, required this.scope});

  final SectionScope scope;

  @override
  State<DataPage> createState() => _DataPageState();
}

class _DataPageState extends State<DataPage> {
  SectionScope get scope => widget.scope;

  _Behind _behind = const _Behind();
  int _asked = 0;

  late final Listenable _changes = Listenable.merge([scope.use, scope.settings]);

  @override
  void initState() {
    super.initState();
    scope.settings.addListener(_look);
    _look();
  }

  @override
  void dispose() {
    scope.settings.removeListener(_look);
    super.dispose();
  }

  static String _name(DateTime day) => day.toIso8601String().substring(0, 10);

  Future<void> _look() async {
    final asked = ++_asked;
    final use = scope.use;
    final store = scope.repository.store;
    try {
      await use.load();
      final since = use.since;
      final now = DateTime.now();
      var days = 0;
      DateTime? first;
      for (var day = since;
          _days(day, now) >= 0;
          day = DateTime(day.year, day.month, day.day + 1)) {
        final next = DateTime(day.year, day.month, day.day + 1);
        if ((await store.usedSince(_name(day), until: _name(next))).isEmpty) continue;
        first ??= day;
        days += 1;
      }
      final earlier = await store.usedSince(
        _name(DateTime(since.year, since.month, since.day - 62)),
        until: _name(since),
      );
      final files = await store.loadFiles();
      double? mean(LoadSort sort) {
        var sum = 0, count = 0;
        for (final file in files) {
          if (file.sort != sort || file.size <= 0) continue;
          sum += file.size;
          count += 1;
        }
        return count == 0 ? null : sum / count;
      }

      if (!mounted || asked != _asked) return;
      takeWhenStill(() {
        _behind = _Behind(
          days: days,
          from: earlier.isEmpty ? first : since,
          photo: mean(LoadSort.photos),
          voice: mean(LoadSort.voice),
        );
      });
    } catch (err) {
      debugPrint('the data page could not read the store (${err.runtimeType})');
    }
  }

  /// How many files of [mean] bytes fit into [bytes], cut down to tens: the
  /// sentence says "about". Null when that would be none.
  static int? _fit(int bytes, double? mean) {
    if (mean == null) return null;
    final count = (bytes / mean / 10).floor() * 10;
    return count == 0 ? null : count;
  }

  /// Whether the bundle lasts, in one sentence, or null when there is not
  /// enough behind to say.
  String? _sentence(L10n l10n, int whole) {
    final use = scope.use;
    final limit = scope.settings.monthLimit;
    if (limit == null) return l10n.t('you.data.no_limit');
    final again = dayWords(l10n, use.until);
    if (use.over) return l10n.t('you.data.over', {'date': again});
    if (use.near) {
      final left = limit ~/ megabyte - whole;
      final photos = _fit(use.left!, _behind.photo);
      final voices = _fit(use.left!, _behind.voice);
      return photos == null || voices == null
          ? l10n.t('you.data.left_only', {'date': again, 'left': left})
          : l10n.t('you.data.left', {
              'date': again,
              'left': left,
              'photos': photos,
              'voices': voices,
            });
    }
    final from = _behind.from;
    if (_behind.days < _enoughDays || from == null) return null;
    final out = dayItRunsOut(
      total: use.total,
      limit: limit,
      base: from,
      today: DateTime.now(),
      until: use.until,
    );
    return out == null
        ? l10n.t('you.data.enough', {'date': again})
        : l10n.t('you.data.runs_out', {'date': dayWords(l10n, out)});
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: _changes,
        builder: (context, _) {
          final l10n = L10n.of(context);
          return SakinaPage(
            title: SakinaTitle(l10n.t('you.data')),
            slivers: [SliverList.list(children: _page(context, l10n))],
          );
        },
      );

  List<Widget> _page(BuildContext context, L10n l10n) {
    final palette = SakinaPalette.of(context);
    final side = SakinaLayout.of(context).gutter;
    final use = scope.use;
    final settings = scope.settings;

    final bytes = [
      use.of(LoadSort.photos),
      use.of(LoadSort.videos),
      use.of(LoadSort.voice),
      use.of(LoadSort.files),
      use.words,
    ];
    final parts = wholeMegabytes(bytes);
    final whole = parts.fold(0, (sum, one) => sum + one);
    String megabytes(int part, int of) => part == 0 && of > 0
        ? l10n.t('you.data.text_size')
        : l10n.t('you.mb', {'n': part});

    final limit = settings.monthLimit;
    final sentence = _sentence(l10n, whole);
    // The app has answered «Ничего» itself, and nobody has chosen again since.
    final held = use.near && use.autoLoad == AutoLoad.nothing;

    return [
      SumHead(
        sum: Text.rich(
          TextSpan(children: [
            TextSpan(text: megabytes(whole, use.total)),
            if (limit != null) ...[
              const TextSpan(text: ' '),
              TextSpan(
                // «из» does not stay behind when the limit goes to the next line.
                text: l10n
                    .t('you.of', {'limit': amountWords(l10n, limit, none: 'you.none')})
                    .replaceAll(' ', '\u00a0'),
                style: TextStyle(color: palette.ink2, fontWeight: FontWeight.w400),
              ),
            ],
          ]),
          style: sumStyle(context),
        ),
        lines: [
          if (sentence != null)
            Text(sentence, style: SakinaType.body.copyWith(color: palette.ink)),
          Text(
            l10n.t('you.data.since', {'date': dayWords(l10n, use.since)}),
            style: SakinaType.sub.copyWith(color: palette.ink2),
          ),
        ],
      ),
      Padding(
        padding: EdgeInsets.fromLTRB(side, SakinaSpace.x16, side, 0),
        child: Column(
          children: [
            for (final (name, part, of) in [
              (l10n.t('you.photos'), parts[0], bytes[0]),
              (l10n.t('kit.video'), parts[1], bytes[1]),
              (l10n.t('you.voice'), parts[2], bytes[2]),
              (l10n.t('you.files'), parts[3], bytes[3]),
              (l10n.t('you.data.text'), parts[4], bytes[4]),
            ])
              _BillLine(name: name, size: megabytes(part, of)),
          ],
        ),
      ),
      AskHead(l10n.t('you.auto')),
      for (final (value, word) in const [
        (AutoLoad.nothing, 'you.auto.none'),
        (AutoLoad.voices, 'you.auto.voice'),
        (AutoLoad.voicesAndPhotos, 'you.auto.photos'),
      ])
        SakinaRadioRow<AutoLoad>(
          title: l10n.t(word),
          value: value,
          group: use.autoLoad,
          onChanged: use.setAutoLoad,
        ),
      Note(
        held
            ? l10n.t(
                use.over ? 'you.auto.foot_over' : 'you.auto.foot_near',
                {'date': dayWords(l10n, use.until)},
              )
            : l10n.t('you.auto.foot_plain'),
      ),
      SakinaGroup(
        foot: l10n.t('you.limit.foot'),
        children: [
          SakinaRow(
            title: l10n.t('you.limit'),
            value: amountWords(l10n, limit, none: 'you.none'),
            goesOn: true,
            onTap: () => _chooseLimit(context),
          ),
          SakinaRow(
            title: l10n.t('you.bundle'),
            value: settings.bundleStart == null
                ? l10n.t('you.bundle.unset')
                : dayWords(l10n, use.since),
            goesOn: true,
            onTap: () => _chooseBundle(context),
          ),
        ],
      ),
      const PageEnd(),
    ];
  }

  Future<void> _chooseLimit(BuildContext context) {
    final l10n = L10n.of(context);
    final now = (scope.settings.monthLimit ?? 0) ~/ megabyte;
    return showSakinaSheet<void>(
      context,
      title: l10n.t('you.limit'),
      builder: (sheet) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final mb in const [100, 200, 500, 1024, 0])
            SakinaRadioRow<int>(
              title: amountWords(l10n, mb == 0 ? null : mb * megabyte, none: 'you.no_limit'),
              value: mb,
              group: now,
              onChanged: (chosen) {
                scope.settings.setMonthLimit(chosen == 0 ? null : chosen * megabyte);
                Navigator.of(sheet).pop();
              },
            ),
          Note(l10n.t('you.limit.sheet_foot')),
        ],
      ),
    );
  }

  /// The last thirty days: a day further back has begun to be counted anew.
  Future<void> _chooseBundle(BuildContext context) {
    final l10n = L10n.of(context);
    final today = DateTime.now();
    final chosen = scope.settings.bundleStart == null ? '' : _name(scope.use.since);
    return showSakinaSheet<void>(
      context,
      title: l10n.t('you.bundle.title'),
      tall: true,
      builder: (sheet) {
        Widget day(DateTime at, String title) {
          final value = _name(at);
          final row = SakinaRadioRow<String>(
            title: title,
            value: value,
            group: chosen,
            onChanged: (_) {
              scope.settings.setBundleStart(at);
              Navigator.of(sheet).pop();
            },
          );
          return value == chosen ? _InSight(child: row) : row;
        }

        return ListView(
          padding: const EdgeInsets.only(bottom: SakinaSpace.x8),
          // The chosen day is brought into sight, so it has to be there.
          scrollCacheExtent: const ScrollCacheExtent.viewport(4),
          children: [
            Note(l10n.t('you.bundle.foot')),
            for (var ago = 0; ago < DataUse.bundleDays; ago++)
              day(
                DateTime(today.year, today.month, today.day - ago),
                switch (ago) {
                  0 => l10n.t('kit.today'),
                  1 => capital(l10n.t('kit.yesterday')),
                  _ => dayWords(l10n, DateTime(today.year, today.month, today.day - ago)),
                },
              ),
          ],
        );
      },
    );
  }
}

/// A line of the bill: what it was, and how much at the end of the line. A
/// screen reader says the two as one.
class _BillLine extends StatelessWidget {
  const _BillLine({required this.name, required this.size});

  final String name;
  final String size;

  @override
  Widget build(BuildContext context) {
    final style = SakinaType.body.copyWith(color: SakinaPalette.of(context).ink);
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: SizedBox(
          width: double.infinity,
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: SakinaSpace.x12,
            children: [
              Text(name, style: style),
              Text(
                size,
                style: style.copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The chosen row of a long sheet, brought to the middle when it lies below the
/// edge. One already in sight leaves the sentence over it whole.
class _InSight extends StatefulWidget {
  const _InSight({required this.child});

  final Widget child;

  @override
  State<_InSight> createState() => _InSightState();
}

class _InSightState extends State<_InSight> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final row = context.findRenderObject();
      final position = Scrollable.maybeOf(context)?.position;
      if (row == null || position == null) return;
      final atEnd = RenderAbstractViewport.maybeOf(row)?.getOffsetToReveal(row, 1).offset;
      if (atEnd != null && atEnd > position.pixels) {
        position.ensureVisible(row, alignment: .5);
      }
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
