import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/config.dart';
import '../core/l10n.dart';
import '../core/theme.dart';
import '../data/api_client.dart';
import '../data/models.dart';
import '../data/repositories.dart';

/// Keeps the login token safe on the phone.
class TokenStore {
  const TokenStore();
  static const _s = FlutterSecureStorage();
  Future<String?> read() async {
    try {
      return await _s.read(key: 'token');
    } catch (_) {
      return null; // A restored backup can hold a key this phone cannot open.
    }
  }

  Future<void> write(String? t) async => t == null ? _s.delete(key: 'token') : _s.write(key: 'token', value: t);
}

enum SessionStatus { starting, offline, loggedOut, loggedIn }

/// Who is logged in, their settings and the server switches.
class Session extends ChangeNotifier {
  Session(this.repos, {this.store = const TokenStore()}) {
    repos.api.onLoggedOut = _drop;
  }
  final Repos repos;
  final TokenStore store;

  SessionStatus status = SessionStatus.starting;
  Me? me;
  MetaLists lists = MetaLists(const {});
  Json settings = const {};
  Json config = const {};
  int unreadNotices = 0, unreadChats = 0;

  /// Switches from the admin panel. A missing one keeps the app's own default.
  Json get ads => Map<String, dynamic>.from(config['ads'] as Map? ?? const {});
  bool loginWith(String way) => (config['login'] as Map?)?[way] != false;
  int get maxVideoMb => config['max_video_mb'] as int? ?? AppConfig.maxVideoBytes ~/ (1024 * 1024);
  int get storyHours => config['story_hours'] as int? ?? 24;

  /// Set while someone without an account finishes a Google sign up.
  String? googleToken, googleName, googleEmail;

  Future<void> boot() async {
    status = SessionStatus.starting;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    Lang.code.value = prefs.getString('lang') ?? 'en';
    themeMode.value = prefs.getString('theme') ?? 'system';
    try {
      config = await repos.auth.config();
      lists = await repos.auth.lists();
    } catch (_) {
      // Pick lists load again when sign up opens; ads simply stay off.
    }
    String? t;
    try {
      t = await store.read().timeout(const Duration(seconds: 10));
    } catch (_) {
      // Some phones lose the key of the safe storage. The member logs in again.
    }
    if (t == null) return _set(SessionStatus.loggedOut);
    repos.api.token = t;
    try {
      me = await repos.auth.me();
      await _loadSettings();
      _set(SessionStatus.loggedIn);
    } on ApiException catch (e) {
      if (e.status == 401) {
        await _drop();
      } else {
        _set(SessionStatus.offline);
      }
    }
  }

  Future<void> ensureLists() async {
    if (lists.institutes.isEmpty) lists = await repos.auth.lists();
  }

  void _set(SessionStatus s) {
    status = s;
    notifyListeners();
  }

  Future<void> _loadSettings() async {
    try {
      settings = await repos.auth.settings();
      refreshCounts();
    } catch (_) {}
  }

  Future<void> _enter((String, Me) r) async {
    repos.api.token = r.$1;
    me = r.$2;
    googleToken = googleName = googleEmail = null;
    await store.write(r.$1);
    await _loadSettings();
    _set(SessionStatus.loggedIn);
  }

  Future<void> login(String by, String login, String password) async => _enter(await repos.auth.login(by: by, login: login, password: password));
  Future<void> register(Json form) async => _enter(await repos.auth.register({...form, 'google_id_token': ?googleToken}));

  /// Returns false when this Google account is new and needs the sign up form.
  Future<bool> google() async {
    if (AppConfig.useSample) {
      await _enter(await repos.auth.google('sample'));
      return true;
    }
    final g = GoogleSignIn.instance;
    await g.initialize(serverClientId: AppConfig.googleServerClientId.isEmpty ? null : AppConfig.googleServerClientId);
    final a = await g.authenticate();
    final id = a.authentication.idToken;
    if (id == null) throw ApiException('Google did not finish the login. Try again.');
    try {
      await _enter(await repos.auth.google(id));
      return true;
    } on ApiException catch (e) {
      if (e.status != 404) rethrow;
      googleToken = id;
      googleName = a.displayName;
      googleEmail = a.email;
      return false;
    }
  }

  Future<void> logout() async {
    try {
      await repos.auth.logout();
    } catch (_) {}
    await _drop();
  }

  Future<void> deleteAccount() async {
    await repos.auth.deleteAccount();
    await _drop();
  }

  Future<void> _drop() async {
    repos.api.token = null;
    me = null;
    settings = const {};
    unreadChats = unreadNotices = 0;
    await store.write(null);
    _set(SessionStatus.loggedOut);
  }

  void setMe(Me m) {
    me = m;
    notifyListeners();
  }

  Future<void> reloadMe() async => setMe(await repos.auth.me());

  Future<void> setSetting(String key, Object value) async {
    final old = settings;
    settings = {...settings, key: value};
    notifyListeners();
    try {
      settings = await repos.auth.saveSettings({key: value});
    } catch (_) {
      settings = old;
      rethrow;
    } finally {
      notifyListeners();
    }
  }

  Future<void> setLanguage(String code) async {
    Lang.code.value = code;
    (await SharedPreferences.getInstance()).setString('lang', code);
    try {
      await setSetting('language', code);
    } catch (_) {}
  }

  /// Kept on this phone only, because another phone may want another one.
  Future<void> setTheme(String mode) async {
    themeMode.value = mode;
    await (await SharedPreferences.getInstance()).setString('theme', mode);
  }

  Future<void> refreshCounts() async {
    if (!(me?.canEnter ?? false)) return;
    try {
      final c = await repos.notices.counts();
      unreadNotices = c['notifications'] ?? 0;
      unreadChats = c['chats'] ?? 0;
      notifyListeners();
    } catch (_) {}
  }
}
