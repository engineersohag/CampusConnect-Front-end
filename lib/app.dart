import 'dart:convert';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'core/l10n.dart';
import 'core/theme.dart';
import 'data/models.dart';
import 'data/repositories.dart';
import 'features/auth/alumni_screens.dart';
import 'features/auth/login_screens.dart';
import 'features/auth/signup_screens.dart';
import 'features/auth/verify_screens.dart';
import 'features/badges/badge_screens.dart';
import 'features/chat/chat_list.dart';
import 'features/chat/chat_room.dart';
import 'features/feed/create_post.dart';
import 'features/feed/event_parts.dart';
import 'features/feed/home_screen.dart';
import 'features/feed/post_screen.dart';
import 'features/feed/story_screens.dart';
import 'features/feed/video_screens.dart';
import 'features/groups/community_screens.dart';
import 'features/groups/group_screens.dart';
import 'features/menu/menu_screens.dart';
import 'features/menu/notifications_screen.dart';
import 'features/menu/search_screen.dart';
import 'features/network/directory_screen.dart';
import 'features/network/network_screen.dart';
import 'features/network/profile_screens.dart';
import 'features/shell.dart';
import 'state/post_store.dart';
import 'state/session.dart';

final rootKey = GlobalKey<NavigatorState>();

class SutroApp extends StatefulWidget {
  const SutroApp({super.key, required this.session, this.initial = '/'});
  final Session session;
  final String initial;
  @override
  State<SutroApp> createState() => _SutroAppState();
}

class _SutroAppState extends State<SutroApp> with WidgetsBindingObserver {
  late final GoRouter _router = buildRouter(widget.session, widget.initial);
  late final _posts = PostStore(widget.session.repos.posts);

  @override
  void initState() {
    super.initState();
    widget.session.addListener(_onSession);
    WidgetsBinding.instance.addObserver(this);
    themeMode.addListener(_onTheme);
    C.isDark = _dark;
  }

  bool get _dark => themeMode.value == 'dark' || themeMode.value == 'system' && WidgetsBinding.instance.platformDispatcher.platformBrightness == Brightness.dark;

  @override
  void didChangePlatformBrightness() => _onTheme();

  /// Every widget reads its colours again. Nothing is thrown away, so a half written post stays.
  void _onTheme() {
    if (C.isDark == _dark) return;
    C.isDark = _dark;
    void again(Element e) {
      e.markNeedsBuild();
      e.visitChildren(again);
    }

    again(context as Element);
  }

  void _onSession() {
    if (widget.session.status == SessionStatus.loggedOut) _posts.clear();
  }

