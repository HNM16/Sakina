/// Said once, on the first screen: what this version is, and what to try in it.
library;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n.dart';
import '../layout.dart';
import '../theme.dart';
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

    final layout = SakinaLayout.of(context);
    final text = Theme.of(context).textTheme;
    final l10n = L10n.of(context);
    String say(String key) => l10n.pick(demoWords, key);

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: EdgeInsets.all(layout.gutter + 8),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Each language named in itself: this is the first thing
                  // anyone sees.
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 4,
                    children: [
                      for (final entry in L10n.languageNames.entries)
                        Semantics(
                          selected: entry.key == l10n.language,
                          child: TextButton(
                            onPressed: () => widget.setLanguage(entry.key),
                            child: Text(
                              entry.value,
                              style: TextStyle(
                                decoration: entry.key == l10n.language
                                    ? TextDecoration.underline
                                    : TextDecoration.none,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  SizedBox(height: layout.gap * 2),
                  const Center(child: ChorkhonaMark(size: 56)),
                  SizedBox(height: layout.gap * 1.5),
                  Semantics(
                    header: true,
                    child: Text(
                      say('title'),
                      textAlign: TextAlign.center,
                      style: text.headlineSmall,
                    ),
                  ),
                  SizedBox(height: layout.gap),
                  Text(say('about'), style: text.bodyLarge),
                  SizedBox(height: layout.gap),
                  Text(say('sign_in'), style: text.bodyLarge),
                  SizedBox(height: layout.gap * 2),
                  for (final key in const ['try_answer', 'try_again', 'try_slow'])
                    Padding(
                      padding: EdgeInsets.only(bottom: layout.gap),
                      child: Text(say(key), style: text.bodyLarge),
                    ),
                  SizedBox(height: layout.gap),
                  FilledButton(
                    onPressed: _understood,
                    child: Text(say('understood')),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
