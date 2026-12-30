import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sutro/core/l10n.dart';
import 'support.dart';

const loggedOut = ['/', '/welcome', '/login', '/signup', '/signup/student', '/signup/teacher', '/signup/alumni', '/forgot'];
const loggedIn = [
  '/home', '/network', '/groups', '/alerts', '/post/1', '/create', '/video-upload', '/video/1', '/story/2', '/story/new', '/search', '/alumni', //
  '/profile/2', '/profile/4', '/me', '/me/edit', '/group/new', '/group/1', '/group/1/manage', '/group/4', '/communities', '/community/new', '/community/1',
  '/chats', '/chat/new', '/chat/1', '/chat/2', '/chat/1/info', '/chat/2/info', '/menu', '/saved', '/settings', '/help', '/badges', '/semester/5', '/nothing-here',
  '/videos', '/events', '/blocked', '/post/11', '/profile/5', '/profile/5/photos', '/group/3', '/group/3/manage', '/community/3',
];
const alumni = ['/me', '/alumni/welcome', '/alumni/verify', '/alumni/verified', '/alumni/up', '/badges'];
const teacher = ['/home', '/me', '/group/1/manage', '/badges'];

/// Opens every screen on a small phone, with large text, in both languages.
/// A layout that does not fit makes the test fail.
void main() {
  setUpAll(loadFonts);
  void all(int? user, List<String> paths, [Map<String, dynamic> change = const {}]) {
    for (final at in paths) {
      testWidgets('user $user $at ${change.keys.join(' ')}', (t) async {
        for (final (lang, size, text) in [('en', const Size(320, 568), 1.0), ('en', const Size(360, 740), 1.35), ('bn', const Size(360, 740), 1.0)]) {
          await openApp(t, user: user, at: at, lang: lang, size: size, text: text, change: change);
          final e = t.takeException();
          expect(e, isNull, reason: '$at $lang $size $text');
          await closeApp(t);
        }
      });
    }
  }

  tearDownAll(() => expect(Lang.missing.where((x) => !x.startsWith(RegExp(r'\d|বাংলা'))).join(' | '), '', reason: 'texts shown without a Bangla version'));
  all(null, loggedOut);
  all(1, loggedIn);
  all(3, alumni);
  all(4, teacher);
  all(1, ['/home', '/verify', '/verify/email'], {'email_verified': false, 'roll_verified': false});
  all(1, ['/home', '/verify', '/verify/roll', '/verify/card', '/verify/pending'], {'roll_verified': false});
  all(1, ['/verify/pending'], {'roll_verified': false, 'review_status': 'rejected'});
  all(1, ['/verified', '/setup']);
  all(4, ['/home', '/verify/pending'], {'verified': false, 'review_status': 'pending'});
}
