/// What the tests of the profile share: a camera that is not one, the phone's
/// gallery, and alerts that are on.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/account_book.dart';
import 'package:sakina/src/account_models.dart';
import 'package:sakina/src/alerts.dart';
import 'package:sakina/src/chat_repository.dart';
import 'package:sakina/src/l10n.dart';
import 'package:sakina/src/people_book.dart';
import 'package:sakina/src/ui/field.dart';
import 'package:sakina/src/ui/sections/section.dart';

import '../bench.dart';

export '../bench.dart';

L10n words(String language) => L10n(Locale(language));

final ru = words('ru');

TestDefaultBinaryMessenger get _messenger =>
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

/// The phone's half of 'sakina/scan', without a camera.
class FakeCamera {
  FakeCamera({this.access = 'granted', this.grants = true}) {
    _messenger.setMockMethodCallHandler(_channel, _answer);
    addTearDown(() => _messenger.setMockMethodCallHandler(_channel, null));
  }

  static const _channel = MethodChannel('sakina/scan');

  /// 'granted', 'no' or 'none': what the phone allows.
  String access;

  /// What the person answers when the phone asks.
  bool grants;

  /// What was asked of it, in order.
  final calls = <String>[];

  bool running = false;
  bool bright = false;

  int get starts => calls.where((call) => call == 'start').length;

  Future<Object?> _answer(MethodCall call) async {
    calls.add(call.method);
    switch (call.method) {
      case 'permission':
        return access;
      case 'ask':
        if (grants) access = 'granted';
        return grants;
      case 'start':
        running = true;
        return {'texture': 1, 'width': 720, 'height': 1280, 'turns': 0};
      case 'stop':
        running = false;
        return null;
      case 'turns':
        return 0;
      case 'bright':
        bright = (call.arguments as Map)['on'] as bool;
        return null;
    }
    return null;
  }

  /// The camera reads a code.
  Future<void> see(String code) => _messenger.handlePlatformMessage(
        _channel.name,
        const StandardMethodCodec()
            .encodeMethodCall(MethodCall('code', code)),
        (_) {},
      );
}

/// The gallery and the camera of the phone give [path].
void pickerGives(String? Function() path, {List<String>? asked}) {
  const picker = MethodChannel('plugins.flutter.io/image_picker');
  _messenger.setMockMethodCallHandler(picker, (call) async {
    if (call.method == 'pickImage') {
      final source = (call.arguments as Map)['source'];
      asked?.add('$source');
      return path();
    }
    return null;
  });
  addTearDown(() => _messenger.setMockMethodCallHandler(picker, null));
}

class AlertsOn extends SakinaAlerts {
  AlertsOn([this._state = AlertsState.on]);

  final AlertsState _state;

  @override
  AlertsState get state => _state;

  @override
  Future<AlertsState> ask() async => _state;

  @override
  Future<void> turnOn() async {}

  @override
  Future<void> turnOff() async {}

  @override
  Future<void> refresh() async {}

  @override
  String? takeOpened() => null;
}

/// The same app with a part of it stood in for.
SectionScope scopeLike(
  SectionScope s, {
  ChatRepository? repository,
  Future<void> Function()? onSignOut,
}) =>
    SectionScope(
      repository: repository ?? s.repository,
      media: s.media,
      photos: s.photos,
      pages: s.pages,
      tab: s.tab,
      settings: s.settings,
      network: s.network,
      use: s.use,
      alerts: s.alerts,
      voices: s.voices,
      deviceId: s.deviceId,
      selfName: s.selfName,
      selfEmail: s.selfEmail,
      language: s.language,
      onLanguageChanged: s.onLanguageChanged,
      themeId: s.themeId,
      onThemeChanged: s.onThemeChanged,
      textSize: s.textSize,
      onTextSizeChanged: s.onTextSizeChanged,
      onSignOut: onSignOut ?? s.onSignOut,
    );

/// The real repository, with every question about an @name written down.
class Asking extends ChangeNotifier implements ChatRepository {
  Asking(this.real) {
    real.addListener(notifyListeners);
    addTearDown(() => real.removeListener(notifyListeners));
  }

  final ChatRepository real;
  final asked = <String>[];

  @override
  AccountBook get account => real.account;

  @override
  late final PeopleBook people = _AskedPeople(real.people, asked);

  @override
  LineState get line => real.line;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _AskedPeople extends ChangeNotifier implements PeopleBook {
  _AskedPeople(this.real, this.asked);

  final PeopleBook real;
  final List<String> asked;

  @override
  Future<NameStatus> nameStatus(String username, {String? chatId}) {
    asked.add(username);
    return real.nameStatus(username, chatId: chatId);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// The Profile section, as a person comes to it.
Future<void> openProfile(Bench bench) async {
  bench.scope.tab.value = 'profile';
  await bench.wait(const Duration(seconds: 2));
}

/// The text field with [label] over it, or the one with [prefix] in it.
Finder field({String? label, String? prefix}) => find.descendant(
      of: find.byWidgetPredicate((widget) =>
          widget is SakinaField &&
          widget.label == label &&
          widget.prefix == prefix),
      matching: find.byType(EditableText),
    );

/// What stands in it.
String written(WidgetTester tester, Finder field) =>
    tester.widget<EditableText>(field).controller.text;


/// Back, as the button at the top left does it.
Future<void> back(Bench bench) async {
  await bench.tester.tap(find.bySemanticsLabel(ru.t('kit.back')).last);
  await bench.wait(const Duration(seconds: 1));
}

/// Lets time go by until [done] holds: what goes through the disk takes as many
/// turns as it takes.
Future<void> until(Bench bench, bool Function() done) async {
  for (var steps = 0; !done(); steps++) {
    if (steps > 600) fail('it did not come about');
    await bench.wait(const Duration(milliseconds: 100));
  }
}
