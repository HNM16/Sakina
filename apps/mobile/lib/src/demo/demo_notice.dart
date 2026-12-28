/// Said once, on the first screen: what this version is, and what to try in it.
library;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n.dart';
import '../layout.dart';
import '../text_size.dart';
import '../theme.dart';
import '../ui/button.dart';
import '../ui/page.dart';
import 'demo_words.dart';

/// Preference that says the page was read.
const demoNoticeKey = 'demo_notice_seen';

/// Shows the page before [child] on the first start, and only then.
class DemoNotice extends StatefulWidget {
  const DemoNotice({super.key, required this.setLanguage, required this.child});

  /// The app's own language, kept and shown at once. The first screen of the
  /// app then has no need to ask for it again.
  final Future<void> Function(String? code) setLanguage;

  final Widget child;

  @override
  State<DemoNotice> createState() => _DemoNoticeState();
}

class _DemoNoticeState extends State<DemoNotice> {
  /// Null until the preferences are read.
  SharedPreferences? _preferences;
  bool _seen = false;

  @override
  void initState() {
    super.initState();
    _read();
  }

  Future<void> _read() async {
    final preferences = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _preferences = preferences;
      _seen = preferences.getBool(demoNoticeKey) ?? false;
    });
  }

  Future<void> _understood() async {
    await _preferences!.setBool(demoNoticeKey, true);
    if (!mounted) return;
    setState(() => _seen = true);
  }

  @override
  Widget build(BuildContext context) {
    final preferences = _preferences;
    if (preferences == null) return ColoredBox(color: SakinaPalette.of(context).ground);
    if (_seen) return widget.child;

    final palette = SakinaPalette.of(context);
    final l10n = L10n.of(context);
    String say(String key) => l10n.pick(demoWords, key);

    Widget words(String key) => Padding(
          padding: const EdgeInsets.only(top: SakinaSpace.x16),
          child: Text(
            say(key),
            style: SakinaType.body.copyWith(color: palette.ink),
          ),
        );

    return SakinaPage(
      title: const SakinaTitle(''),
      ground: SakinaGround.plain,
      slivers: [
        SliverPadding(
          padding: EdgeInsets.symmetric(
            horizontal: SakinaLayout.of(context).gutter,
          ),
          sliver: SliverList.list(
            children: [
              Semantics(
                header: true,
                namesRoute: true,
                child: Text(
                  say('title'),
                  textScaler: SakinaTextSize.capped(
                    context,
                    SakinaTextSize.largeTitleCap,
                  ),
                  style: SakinaType.large.copyWith(color: palette.ink),
                ),
              ),
              const SizedBox(height: SakinaSpace.x8),
              // Each language named in itself: this is the first thing anyone
              // sees.
              Wrap(
                spacing: SakinaSpace.x8,
                children: [
                  for (final entry in L10n.languageNames.entries)
                    _Language(
                      name: entry.value,
                      chosen: entry.key == l10n.language,
                      onTap: () => widget.setLanguage(entry.key),
                    ),
                ],
              ),
              for (final key in const [
                'about',
                'sign_in',
                'sign_in_new',
                'try_answer',
                'try_again',
                'try_slow',
                'try_frames',
              ])
                words(key),
              const SizedBox(height: SakinaSpace.x16),
            ],
          ),
        ),
      ],
      foot: SakinaButton(
        label: say('understood'),
        kind: SakinaButtonKind.filled,
        onPressed: _understood,
      ),
    );
  }
}

class _Language extends StatelessWidget {
  const _Language({
    required this.name,
    required this.chosen,
    required this.onTap,
  });

  final String name;
  final bool chosen;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = SakinaPalette.of(context);
    return SakinaPress(
      onTap: onTap,
      oneOf: true,
      selected: chosen,
      ground: chosen ? palette.btn : null,
      tone: palette.btnPressed,
      corner: SakinaLayout.tapTarget / 2,
      minimum: SakinaLayout.tapTarget,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: SakinaSpace.x16,
          vertical: SakinaSpace.x12,
        ),
        child: Text(name, style: SakinaType.body.copyWith(color: palette.ink)),
      ),
    );
  }
}