  @override
  void dispose() {
    widget.session.removeListener(_onSession);
    WidgetsBinding.instance.removeObserver(this);
    themeMode.removeListener(_onTheme);
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MultiProvider(
        providers: [
          Provider<Repos>.value(value: widget.session.repos),
          ChangeNotifierProvider<Session>.value(value: widget.session),
          ChangeNotifierProvider<PostStore>.value(value: _posts),
          ChangeNotifierProvider<DataBus>(create: (_) => DataBus()),
        ],
        child: ValueListenableBuilder(
          valueListenable: Lang.code,
          builder: (_, lang, _) => MaterialApp.router(
            title: 'Sutro',
            debugShowCheckedModeBanner: false,
            theme: sutroTheme(),
            locale: Locale(lang),
            supportedLocales: const [Locale('en'), Locale('bn')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            routerConfig: _router,
            builder: (context, child) {
              final m = MediaQuery.of(context);
              // Every string is read again when the language changes.
              return MediaQuery(
                data: m.copyWith(textScaler: m.textScaler.clamp(maxScaleFactor: 1.35)),
                // Some packages still use the older Material classes.
                // ignore: deprecated_member_use
                child: KeyedSubtree(key: ValueKey(lang), child: MaterialUiCompatibilityBridge(child: child!)),
              );
            },
          ),
        ),
      );
}

const _public = ['/welcome', '/login', '/forgot', '/signup'];

/// Decides who may open what. Students need email and roll checked, teachers email and ID, alumni email.
String? guard(Session s, String at) {
  final public = _public.any((p) => at == p || at.startsWith('$p/'));
  switch (s.status) {
    case SessionStatus.starting || SessionStatus.offline:
      return at == '/' ? null : '/';
    case SessionStatus.loggedOut:
      return public ? null : '/welcome';
    case SessionStatus.loggedIn:
      final me = s.me!;
      final signup = at.startsWith('/signup');
      if (me.canEnter) return at == '/' || public ? (signup && me.role == Role.alumni ? '/alumni/welcome' : '/home') : null;
      if (at.startsWith('/verify')) return null;
      if (!me.emailVerified && (signup || me.role != Role.student)) return '/verify/email';
      return me.role == Role.student ? '/verify' : '/verify/pending';
  }
}

/// Keeps what a page was opened with, such as the group of a new post. Without it the router
/// drops that whenever the session changes, and the page starts over with nothing.
class _KeepExtra extends Codec<Object?, Object?> {
  static final _kept = <Object>[];
  @override
  Converter<Object?, Object?> get encoder => const _Extra(_keep);
  @override
  Converter<Object?, Object?> get decoder => const _Extra(_find);

  static Object? _keep(Object? o) {
    if (o == null) return null;
    final i = _kept.indexWhere((x) => identical(x, o));
    if (i >= 0) return i;
    _kept.add(o);
    return _kept.length - 1;
  }

  static Object? _find(Object? i) => i is int && i < _kept.length ? _kept[i] : null;
}

class _Extra extends Converter<Object?, Object?> {
  const _Extra(this.change);
  final Object? Function(Object?) change;
  @override
  Object? convert(Object? input) => change(input);
}

GoRouter buildRouter(Session session, String initial) {
  int id(GoRouterState s) => int.tryParse(s.pathParameters['id'] ?? '') ?? 0;
  GoRoute page(String path, Widget Function(GoRouterState) f) => GoRoute(path: path, parentNavigatorKey: rootKey, builder: (_, s) => f(s));
  StatefulShellBranch tab(String path, Widget child) => StatefulShellBranch(routes: [GoRoute(path: path, builder: (_, _) => child)]);
  return GoRouter(
    navigatorKey: rootKey,
    initialLocation: initial,
    refreshListenable: session,
    extraCodec: _KeepExtra(),
    redirect: (_, s) => guard(session, s.matchedLocation),
    errorBuilder: (_, _) => const NotFoundScreen(),
    routes: [
      page('/', (_) => const SplashScreen()),
      page('/welcome', (_) => const WelcomeScreen()),
      page('/login', (_) => const LoginScreen()),
      page('/forgot', (_) => const ForgotScreen()),
      page('/signup', (_) => const RoleScreen()),
      page('/signup/:role', (s) => SignupScreen(Role.values.asNameMap()[s.pathParameters['role']] ?? Role.student)),
      page('/verify', (_) => const VerifyHubScreen()),
      page('/verify/email', (_) => const VerifyEmailScreen()),
      page('/verify/roll', (_) => const VerifyRollScreen()),
      page('/verify/card', (_) => const SendCardScreen()),
      page('/verify/pending', (_) => const PendingScreen()),
      page('/verified', (_) => const VerifiedScreen()),
      page('/setup', (_) => const ProfileSetupScreen()),
      page('/alumni/welcome', (_) => const AlumniWelcomeScreen()),
      page('/alumni/verify', (_) => const AlumniVerifyScreen()),
      page('/alumni/verified', (_) => const AlumniVerifiedScreen()),
      page('/alumni/up', (_) => const AlumniUpScreen()),
      page('/semester/:id', (s) => SemesterUpScreen(id(s))),
      page('/badges', (_) => const BadgesScreen()),
      StatefulShellRoute.indexedStack(
        parentNavigatorKey: rootKey,
        builder: (_, _, shell) => MainShell(shell),
        branches: [
          tab('/home', const HomeScreen()),
          tab('/network', const NetworkScreen()),
          tab('/groups', const GroupsScreen()),
          tab('/alerts', const NotificationsScreen()),
        ],
      ),
      page('/post/:id', (s) => PostScreen(id(s))),
      page('/create', (s) => CreatePostScreen(args: s.extra as CreateArgs? ?? const CreateArgs())),
      page('/video-upload', (s) => VideoUploadScreen(args: s.extra as CreateArgs? ?? const CreateArgs())),
      page('/video/:id', (s) => VideoScreen(id(s))),
      page('/videos', (_) => const VideosScreen()),
      page('/events', (_) => const EventsScreen()),
      page('/story/new', (_) => const CreateStoryScreen()),
      page('/story/:id', (s) => StoryScreen(id(s))),
      page('/search', (_) => const SearchScreen()),
      page('/alumni', (_) => const DirectoryScreen()),
      page('/profile/:id', (s) => ProfileScreen(id(s))),
      page('/profile/:id/photos', (s) => PhotosScreen(id(s))),
      page('/me', (_) => const MyProfileScreen()),
      page('/me/edit', (_) => const EditProfileScreen()),
      page('/group/new', (_) => const CreateGroupScreen()),
      page('/group/:id', (s) => GroupScreen(id(s))),
      page('/group/:id/manage', (s) => GroupManageScreen(id(s))),
      page('/communities', (_) => const CommunitiesScreen()),
      page('/community/new', (_) => const CreateCommunityScreen()),
      page('/community/:id', (s) => CommunityScreen(id(s))),
      page('/chats', (_) => const ChatsScreen()),
      page('/chat/new', (_) => const NewChatScreen()),
      page('/chat/:id', (s) => ChatScreen(id(s))),
      page('/chat/:id/info', (s) => ChatInfoScreen(id(s))),
      page('/menu', (_) => const MenuScreen()),
      page('/saved', (_) => const SavedScreen()),
      page('/settings', (_) => const SettingsScreen()),
      page('/blocked', (_) => const BlockedScreen()),
      page('/help', (_) => const HelpScreen()),
    ],
  );
}
