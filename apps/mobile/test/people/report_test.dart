// A report: what it is about, one of six reasons, and what is sent.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/account_models.dart';
import 'package:sakina/src/api_exception.dart';
import 'package:sakina/src/l10n_problems.dart';
import 'package:sakina/src/ui/button.dart';
import 'package:sakina/src/ui/sections/chats/people/report_sheet.dart';
import 'package:sakina/src/ui/sections/section.dart';

import '../data/support.dart' show answer, refusal;
import '../fakes.dart' show loadFonts, words;
import 'page_support.dart';

/// A page with one button, which asks for a report.
class _Asks extends StatelessWidget {
  const _Asks(this.scope, this.target);

  final SectionScope scope;
  final ReportTarget target;

  @override
  Widget build(BuildContext context) => Scaffold(
        body: TextButton(
          onPressed: () => showReport(context, scope, target: target, name: 'Фаррух'),
          child: const Text('ask'),
        ),
      );
}

void main() {
  final ru = words('ru');
  setUpAll(loadFonts);
  useTestDatabases();

  const reasons = {
    'people.report.spam': 'spam',
    'people.report.fraud': 'fraud',
    'people.report.abuse': 'abuse',
    'people.report.sexual': 'sexual',
    'people.report.child': 'child_harm',
    'people.report.other': 'other',
  };

  FakeServer world({bool refuses = false}) {
    final server = FakeServer()..chats = [direct('c2', bobo, 'Фаррух')];
    server.onRequest = (request) => request.url.path == '/v1/reports'
        ? (refuses ? refusal(429, 'rate_limited') : answer(const <String, Object>{}, 201))
        : null;
    return server;
  }

  Future<Sheet> open(WidgetTester tester, FakeServer server, ReportTarget target) async {
    final page = await openPhone(tester, server);
    await page.open((scope) => _Asks(scope, target));
    await page.tap(find.text('ask'));
    return page;
  }

  Finder send() => find.widgetWithText(SakinaButton, ru.t('kit.send'));
  SakinaButton button(WidgetTester tester) => tester.widget<SakinaButton>(send());

  dataTest('six reasons in their order, and nothing sent until one is chosen', (tester) async {
    final server = world();
    final page = await open(tester, server, const ReportTarget.person(bobo));
    final tops = [
      for (final key in reasons.keys) tester.getTopLeft(find.text(ru.t(key))).dy,
    ];
    expect(tops, [...tops]..sort());
    expect(find.text('Фаррух'), findsOneWidget);
    expect(button(tester).onPressed, isNull);

    await page.tap(find.text(ru.t('people.report.child')));
    await page.tap(send());
    expect(
      jsonDecode(server.asked('POST', '/v1/reports').single.body),
      {'reason': 'child_harm', 'target': {'kind': 'user', 'id': bobo}},
    );
    expect(find.text(ru.t('people.report.sent')), findsOneWidget);
    expect(find.text(ru.t('people.report.spam')), findsNothing);
    await page.close();
  });

  dataTest('a message is named by its number', (tester) async {
    final server = world();
    final page = await open(
      tester,
      server,
      const ReportTarget.message(chatId: 'c2', seq: 1),
    );
    await page.tap(find.text(ru.t('people.report.spam')));
    await page.tap(send());
    expect(
      jsonDecode(server.asked('POST', '/v1/reports').single.body),
      {'reason': 'spam', 'target': {'kind': 'message', 'chat_id': 'c2', 'seq': 1}},
    );
    await page.close();
  });

  dataTest('refused: the sheet stays and says why', (tester) async {
    final page = await open(tester, world(refuses: true), const ReportTarget.room('c2'));
    await page.tap(find.text(ru.t('people.report.spam')));
    await page.tap(send());
    expect(
      find.text(ru.problem(const ApiException('rate_limited', '', status: 429))),
      findsOneWidget,
    );
    expect(find.text(ru.t('people.report.sent')), findsNothing);
    expect(button(tester).onPressed, isNotNull);
    await page.close();
  });

  dataTest('offline: off, with the sentence', (tester) async {
    final server = world();
    final page = await open(tester, server, const ReportTarget.person(bobo));
    await page.tap(find.text(ru.t('people.report.spam')));
    server.unreachable = true;
    server.wire.drop();
    await page.wait(const Duration(seconds: 20));
    expect(find.text(ru.t('people.report.offline')), findsOneWidget);
    expect(button(tester).onPressed, isNull);
    await page.close();
  });
}
