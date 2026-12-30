import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sutro/app.dart';
import 'package:sutro/core/l10n.dart';
import 'package:sutro/data/api_client.dart';
import 'package:sutro/data/repositories.dart';
import 'package:sutro/data/sample/sample_backend.dart';
import 'package:sutro/state/session.dart';

/// Keeps the token in memory instead of the phone's safe storage.
class MemoryStore extends TokenStore {
  MemoryStore([this.token]);
  String? token;
  @override
  Future<String?> read() async => token;
  @override
  Future<void> write(String? t) async => token = t;
}

/// Real fonts, so that text takes the same space as on a phone.
Future<void> loadFonts() async {
  final f = FontLoader('AnekBangla');
  for (final x in Directory('assets/fonts').listSync().whereType<File>().where((x) => x.path.endsWith('.ttf'))) {
    f.addFont(x.readAsBytes().then((b) => ByteData.sublistView(b)));
  }
  await f.load();
}

class TestApp {
  TestApp(this.session, this.backend, this.store);
  final Session session;
  final SampleBackend backend;
  final MemoryStore store;
}

/// Opens the app at [at], logged in as [user] (null: logged out).
Future<TestApp> openApp(WidgetTester t, {int? user, String at = '/', String lang = 'en', Size size = const Size(390, 844), double text = 1, bool party = false, Map<String, dynamic> change = const {}}) async {
  SharedPreferences.setMockInitialValues({'lang': lang});
  Lang.code.value = lang;
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  t.platformDispatcher.textScaleFactorTestValue = text;
  addTearDown(() {
    t.view.reset();
    t.platformDispatcher.clearAllTestValues();
    Lang.code.value = 'en';
  });
  final backend = SampleBackend(delay: Duration.zero, autoReply: false);
  if (!party) backend.users.first['celebration'] = null;
  if (user != null) backend.users.firstWhere((u) => u['id'] == user).addAll(change);
  final store = MemoryStore(user == null ? null : 'sample-$user');
  final session = Session(Repos(ApiClient(backend)), store: store);
  await session.boot();
  await t.pumpWidget(SutroApp(session: session, initial: at));
  await settle(t);
  return TestApp(session, backend, store);
}

/// Some screens animate for ever, so pumpAndSettle cannot be used.
Future<void> settle(WidgetTester t) async {
  for (var i = 0; i < 8; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

/// Unmounts the app so that no timer is left running.
Future<void> closeApp(WidgetTester t) async {
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(seconds: 10));
}
