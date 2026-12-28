import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../../../l10n.dart';
import '../../../../phone.dart';
import '../../../../settings.dart';
import '../../../../theme.dart';
import '../../../bubble.dart';
import '../../../button.dart';
import '../../../dialog.dart';
import '../../../notice.dart';
import 'links.dart';

/// The words of a message, with the web addresses in them underlined and
/// pressed. Where [links] is false they are words like the others.
class LinkedWords extends StatefulWidget {
  const LinkedWords({
    super.key,
    required this.text,
    required this.links,
    required this.stamp,
    required this.onLink,
  });

  final String text;
  final bool links;
  final SakinaStamp stamp;
  final ValueChanged<FoundLink> onLink;

  @override
  State<LinkedWords> createState() => _LinkedWordsState();
}

class _LinkedWordsState extends State<LinkedWords> {
  final _presses = <TapGestureRecognizer>[];
  late InlineSpan _words = _span();

  @override
  void didUpdateWidget(LinkedWords oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text || oldWidget.links != widget.links) {
      _drop();
      _words = _span();
    }
  }

  @override
  void dispose() {
    _drop();
    super.dispose();
  }

  void _drop() {
    for (final press in _presses) {
      press.dispose();
    }
    _presses.clear();
  }

  InlineSpan _span() {
    final text = widget.text;
    final found = widget.links ? findLinks(text) : const <FoundLink>[];
    if (found.isEmpty) return TextSpan(text: text);
    final parts = <InlineSpan>[];
    var at = 0;
    for (final link in found) {
      final press = TapGestureRecognizer()..onTap = () => widget.onLink(link);
      _presses.add(press);
      parts
        ..add(TextSpan(text: text.substring(at, link.start)))
        ..add(TextSpan(
          text: shortAddress(
            text.substring(link.start, link.end),
            link.hostEnd - link.start,
          ),
          style: const TextStyle(decoration: TextDecoration.underline),
          recognizer: press,
        ));
      at = link.end;
    }
    parts.add(TextSpan(text: text.substring(at)));
    return TextSpan(children: parts);
  }

  @override
  Widget build(BuildContext context) =>
      SakinaWords(text: _words, stamp: widget.stamp);
}

/// Opens [link] in the phone's own browser. A site that was not opened from here
/// before is asked about once, and one that may not be what it says every time.
Future<void> openLink(
  BuildContext context,
  FoundLink link, {
  required SakinaSettings settings,
}) async {
  final known = settings.knowsSite(link.host);
  if (!known || link.asksAlways) {
    final yes = await showSakinaDialog<bool>(
      context,
      builder: (context) => _LinkQuestion(link: link),
    );
    if (yes != true) return;
    unawaited(settings.rememberSite(link.host));
  }
  final opened = await Phone.openWeb(link.address);
  if (!opened && context.mounted) {
    showSakinaSnack(context, L10n.of(context).t('app.link_not_opened'));
  }
}

class _LinkQuestion extends StatelessWidget {
  const _LinkQuestion({required this.link});

  final FoundLink link;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final palette = SakinaPalette.of(context);
    final quiet = SakinaType.body.copyWith(color: palette.ink2);
    return SakinaDialog(
      title: l10n.t('app.link_question'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: SakinaSpace.x8,
        children: [
          // All of it, whatever it takes: this is what is asked about.
          Text(
            link.host,
            style: SakinaType.body
                .copyWith(color: palette.ink, fontWeight: FontWeight.w600),
          ),
          if (link.mixed) Text(l10n.t('app.link_letters'), style: quiet),
          if (link.program) Text(l10n.t('app.link_program'), style: quiet),
          Text(l10n.t('app.link_browser'), style: quiet),
        ],
      ),
      actions: [
        SakinaButton(
          label: l10n.t('app.link_open'),
          onPressed: () => Navigator.pop(context, true),
        ),
        SakinaButton(
          label: l10n.t('kit.cancel'),
          onPressed: () => Navigator.pop(context, false),
        ),
      ],
    );
  }
}
