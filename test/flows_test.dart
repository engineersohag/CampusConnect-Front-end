import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sutro/app.dart' show SutroApp;
import 'package:sutro/data/models.dart' show Role;
import 'package:sutro/features/feed/story_canvas.dart';
import 'package:sutro/widgets/common.dart' show Ctx, SButton, Section;
import 'support.dart';

void main() {
  setUpAll(loadFonts);

  Future<void> tap(WidgetTester t, Finder f) async {
    await t.ensureVisible(f.first);
    await t.pump();
    await t.tap(f.first);
    await settle(t);
  }

  Finder field(String key) => find.descendant(of: find.byKey(ValueKey(key)), matching: find.byType(EditableText));

  testWidgets('a wrong password is refused, the right one opens the feed', (t) async {
    final app = await openApp(t, at: '/login');
    await t.enterText(field('email'), 'tanvir.cst@example.com');
    await t.enterText(find.byType(EditableText).last, 'wrongpass');
    await tap(t, find.widgetWithText(SButton, 'Log in'));
    expect(find.text('Email, roll number or password is not right.'), findsWidgets);
    await t.enterText(find.byType(EditableText).last, 'campus2026');
    await tap(t, find.widgetWithText(SButton, 'Log in'));
    expect(app.session.me?.name, 'Tanvir Hasan');
    expect(app.store.token, 'sample-1');
    expect(find.text('Home'), findsOneWidget);
    await closeApp(t);
  });

  testWidgets('nobody reaches the feed without logging in', (t) async {
    await openApp(t, at: '/home');
    expect(find.text('Your campus stays with you'), findsOneWidget);
    await closeApp(t);
  });

  testWidgets('a student needs both email and roll before the feed opens', (t) async {
    final app = await openApp(t, at: '/welcome');
    await app.session.register({'role': 'student', 'name': 'New Student', 'email': 'new@example.com', 'password': 'campus2026', 'institute': 'Dhaka Polytechnic Institute', 'technology': 'Computer', 'session': '2026-27', 'roll': '600000'});
    await settle(t);
    expect(app.session.me!.canEnter, isFalse);
    expect(find.text('Home'), findsNothing);
    app.session.setMe(await app.session.repos.auth.verifyEmail('123456'));
    await settle(t);
    expect(app.session.me!.emailVerified, isTrue);
    expect(app.session.me!.canEnter, isFalse);
    expect(find.text('Home'), findsNothing);
    await closeApp(t);
  });

  testWidgets('an alumni needs only the email', (t) async {
    final app = await openApp(t, at: '/welcome');
    await app.session.register({'role': 'alumni', 'name': 'Old Student', 'email': 'old@example.com', 'password': 'campus2026', 'institute': 'Dhaka Polytechnic Institute', 'technology': 'Civil', 'passing_year': 2015});
    app.session.setMe(await app.session.repos.auth.verifyEmail('123456'));
    await settle(t);
    expect(app.session.me!.role, Role.alumni);
    expect(app.session.me!.canEnter, isTrue);
    await closeApp(t);
  });

  testWidgets('a new semester shows the congratulations screen once', (t) async {
    final app = await openApp(t, user: 1, at: '/home', party: true);
    await settle(t);
    expect(find.text('Congratulations, Tanvir'), findsOneWidget);
    await tap(t, find.text('Go to my feed'));
    expect(find.text('Congratulations, Tanvir'), findsNothing);
    expect(app.backend.users.first['celebration'], isNull);
    await closeApp(t);
  });

  testWidgets('writing a post puts it in the feed', (t) async {
    final app = await openApp(t, user: 1, at: '/home');
    await tap(t, find.text('Write something for your campus'));
    await t.enterText(find.byType(EditableText).first, 'Hello from the test');
    await tap(t, find.widgetWithText(SButton, 'Post'));
    expect(app.backend.posts.any((p) => p['text'] == 'Hello from the test'), isTrue);
    expect(find.text('Hello from the test'), findsOneWidget);
    await t.pump(const Duration(seconds: 6));
    await closeApp(t);
  });

  testWidgets('liking a post changes the count at once', (t) async {
    await openApp(t, user: 1, at: '/home');
    await tap(t, find.text('Like'));
    expect(find.text('Liked'), findsWidgets);
    await closeApp(t);
  });

  testWidgets('a post written in a group stays in the group, also when the counts refresh meanwhile', (t) async {
    final app = await openApp(t, user: 1, at: '/group/3');
    await t.tap(find.text('Write something in Smart irrigation team'));
    await settle(t);
    await app.session.refreshCounts();
    await settle(t);
    await t.enterText(find.byType(TextField).first, 'Only for the irrigation team');
    await t.tap(find.text('Post'));
    await settle(t);
    expect(app.backend.posts.last['text'], 'Only for the irrigation team');
    expect(app.backend.posts.last['group'], 3);
    await closeApp(t);
  });

  testWidgets('group and community posts are not on the profile, and lead with the place name elsewhere', (t) async {
    final app = await openApp(t, user: 1, at: '/home');
    final r = app.session.repos.posts;
    await r.create({'text': 'From the community', 'community_id': 1});
    await r.create({'text': 'From the group', 'group_id': 3});
    await r.create({'text': 'From my profile'});
    expect([for (final p in (await r.list('/users/1/posts')).items) p.text], allOf(contains('From my profile'), isNot(contains('From the community')), isNot(contains('From the group'))));
    final page = t.element(find.byType(Scaffold).first);
    page.bus.bump('posts');
    await settle(t);
    expect(find.text('From the group'), findsOneWidget);
    expect(find.text('Smart irrigation team'), findsOneWidget);
    expect(find.text('Just now, Group post'), findsOneWidget);
    // Inside the group itself its name is not repeated on every post.
    GoRouter.of(page).push('/group/3');
    await settle(t);
    expect(find.text('Just now, Group post'), findsNothing);
    await closeApp(t);
  });

  testWidgets('the profile does not run under the status bar when it scrolls', (t) async {
    t.view.padding = const FakeViewPadding(top: 30);
    addTearDown(t.view.resetPadding);
    await openApp(t, user: 1, at: '/me');
    final shade = find.byKey(const ValueKey('status bar shade'));
    expect(shade, findsNothing);
    await t.drag(find.byType(CustomScrollView).last, const Offset(0, -300));
    await settle(t);
    expect(t.getRect(shade).height, 30);
    await t.drag(find.byType(CustomScrollView).last, const Offset(0, 600));
    await settle(t);
    expect(shade, findsNothing);
    await closeApp(t);
  });

  testWidgets('a story text stays where it is dragged, for the maker and for the viewer', (t) async {
    final app = await openApp(t, user: 1, at: '/story/new');
    final page = find.byKey(const ValueKey('story page'));
    await t.tapAt(t.getCenter(page));
    await settle(t);
    await t.enterText(find.byType(EditableText), 'Lab day');
    await tap(t, find.text('Done'));
    final box = t.getRect(page), from = t.getCenter(find.text('Lab day'));
    await t.dragFrom(from, Offset(-box.width * .2, box.height * .25));
    await settle(t);
    // Two fingers make it bigger and turn it.
    final c = t.getCenter(find.text('Lab day')), a = await t.startGesture(c - const Offset(20, 0)), b = await t.startGesture(c + const Offset(20, 0));
    await t.pump();
    for (var i = 1; i <= 10; i++) {
      await a.moveBy(const Offset(-3, 0));
      await b.moveBy(const Offset(3, 0));
      await t.pump();
    }
    await a.up();
    await b.up();
    await settle(t);
    final made = t.getCenter(find.text('Lab day'));
    await tap(t, find.text('Share to story'));
    final text = (app.backend.stories.last['layout'] as Map)['texts'][0] as Map;
    expect(text['text'], 'Lab day');
    expect(text['x'], closeTo((made.dx - box.left) / box.width, .01));
    expect(text['y'], closeTo((made.dy - box.top) / box.height, .01));
    expect(text['x'], lessThan(.4));
    expect(text['y'], greaterThan(.6));
    expect(text['scale'], greaterThan(1.15));
    await t.pump(const Duration(seconds: 6));
    await closeApp(t);

    await t.pumpWidget(MaterialApp(home: Center(child: StoryCanvas(layout: StoryLayout.of(app.backend.stories.last['layout'])!, background: Colors.black, width: 300))));
    final seen = t.getRect(find.byType(StoryCanvas)), at = t.getCenter(find.text('Lab day'));
    expect((at.dx - seen.left) / seen.width, closeTo(text['x'], .01));
    expect((at.dy - seen.top) / seen.height, closeTo(text['y'], .01));
  });

  testWidgets('a story text dropped on the bin is gone', (t) async {
    await openApp(t, user: 1, at: '/story/new');
    await t.tapAt(t.getCenter(find.byKey(const ValueKey('story page'))));
    await settle(t);
    await t.enterText(find.byType(EditableText), 'Oops');
    await tap(t, find.text('Done'));
    final box = t.getRect(find.byKey(const ValueKey('story page')));
    await t.timedDragFrom(t.getCenter(find.text('Oops')), Offset(box.center.dx - t.getCenter(find.text('Oops')).dx, box.bottom - 44 - t.getCenter(find.text('Oops')).dy), const Duration(milliseconds: 400));
    await settle(t);
    expect(find.text('Oops'), findsNothing);
    expect(find.text('Tap to write'), findsOneWidget);
    await closeApp(t);
  });

  testWidgets('a post waits until a group admin approves it', (t) async {
    final app = await openApp(t, user: 1, at: '/home');
    await app.session.repos.posts.create({'text': 'Please check this', 'group_id': 1});
    expect((await app.session.repos.posts.list('/groups/1/posts')).items.any((p) => p.text == 'Please check this'), isFalse);
    await closeApp(t);

    final admin = await openApp(t, user: 4, at: '/home');
    admin.session.repos.api.token = 'sample-1';
    await admin.session.repos.posts.create({'text': 'Please check this', 'group_id': 1});
    admin.session.repos.api.token = 'sample-4';
    admin.session.setMe(admin.session.me!);
    final page = t.element(find.byType(Scaffold).first);
    GoRouter.of(page).push('/group/1/manage');
    await settle(t);
    expect(find.text('1 post waits for you'), findsOneWidget);
    expect(find.text('Please check this'), findsOneWidget);
    await tap(t, find.descendant(of: find.ancestor(of: find.text('1 post waits for you'), matching: find.byType(Section)), matching: find.text('Approve')));
    expect(find.text('1 post waits for you'), findsNothing);
    expect((await admin.session.repos.posts.list('/groups/1/posts')).items.any((p) => p.text == 'Please check this' && !p.waiting), isTrue);
    await closeApp(t);
  });

  testWidgets('only a teacher may choose notice for a community post', (t) async {
    await openApp(t, user: 1, at: '/community/1');
    await tap(t, find.text('Create post'));
    expect(find.text('Job news'), findsOneWidget);
    expect(find.text('Notice'), findsNothing);
    await closeApp(t);
  });

  testWidgets('ways to log in follow the admin panel', (t) async {
    final app = await openApp(t, at: '/login');
    expect(find.text('Continue with Google'), findsOneWidget);
    app.session.config = {'login': {'google': false, 'email': true, 'roll': false}};
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(SutroApp(session: app.session, initial: '/login'));
    await settle(t);
    expect(find.text('Continue with Google'), findsNothing);
    expect(find.text('Roll number'), findsNothing);
    expect(find.text('Email address'), findsOneWidget);
    await closeApp(t);
  });

  testWidgets('sending a chat message shows it and keeps it', (t) async {
    final app = await openApp(t, user: 1, at: '/chat/1');
    await t.enterText(find.byType(EditableText), 'CV pathiyechi');
    await tap(t, find.byTooltip('Send'));
    expect(find.text('CV pathiyechi'), findsOneWidget);
    expect((await app.session.repos.chats.messages(1)).$1.last.text, 'CV pathiyechi');
    await closeApp(t);
  });

  testWidgets('a new message from the other person appears by itself', (t) async {
    final app = await openApp(t, user: 1, at: '/chat/1');
    final me = app.session.repos.api.token;
    app.session.repos.api.token = 'sample-2';
    await app.session.repos.chats.send(1, text: 'CV peyechi');
    app.session.repos.api.token = me;
    await t.pump(const Duration(seconds: 5));
    await settle(t);
    expect(find.text('CV peyechi'), findsOneWidget);
    await closeApp(t);
  });

  testWidgets('accepting a request makes a connection', (t) async {
    final app = await openApp(t, user: 1, at: '/network');
    expect(find.text('3 people want to connect'), findsOneWidget);
    await tap(t, find.text('Accept'));
    expect(find.text('2 people want to connect'), findsOneWidget);
    expect((await app.session.repos.people.connections('connected')).items.length, 5);
    await t.pump(const Duration(seconds: 6));
    await closeApp(t);
  });

  testWidgets('the whole app changes to Bangla', (t) async {
    await openApp(t, user: 1, at: '/settings');
    await t.scrollUntilVisible(find.text('বাংলা'), 200, scrollable: find.byType(Scrollable).first);
    await tap(t, find.text('বাংলা'));
    expect(find.text('সেটিংস ও প্রাইভেসি'), findsOneWidget);
    await closeApp(t);
  });

  testWidgets('logging out forgets the token', (t) async {
    final app = await openApp(t, user: 1, at: '/menu');
    await tap(t, find.text('Log out'));
    await tap(t, find.widgetWithText(SButton, 'Log out'));
    expect(app.store.token, isNull);
    expect(find.text('Your campus stays with you'), findsOneWidget);
    await closeApp(t);
  });
}
