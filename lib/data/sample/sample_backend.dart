import 'dart:math';
import 'dart:typed_data';
import 'package:image_picker/image_picker.dart' show XFile;
import '../../core/config.dart';
import '../../core/l10n.dart';
import '../api_client.dart';
import '../models.dart';
import 'sample_seed.dart';

/// A small backend that lives inside the app. It answers the same addresses with
/// the same JSON as docs/API.md, so it is also a working example for Laravel.
class SampleBackend implements Transport {
  SampleBackend({this.delay = const Duration(milliseconds: 250), this.autoReply = true});
  final Duration delay;
  final bool autoReply;

  final users = seedUsers();
  final posts = seedPosts();
  final videos = seedVideos();
  final comments = seedComments();
  final stories = seedStories();
  final groups = seedGroups();
  final communities = seedCommunities();
  final chats = seedChats();
  final notices = seedNotices();
  final _conn = <String, String>{for (final c in seedConnections) '${c[0]}-${c[1]}': c[2] as String};
  final _media = <int, Json>{};
  final _uploads = <String, Json>{};
  final _settings = <int, Json>{};
  final _saved = <int, Set<int>>{1: {2, 1, 3}};
  final _hidden = <int, Set<int>>{};
  final _muted = <int, Set<int>>{};
  final _follows = <int, Set<int>>{};
  final _blocks = <(int, int)>{};
  bool _blocked(int a, int b) => _blocks.contains((a, b)) || _blocks.contains((b, a));
  int _id = 1000;
  int get _next => ++_id;
  String get _now => DateTime.now().toUtc().toIso8601String();

  late Json _me;
  int get _uid => _me['id'];

  Never _fail(int status, String message, [Map<String, String> fields = const {}]) => throw ApiException(message, status: status, fields: fields);
  Json _find(List<Json> l, int id) => l.firstWhere((x) => x['id'] == id, orElse: () => _fail(404, 'This is no longer available.'));
  Json _ok(dynamic d, [Json? meta]) => {'data': d, 'meta': ?meta};

  @override
  Future<Json> send(String method, String path, {Json? query, Json? body, XFile? file, Uint8List? bytes, String? token}) async {
    if (delay > Duration.zero) await Future<void>.delayed(bytes == null ? delay : delay ~/ 5);
    final p = path.split('/').where((s) => s.isNotEmpty).toList();
    final q = query ?? {}, b = body ?? {};
    if (p[0] == 'meta') return _ok(sampleMeta);
    if (p[0] == 'config') return _ok({'ads': {'enabled': true, 'max_per_day': 12, 'places': ['feed', 'video', 'search', 'alumni', 'groups'], 'feed_first_after': 3, 'feed_every': 8}});
    if (p[0] == 'auth' && p[1] != 'logout') return _auth(p, b);
    final uid = int.tryParse((token ?? '').replaceFirst('sample-', '')) ?? 0;
    _me = users.firstWhere((u) => u['id'] == uid, orElse: () => _fail(401, 'Please log in again.'));
    int n(int i) => int.parse(p[i]);
    final key = '$method ${[for (final s in p) int.tryParse(s) == null ? s : '#'].join('/')}';
    if (p[0] == 'uploads') return _upload(method, p, q, b, bytes);
    switch (key) {
      case 'POST auth/logout': return {};
      // ---- me
      case 'GET me': return _ok(_meJson());
      case 'PATCH me':
        for (final k in ['name', 'headline', 'about', 'city', 'skills', 'open_to_work', 'open_to_mentoring', 'job_title', 'company']) {
          if (b.containsKey(k)) _me[k] = b[k];
        }
        if (b['avatar_id'] != null) _me['avatar_url'] = _media[b['avatar_id']]!['url'];
        if (b['cover_id'] != null) _me['cover_url'] = _media[b['cover_id']]!['url'];
        return _ok(_meJson());
      case 'DELETE me': users.remove(_me); posts.removeWhere((x) => x['by'] == uid); return {};
      case 'POST me/email/send-code': return {};
      case 'POST me/email/verify':
        if ('${b['code']}'.length != 6 || b['code'] == '000000') _fail(422, 'This code is not right. Check your email again.', {'code': 'This code is not right. Check your email again.'});
        _me['email_verified'] = true;
        return _ok(_meJson());
      case 'POST me/roll/verify':
        // The sample institute list knows every 6 digit roll except those starting with 9.
        if (!RegExp(r'^[1-8]\d{5}$').hasMatch('${b['roll']}')) _fail(422, 'This roll is not in the list your institute gave us.', {'roll': 'This roll is not in the list your institute gave us.'});
        _me['roll'] = b['roll'];
        _me['roll_verified'] = true;
        return _ok(_meJson());
      case 'POST me/review': _me['review_status'] = 'pending'; _me['review_for'] = b['purpose']; if ('${b['roll'] ?? ''}'.isNotEmpty) _me['roll'] = b['roll']; return _ok(_meJson());
      case 'POST me/review/approve': // sample only: stands in for the admin panel
        _me['review_status'] = 'approved';
        if (_me['role'] == 'student') { _me['roll_verified'] = true; } else { _me['verified'] = true; }
        if (_me['role'] == 'alumni') _me['celebration'] = {'type': 'alumni_verified'};
        return _ok(_meJson());
      case 'POST me/celebration/seen': _me['celebration'] = null; return {};
      case 'GET me/settings': return _ok(_set());
      case 'PATCH me/settings': _set().addAll(b); return _ok(_set());
      case 'GET me/saved': return _paged([for (final x in posts.where((x) => (_saved[uid] ?? {}).contains(x['id']))) if (q['type'] == null || (q['type'] == 'video') == _isVideo(x)) x], q, _post);
      case 'GET counts': return _ok({'notifications': notices.where((x) => x['to'] == uid && x['read'] != true).length, 'chats': _myChats().fold<int>(0, (a, c) => a + ((c['unread'] as Map?)?[uid] as int? ?? 0))});
      // ---- posts
      case 'GET feed': return _paged(_visible().where((x) => x['only_group'] != true).toList(), q, _post);
      case 'GET users/#/posts': return _paged(_visible().where((x) => x['by'] == n(1) && x['group'] == null && x['community'] == null).toList(), q, _post);
      case 'GET groups/#/posts': return _paged(_visible().where((x) => x['group'] == n(1)).toList()..sort((a, b) => (b['pinned'] == true ? 1 : 0) - (a['pinned'] == true ? 1 : 0)), q, _post);
      case 'GET communities/#/posts': return _paged(_visible().where((x) => x['community'] == n(1) && (q['category'] == null || x['category'] == q['category'])).toList(), q, _post);
      case 'POST posts': return _createPost(b);
      case 'GET posts/#': return _ok(_post(_find(posts, n(1))));
      case 'DELETE posts/#':
        final x = _find(posts, n(1));
        if (x['by'] != uid && !_runs(x)) _fail(403, 'You can only delete your own post.');
        posts.remove(x);
        return {};
      case 'PATCH posts/#':
        final x = _find(posts, n(1));
        if (x['by'] != uid) _fail(404, 'This is no longer available.');
        if ('${b['text'] ?? ''}'.trim().isEmpty && (x['media'] as List).isEmpty && x['poll'] == null && x['shared'] == null) _fail(422, 'Write something or add a photo first.');
        x.addAll({'text': b['text'], 'title': b['title'] ?? x['title'], 'event_at': b['event_at'] ?? x['event_at'], 'event_place': b['event_place'] ?? x['event_place'], 'edited': true});
        return _ok(_post(x));
      case 'GET posts/#/reactions':
        final r = (_find(posts, n(1))['react'] as Map?) ?? {};
        return _ok([for (final e in r.entries) {'user': _user(_find(users, e.key)), 'type': e.value}], {'next_cursor': null, 'total': r.length});
      case 'PUT posts/#/pin': final x = _find(posts, n(1)); if (!_runs(x)) _fail(403, 'Only the people who run this place can pin a post.'); x['pinned'] = b['pinned']; return _ok(_post(x));
      case 'PUT posts/#/event-answer': final a = (_find(posts, n(1))['answers'] ??= <int, String>{}) as Map; b['answer'] == null ? a.remove(uid) : a[uid] = b['answer']; return _ok(_post(_find(posts, n(1))));
      case 'GET posts/#/event-answers':
        final a = (_find(posts, n(1))['answers'] as Map?) ?? {};
        return _ok([for (final t in ['going', 'interested']) for (final e in a.entries) if (e.value == t) {'user': _user(_find(users, e.key)), 'answer': t}], {'next_cursor': null, 'total': a.length});
      case 'GET videos': return _paged(_visible().where((x) => _isVideo(x)).toList(), q, _post);
      case 'GET events':
        final from = DateTime.now().toUtc().subtract(const Duration(hours: 6)).toIso8601String();
        return _paged(_visible().where((x) => x['kind'] == 'event' && '${x['event_at'] ?? ''}'.compareTo(from) > 0).toList()..sort((a, b) => '${a['event_at']}'.compareTo('${b['event_at']}')), q, _post);
      case 'PATCH comments/#':
        final c = _find(comments, n(1));
        if (c['by'] != uid) _fail(404, 'This is no longer available.');
        c.addAll({'text': b['text'], 'edited': true});
        return _ok(_comment(c));
      case 'DELETE comments/#':
        final c = _find(comments, n(1));
        if (c['by'] != uid && _find(posts, c['post'])['by'] != uid) _fail(403, 'You can only delete your own comment.');
        comments.removeWhere((x) => x['id'] == c['id'] || x['parent_id'] == c['id']);
        return {};
      case 'PUT posts/#/reaction':
        final r = (_find(posts, n(1))['react'] ??= <int, String>{}) as Map;
        if (b['type'] == null) { r.remove(uid); } else { r[uid] = b['type']; }
        return {};
      case 'PUT posts/#/save': final s = _saved.putIfAbsent(uid, () => {}); b['saved'] == true ? s.add(n(1)) : s.remove(n(1)); return {};
      case 'POST posts/#/hide': _hidden.putIfAbsent(uid, () => {}).add(n(1)); return {};
      case 'POST posts/#/report' || 'POST users/#/report': return {};
      case 'POST posts/#/send': _addMessage(_direct(b['user_id']), {'type': 'text', 'text': '${AppConfig.shareBaseUrl}/post/${n(1)}'}); return {};
      case 'POST posts/#/vote':
        final x = _find(posts, n(1)), votes = (x['voted'] ??= <int, int>{}) as Map;
        final opts = (x['poll'] as Map)['options'] as List;
        if (votes[uid] != null) for (final o in opts) { if (o['id'] == votes[uid]) o['votes']--; }
        for (final o in opts) { if (o['id'] == b['option_id']) o['votes']++; }
        votes[uid] = b['option_id'];
        return _ok(_post(x));
      case 'GET posts/#/comments':
        final all = comments.where((c) => c['post'] == n(1) && !_blocked(uid, c['by'])).toList();
        final roots = all.where((c) => c['parent_id'] == null);
        return _ok([for (final r in roots) ...[_comment(r), for (final c in all) if (c['parent_id'] == r['id']) _comment(c)]], {'next_cursor': null});
      case 'POST posts/#/comments':
        final c = {'id': _next, 'post': n(1), 'by': uid, 'text': b['text'], 'parent_id': b['parent_id'], 'created_at': _now, 'likes': <int>{}};
        comments.add(c);
        return _ok(_comment(c));
      case 'PUT comments/#/like': final s = _find(comments, n(1))['likes'] as Set; b['liked'] == true ? s.add(uid) : s.remove(uid); return {};
      case 'GET videos/#':
        final v = _find(videos, n(1));
        v['views_count']++;
        return _ok({..._video(v), 'more': [for (final m in videos) if (m['by'] == v['by'] && m != v) _video(m)]});
      // ---- stories
      case 'GET stories':
        final byUser = <int, List<Json>>{};
        for (final s in stories.where((s) => DateTime.now().toUtc().difference(DateTime.parse(s['created_at'])).inHours < 24)) {
          byUser.putIfAbsent(s['by'], () => []).add(s);
        }
        final ids = byUser.keys.toList()..sort((a, b) => (b == uid ? 1 : 0) - (a == uid ? 1 : 0));
        return _ok([for (final i in ids) {'user': _user(_find(users, i)), 'stories': [for (final s in byUser[i]!) {...s, if (i == uid) 'views_count': ({...?(s['seen'] as Set?)}..remove(uid)).length, 'seen': (s['seen'] as Set?)?.contains(uid) ?? false, 'liked': (s['liked'] as Set?)?.contains(uid) ?? false}]}]);
      case 'POST stories':
        final m = _media[b['media_id']];
        stories.add({'id': _next, 'by': uid, 'text': b['text'] ?? [for (final t in (b['layout'] as Map?)?['texts'] as List? ?? const []) t['text']].join('\n'), 'background': b['background'], 'layout': b['layout'], 'media_url': m?['url'], 'media_type': m?['type'], 'created_at': _now});
        return {};
      case 'GET stories/#/viewers':
        final s = _find(stories, n(1)), seen = {...?(s['seen'] as Set?)}..remove(s['by']);
        return _ok([for (final i in seen) {'user': _user(_find(users, i as int)), 'liked': (s['liked'] as Set?)?.contains(i) ?? false}], {'next_cursor': null, 'total': seen.length});
      case 'POST stories/#/seen': ((_find(stories, n(1))['seen'] ??= <int>{}) as Set).add(uid); return {};
      case 'PUT stories/#/like': final s = (_find(stories, n(1))['liked'] ??= <int>{}) as Set; b['liked'] == true ? s.add(uid) : s.remove(uid); return {};
      case 'POST stories/#/reply': _addMessage(_direct(_find(stories, n(1))['by']), {'type': 'text', 'text': b['text']}); return {};
      case 'DELETE stories/#': stories.removeWhere((s) => s['id'] == n(1) && s['by'] == uid); return {};
      // ---- people
      case 'GET users/#':
        final u = _find(users, n(1));
        if (_blocked(uid, n(1))) _fail(404, 'This member is not here any more.');
        final mid = users.where((m) => m['id'] != uid && m != u && _link(uid, m['id']) == 'connected' && _link(m['id'], u['id']) == 'connected').take(1);
        return _ok({..._user(u), 'connection_path': u['id'] == uid ? [] : [for (final m in mid) _user(m)]});
      case 'GET connections': return _paged(users.where((u) => u['id'] != uid && _link(uid, u['id']) == q['status']).toList(), q, _user);
      case 'GET suggestions': return _paged(users.where((u) => u['id'] != uid && !_blocked(uid, u['id']) && const ['none', 'sent'].contains(_link(uid, u['id'])) && u['institute'] == _me['institute']).toList(), q, _user);
      case 'GET alumni':
        final t = '${q['q'] ?? ''}'.toLowerCase();
        final l = users.where((u) => u['role'] == 'alumni' && !_blocked(uid, u['id']) && u['id'] != uid && (q['technology'] == null || u['technology'] == q['technology']) && (q['passing_year'] == null || u['passing_year'] == q['passing_year']) && (q['my_institute'] == null || u['institute'] == _me['institute']) && '${u['name']} ${u['company']} ${u['city']} ${u['job_title']}'.toLowerCase().contains(t)).toList();
        return _paged(l, q, _user);
      case 'PUT users/#/connection':
        final o = n(1);
        switch (b['action']) {
          case 'request': _conn['$uid-$o'] = '>';
          case 'accept': _conn['$o-$uid'] = 'c';
          default: _conn..remove('$uid-$o')..remove('$o-$uid');
        }
        return _ok({'connection': _link(uid, o)});
      case 'PUT users/#/follow': final s = _follows.putIfAbsent(uid, () => {}); b['following'] == true ? s.add(n(1)) : s.remove(n(1)); return {};
      case 'PUT users/#/mute': final s = _muted.putIfAbsent(uid, () => {}); b['muted'] == true ? s.add(n(1)) : s.remove(n(1)); return {};
      case 'PUT users/#/block':
        if (b['blocked'] == true) { _blocks.add((uid, n(1))); _conn..remove('$uid-${n(1)}')..remove('${n(1)}-$uid'); } else { _blocks.remove((uid, n(1))); }
        return {};
      case 'GET me/blocked': return _ok([for (final u in users) if (_blocks.contains((uid, u['id']))) _user(u)]);
      case 'GET users/#/photos': return _paged([for (final x in _visible()) if (x['by'] == n(1) && x['group'] == null && x['community'] == null) for (final m in x['media'] as List) if (m['type'] != 'video') {'id': 0, 'post_id': x['id'], ...m as Map}], q, (m) => m);
      case 'GET search':
        final t = '${q['q'] ?? ''}'.toLowerCase().trim();
        bool has(Iterable<dynamic> v) => t.split(' ').every((w) => v.join(' ').toLowerCase().contains(w));
        return _ok({
          'people': [for (final u in users) if (u['id'] != uid && !_blocked(uid, u['id']) && has([u['name'], u['technology'], u['passing_year'] ?? '', u['company'], u['city']])) _user(u)],
          'groups': [for (final g in groups) if (g['privacy'] != 'hidden' && has([g['name'], g['about']])) _group(g)],
          'videos': [for (final v in videos) if (has([v['title'], v['description']])) _video(v)],
          'posts': [for (final x in _visible()) if (has([x['text'], x['title'] ?? '', _find(users, x['by'])['name']])) _post(x)],
        });
      // ---- groups
      case 'GET groups': return _ok([for (final g in groups) if ((q['scope'] == 'mine') == _role(g).isNotEmpty && (q['scope'] == 'mine' || g['privacy'] != 'hidden')) _group(g)]);
      case 'POST groups':
        final g = <String, dynamic>{'id': _next, 'name': b['name'], 'about': b['about'], 'privacy': b['privacy'], 'cover_url': _media[b['cover_id']]?['url'], 'members_count': 1, 'new_posts_count': 0, 'approve_posts': false, 'teachers_only': false, 'roles': <int, String>{uid: 'admin'}, 'asked': <int>{}};
        if (b['with_chat'] == true) {
          g['chat_id'] = _next;
          chats.add({'id': g['chat_id'], 'type': 'group', 'title': b['name'], 'group_id': g['id'], 'members': [uid], 'messages': <Json>[]});
        }
        groups.insert(0, g);
        return _ok(_group(g));
      case 'GET groups/#': return _ok(_group(_find(groups, n(1))));
      case 'PATCH groups/#': final g = _find(groups, n(1)); if (b.containsKey('cover_id')) g['cover_url'] = _media[b['cover_id']]?['url']; for (final k in ['name', 'about', 'approve_posts', 'teachers_only']) { if (b.containsKey(k)) g[k] = b[k]; } return _ok(_group(g));
      case 'POST groups/#/join':
        final g = _find(groups, n(1));
        if (g['privacy'] == 'public') { (g['roles'] as Map)[uid] = 'member'; g['members_count']++; } else { (g['asked'] as Set).contains(uid) ? (g['asked'] as Set).remove(uid) : (g['asked'] as Set).add(uid); }
        return _ok(_group(g));
      case 'POST groups/#/leave': final g = _find(groups, n(1)); if ((g['roles'] as Map).remove(uid) != null) g['members_count']--; return {};
      case 'GET groups/#/members': final g = _find(groups, n(1)); final r = g['roles'] as Map; const o = ['admin', 'moderator', 'member']; final ids = r.keys.toList()..sort((a, b) => o.indexOf(r[a]) - o.indexOf(r[b])); return _ok([for (final i in ids) {'user': _user(_find(users, i)), 'role': r[i]}]);
      case 'PUT groups/#/members/#': (_find(groups, n(1))['roles'] as Map)[n(3)] = b['role']; return {};
      case 'DELETE groups/#/members/#': final g = _find(groups, n(1)); if ((g['roles'] as Map).remove(n(3)) != null) g['members_count']--; return {};
      case 'GET groups/#/requests': return _ok([for (final i in _find(groups, n(1))['asked'] as Set) _user(_find(users, i))]);
      case 'PUT groups/#/requests/#': final g = _find(groups, n(1)); (g['asked'] as Set).remove(n(3)); if (b['approve'] == true) { (g['roles'] as Map)[n(3)] = 'member'; g['members_count']++; } return {};
      case 'GET groups/#/waiting': return _ok([for (final x in posts) if (x['group'] == n(1) && x['waiting'] == true) _post(x)]);
      case 'PUT groups/#/waiting/#': final x = _find(posts, n(3)); b['approve'] == true ? x.remove('waiting') : posts.remove(x); return {};
      case 'POST groups/#/invite': return {};
      case 'GET groups/#/files': return _ok(seedFiles[n(1)] ?? []);
      // ---- communities
      case 'GET communities': return _ok([for (final c in communities) if ((c['joined'] as Set).contains(uid) == (q['scope'] == 'joined')) _community(c)]);
      case 'POST communities': final c = {'id': _next, 'name': b['name'], 'about': b['about'], 'topic': b['topic'], 'cover_url': null, 'members_count': 1, 'official': false, 'status': 'pending', 'owner': uid, 'joined': {uid}}; communities.insert(0, c); return _ok(_community(c));
      case 'GET communities/#': return _ok(_community(_find(communities, n(1))));
      case 'PATCH communities/#': final c = _find(communities, n(1)); if (b.containsKey('cover_id')) c['cover_url'] = _media[b['cover_id']]?['url']; if (b.containsKey('about')) c['about'] = b['about']; return _ok(_community(c));
      case 'PUT communities/#/membership': final c = _find(communities, n(1)), s = c['joined'] as Set; if (b['joined'] == true ? s.add(uid) : s.remove(uid)) c['members_count'] += b['joined'] == true ? 1 : -1; return _ok(_community(c));
      // ---- chats
      case 'GET chats': return _ok([for (final c in _myChats()..sort((a, b) => _lastAt(b).compareTo(_lastAt(a)))) if ((c['messages'] as List).isNotEmpty || c['type'] == 'group') _chat(c)]);
      case 'POST chats':
        final ids = List<int>.from(b['user_ids']);
        if (ids.length == 1) return _ok(_chat(_direct(ids.first)));
        final c = <String, dynamic>{'id': _next, 'type': 'group', 'title': '${b['name'] ?? ''}'.isEmpty ? ids.map((i) => '${_find(users, i)['name']}'.split(' ').first).join(', ') : b['name'], 'members': [uid, ...ids], 'messages': <Json>[]};
        chats.add(c);
        return _ok(_chat(c));
      case 'GET chats/#': return _ok(_chat(_find(chats, n(1))));
      case 'GET chats/#/messages': final after = q['after_id'] as int?; return _ok([if (q['before_id'] == null) for (final m in _find(chats, n(1))['messages'] as List) if (after == null || (m['id'] as int) > after || ((m['id'] as int) == after)) if (m['id'] != after) _message(m)], {'seen_id': (_find(chats, n(1))['messages'] as List).where((m) => m['by'] == uid && m['seen'] == true).fold<int>(0, (a, m) => max(a, m['id'] as int)), 'now': _secs, if (after != null && q['since'] != null) 'changed': [for (final m in _find(chats, n(1))['messages'] as List) if ((m['changed'] as int? ?? 0) >= (q['since'] as int) - 2 && (m['id'] as int) <= after) _message(m)]});
      case 'POST chats/#/messages':
        final c = _find(chats, n(1));
        if (c['type'] == 'direct' && (c['members'] as List).any((i) => i != uid && _blocked(uid, i))) _fail(403, 'You blocked this person. Unblock them in Settings to send a message.');
        final m = _addMessage(c, b);
        if (autoReply && c['type'] == 'direct') _replyLater(c, uid);
        return _ok(_message(m));
      case 'PUT chats/#/messages/#/reaction':
        final m = _chatMessage(n(1), n(3)), r = (m['react'] ??= <int, String>{}) as Map;
        b['type'] == null ? r.remove(uid) : r[uid] = b['type'];
        m['changed'] = _secs;
        return _ok(_message(m));
      case 'DELETE chats/#/messages/#':
        final m = _chatMessage(n(1), n(3));
        if (m['by'] != uid) _fail(403, 'You can only take back your own message.');
        m..addAll({'type': 'text', 'text': 'This message was taken back'.tr, 'media_url': null, 'thumb_url': null, 'video_id': null, 'reply': null, 'unsent': true, 'changed': _secs})..remove('react');
        return _ok(_message(m));
      case 'POST chats/#/read': ((_find(chats, n(1))['unread'] ??= <int, int>{}) as Map).remove(uid); return {};
      case 'PUT chats/#/mute': ((_find(chats, n(1))['muted'] ??= <int, bool>{}) as Map)[uid] = b['muted']; return {};
      case 'POST chats/#/people': final c = _find(chats, n(1)); for (final i in b['user_ids']) { if (!(c['members'] as List).contains(i)) { (c['members'] as List).add(i); if (c['members_count'] != null) c['members_count']++; } } return {};
      case 'POST chats/#/leave': (_find(chats, n(1))['members'] as List).remove(uid); return {};
      case 'GET chats/#/people': final c = _find(chats, n(1)); final g = c['group_id'] == null ? null : _find(groups, c['group_id']); return _ok([for (final i in c['members']) {'user': _user(_find(users, i)), 'role': (g?['roles'] as Map?)?[i] ?? 'member'}]);
      case 'GET chats/#/media': return _ok([for (final m in _find(chats, n(1))['messages'] as List) if (m['type'] == 'image' || m['type'] == 'video') {'type': m['type'], 'url': m['media_url'] ?? '', 'thumb_url': m['thumb_url'], 'id': m['video_id']}]);
      // ---- notifications
      case 'GET notifications': return _paged(notices.where((x) => x['to'] == uid && (q['filter'] != 'unread' || x['read'] != true) && (q['filter'] != 'mentions' || x['mention'] == true)).toList(), q, (x) => {...x, 'actor': x['actor'] == null ? null : _user(_find(users, x['actor']))});
      case 'POST notifications/read': for (final x in notices) { if (x['to'] == uid) x['read'] = true; } return {};
      case 'POST notifications/#/read': _find(notices, n(1))['read'] = true; return {};
      // ---- media
      case 'POST media': final id = _next; _media[id] = {'id': id, 'type': b['type'], 'url': _local(file!.path)}; return _ok(_media[id]);
    }
    _fail(404, 'Sample backend has no $key');
  }

  // ---- login and sign up
  Json _session(Json u) => _ok({'token': 'sample-${u['id']}', 'user': (_me = u, _meJson()).$2});

  Json _auth(List<String> p, Json b) {
    switch (p.skip(1).join('/')) {
      case 'login':
        final u = users.where((u) => b['by'] == 'roll' ? u['roll'] == b['login'] : u['email'] == '${b['login']}'.toLowerCase()).firstOrNull;
        if (u == null || u['password'] != b['password']) _fail(422, 'Email, roll number or password is not right.');
        return _session(u);
      case 'google':
        // Google proves the email, the roll number still has to match.
        final u = users.firstWhere((u) => u['id'] == 1);
        u['roll_verified'] = false;
        return _session(u);
      case 'register':
        final email = '${b['email']}'.toLowerCase();
        if (users.any((u) => u['email'] == email)) _fail(422, 'This email already has an account.', {'email': 'This email already has an account.'});
        final role = b['role'];
        final u = <String, dynamic>{
          'id': _next, 'name': b['name'], 'role': role, 'email': email, 'password': b['password'], 'institute': b['institute'], 'technology': b['technology'], 'session': b['session'] ?? '',
          'semester': role == 'student' ? _semesterFor('${b['session']}') : null, 'passing_year': b['passing_year'], 'position': b['position'] ?? '', 'job_title': b['job_title'] ?? '', 'company': b['company'] ?? '', 'city': b['district'] ?? '',
          'roll': b['roll'] ?? '', 'email_verified': b['google_id_token'] != null, 'roll_verified': false, 'verified': false, 'review_status': role == 'teacher' ? 'pending' : 'none', 'skills': <String>[], 'connections_count': 0, 'headline': '', 'about': '',
          'work': [if ('${b['job_title'] ?? ''}'.isNotEmpty) {'title': b['job_title'], 'place': b['company'] ?? '', 'period': ''}],
          'education': [{'title': b['institute'], 'place': '${b['technology']} Technology', 'period': role == 'alumni' ? 'Passed ${b['passing_year']}' : role == 'student' ? 'Session ${b['session']}' : ''}],
        };
        users.add(u);
        (communities.first['joined'] as Set).add(u['id']);
        return _session(u);
      case 'password/forgot': final e = '${b['login']}'.contains('@') ? '${b['login']}' : '${users.where((u) => u['roll'] == b['login']).firstOrNull?['email'] ?? 'member@example.com'}'; return _ok({'masked_email': '${e.substring(0, min(2, e.indexOf('@')))}•••••${e.substring(e.indexOf('@'))}'});
      case 'password/reset':
        if ('${b['code']}'.length != 6) _fail(422, 'This code is not right. Check your email again.', {'code': 'This code is not right. Check your email again.'});
        for (final u in users) { if (u['roll'] == b['login'] || u['email'] == b['login']) u['password'] = b['password']; }
        return {};
    }
    _fail(404, 'Not found');
  }

  /// Semesters start on 1 February and 1 August. A session starts in August of its first year.
  int _semesterFor(String session) {
    final start = int.tryParse(session.split('-').first) ?? DateTime.now().year, d = DateTime.now();
    return (((d.year - start) * 12 + d.month - 8) ~/ 6 + 1).clamp(1, 8);
  }

  DateTime _nextStart() { final d = DateTime.now(); return d.month < 2 ? DateTime(d.year, 2) : d.month < 8 ? DateTime(d.year, 8) : DateTime(d.year + 1, 2); }

  // ---- JSON shapes
  Json _user(Json u) {
    final s = _link(_uid, u['id']);
    return {for (final e in u.entries) if (!const ['password', 'roll', 'email', 'email_verified', 'roll_verified', 'review_status', 'review_for', 'celebration'].contains(e.key)) e.key: e.value, 'connection': s, 'muted': _muted[_uid]?.contains(u['id']) ?? false, 'following': _follows[_uid]?.contains(u['id']) ?? false};
  }

  Json _meJson() => {..._user(_me), for (final k in ['roll', 'email', 'email_verified', 'roll_verified', 'review_status', 'celebration']) k: _me[k], if (_me['role'] == 'student') 'next_semester_at': _nextStart().toUtc().toIso8601String()};
  Json _set() => _settings.putIfAbsent(_uid, () => {'notify_messages': true, 'notify_comments': true, 'notify_groups': false, 'only_connections_message': true, 'video_wifi_only': true, 'personal_ads': false, 'language': 'en'});

  String _link(int a, int b) {
    if (a == b) return 'self';
    final x = _conn['$a-$b'], y = _conn['$b-$a'];
    if (x == 'c' || y == 'c') return 'connected';
    return x == '>' ? 'sent' : y == '>' ? 'received' : 'none';
  }

  bool _isVideo(Json x) => (x['media'] as List).any((m) => m['type'] == 'video');
  bool _runs(Json x) => x['group'] != null ? const ['admin', 'moderator'].contains(_role(_find(groups, x['group']))) : x['community'] != null && _find(communities, x['community'])['owner'] == _uid;
  int get _secs => DateTime.now().millisecondsSinceEpoch ~/ 1000;
  Json _chatMessage(int chat, int id) => (_find(chats, chat)['messages'] as List).cast<Json>().firstWhere((m) => m['id'] == id && m['unsent'] != true, orElse: () => _fail(404, 'This is no longer available.'));
  Iterable<Json> _visible() {
    final l = posts.where((x) => x['waiting'] != true && !(_hidden[_uid]?.contains(x['id']) ?? false) && !(_muted[_uid]?.contains(x['by']) ?? false) && !_blocked(_uid, x['by'])).toList();
    return l..sort((a, b) => (b['created_at'] as String).compareTo(a['created_at']));
  }

  Json _post(Json x) {
    final react = (x['react'] as Map?) ?? {};
    final g = x['group'] == null ? null : _find(groups, x['group']), c = x['community'] == null ? null : _find(communities, x['community']);
    return {
      'id': x['id'], 'kind': x['kind'] ?? 'normal', 'title': x['title'] ?? '', 'text': x['text'], 'created_at': x['created_at'], 'author': _user(_find(users, x['by'])),
      'media': [for (final m in x['media'] as List) m['type'] == 'video' ? {'type': 'video', ..._video(_find(videos, m['id']))} : m],
      'place': g != null ? {'type': 'group', 'id': g['id'], 'name': g['name']} : c != null ? {'type': 'community', 'id': c['id'], 'name': c['name']} : null,
      'poll': x['poll'] == null ? null : {...x['poll'] as Map, 'my_vote': (x['voted'] as Map?)?[_uid]},
      'shared_post': x['shared'] == null || !posts.any((s) => s['id'] == x['shared']) ? null : _post(_find(posts, x['shared'])),
      'my_reaction': react[_uid], 'reactions_count': (x['base'] ?? 0) + react.length, 'comments_count': (x['base_comments'] ?? 0) + comments.where((k) => k['post'] == x['id']).length,
      'saved': _saved[_uid]?.contains(x['id']) ?? false, 'pinned': x['pinned'] == true,
      'status': x['waiting'] == true ? 'waiting' : 'live', 'category': x['category'], 'edited': x['edited'] == true, 'can_manage': _runs(x),
      'event': x['kind'] != 'event' ? null : {'at': x['event_at'], 'place': x['event_place'] ?? '', for (final t in ['going', 'interested']) '${t}_count': (x['base_$t'] ?? 0) + ((x['answers'] as Map?) ?? {}).values.where((v) => v == t).length, 'my_answer': (x['answers'] as Map?)?[_uid]},
    };
  }

  Json _createPost(Json b) {
    if ('${b['text'] ?? ''}'.trim().isEmpty && (b['media_ids'] as List? ?? []).isEmpty && b['poll'] == null && b['shared_post_id'] == null) _fail(422, 'Write something or add a photo first.');
    final id = _next, media = <Json>[];
    for (final m in b['media_ids'] as List? ?? []) {
      final f = _media[m]!;
      if (f['type'] == 'video') { videos.firstWhere((v) => v['id'] == f['id'])['post_id'] = id; media.add({'type': 'video', 'id': f['id']}); } else { media.add(f); }
    }
    final poll = b['poll'] as Map?;
    final x = <String, dynamic>{
      'id': id, 'by': _uid, 'text': b['text'] ?? '', 'created_at': _now, 'media': media, 'audience': b['audience'], 'group': b['group_id'], 'community': b['community_id'], 'shared': b['shared_post_id'],
      'kind': const ['notice', 'event'].contains(b['category']) ? b['category'] : 'normal', 'title': b['title'] ?? '', 'category': b['category'], 'event_at': b['event_at'], 'event_place': b['event_place'],
      if (b['group_id'] != null && _find(groups, b['group_id'])['approve_posts'] == true && !const ['admin', 'moderator'].contains(_role(_find(groups, b['group_id'])))) 'waiting': true,
      if (poll != null) 'poll': {'question': poll['question'], 'ends_at': DateTime.now().add(const Duration(days: 7)).toUtc().toIso8601String(), 'options': [for (final (i, t) in (poll['options'] as List).indexed) {'id': i + 1, 'text': t, 'votes': 0}]},
    };
    posts.add(x);
    return _ok(_post(x));
  }

  Json _comment(Json c) => {'id': c['id'], 'parent_id': c['parent_id'], 'text': c['text'], 'created_at': c['created_at'], 'author': _user(_find(users, c['by'])), 'liked': (c['likes'] as Set).contains(_uid), 'likes_count': (c['likes'] as Set).length, 'edited': c['edited'] == true};
  Json _video(Json v) => {...v, 'author': _user(_find(users, v['by']))}..remove('by');
  String _role(Json g) => (g['roles'] as Map)[_uid] ?? '';
  Json _group(Json g) => {for (final e in g.entries) if (e.key != 'roles' && e.key != 'asked') e.key: e.value, 'membership': _role(g).isNotEmpty ? _role(g) : (g['asked'] as Set).contains(_uid) ? 'asked' : 'none', 'invite_url': '${AppConfig.shareBaseUrl}/group/${g['id']}'};
  Json _community(Json c) => {...c, 'joined': (c['joined'] as Set).contains(_uid), 'can_post': (c['joined'] as Set).contains(_uid), 'can_notice': (c['joined'] as Set).contains(_uid) && (_me['role'] == 'teacher' || c['owner'] == _uid), 'can_manage': c['owner'] == _uid};

  // ---- chat
  List<Json> _myChats() => chats.where((c) => (c['members'] as List).contains(_uid)).toList();
  String _lastAt(Json c) => (c['messages'] as List).isEmpty ? _now : (c['messages'] as List).last['created_at'];
  Json _direct(int other) {
    final c = chats.where((c) => c['type'] == 'direct' && (c['members'] as List).contains(_uid) && (c['members'] as List).contains(other)).firstOrNull;
    if (c != null) return c;
    final x = <String, dynamic>{'id': _next, 'type': 'direct', 'members': [_uid, other], 'messages': <Json>[]};
    chats.add(x);
    return x;
  }

  Json _chat(Json c) {
    final others = [for (final i in c['members'] as List) if (i != _uid) _user(_find(users, i))];
    final msgs = c['messages'] as List;
    return {'id': c['id'], 'type': c['type'], 'title': c['type'] == 'direct' ? others.first['name'] : c['title'], 'people': others.take(3).toList(), 'members_count': c['members_count'] ?? (c['members'] as List).length, 'active_count': c['active_count'] ?? 0, 'group_id': c['group_id'], 'unread_count': (c['unread'] as Map?)?[_uid] ?? 0, 'muted': (c['muted'] as Map?)?[_uid] ?? false, 'last_message': msgs.isEmpty ? null : _message(msgs.last)};
  }

  Json? _quote(dynamic m) => m == null ? null : {'id': m['id'], 'type': m['type'], 'text': m['text'], 'name': _find(users, m['by'])['name']};
  List<Json> _faces(Map r) => [for (final t in {...r.values}) {'type': t, 'count': r.values.where((v) => v == t).length}];
  Json _message(dynamic m) => {'unsent': m['unsent'] == true, 'reply_to': _quote(m['reply']), 'reactions': _faces((m['react'] as Map?) ?? {}), 'my_reaction': (m['react'] as Map?)?[_uid], 'id': m['id'], 'type': m['type'], 'text': m['text'], 'created_at': m['created_at'], 'media_url': m['media_url'], 'thumb_url': m['thumb_url'], 'video_id': m['video_id'], 'duration': m['duration'], 'sender': _user(_find(users, m['by'])), 'seen': m['seen'] ?? true};
  Json _addMessage(Json c, Json b, {int? by}) {
    final f = _media[b['media_id']];
    final m = <String, dynamic>{'id': _next, 'by': by ?? _uid, 'type': b['type'] ?? 'text', 'text': b['text'] ?? '', 'created_at': _now, 'media_url': f?['url'], 'thumb_url': f?['thumb_url'], 'duration': b['duration'] ?? f?['duration'] ?? 0, 'seen': false, 'reply': (c['messages'] as List).where((m) => m['id'] == b['reply_to_id']).firstOrNull};
    if (f?['type'] == 'video') m['video_id'] = f!['id'];
    (c['messages'] as List).add(m);
    return m;
  }

  void _replyLater(Json c, int from) {
    const lines = ['Accha, bujhte parsi.', 'Thik ache, ami dekhe janacchi.', 'Darun! Kal kotha bolbo.', 'Dhonnobad.'];
    final other = (c['members'] as List).firstWhere((i) => i != from);
    Future<void>.delayed(const Duration(seconds: 3), () {
      for (final m in c['messages'] as List) { if (m['by'] == from) m['seen'] = true; }
      _addMessage(c, {'type': 'text', 'text': lines[_id % lines.length]}, by: other);
    });
  }

  // ---- video upload in pieces
  Json _upload(String method, List<String> p, Json q, Json b, Uint8List? bytes) {
    if (p.length == 1) {
      if ((b['size'] as int) > AppConfig.maxVideoBytes) _fail(422, 'The limit is 1 GB.');
      final id = 'up$_next';
      _uploads[id] = {'id': id, 'received': 0, 'size': b['size'], 'name': b['name']};
      return _ok(_uploads[id]);
    }
    final u = _uploads[p[1]] ?? _fail(404, 'Upload not found.');
    if (method == 'PUT' && q['offset'] == u['received']) u['received'] += bytes!.length;
    if (p.length == 3 && p[2] == 'finish') {
      if (u['received'] != u['size']) _fail(422, 'The upload is not complete yet.');
      final id = _next;
      final v = <String, dynamic>{'id': id, 'by': _uid, 'title': b['title'], 'description': b['description'], 'thumb_url': null, 'url': _local('${b['local_path'] ?? ''}'), 'duration': b['duration'] ?? 0, 'views_count': 0, 'created_at': _now, 'post_id': 0};
      videos.add(v);
      _media[id] = {'id': id, 'type': 'video', 'url': v['url'], 'thumb_url': null, 'duration': v['duration']};
      return _ok(_media[id]);
    }
    return _ok(u);
  }

  String _local(String path) => path.isEmpty || path.startsWith('blob:') || path.startsWith('http') || path.startsWith('asset:') ? path : 'file:$path';

  /// Pages of 10. The cursor is the number of items already sent.
  Json _paged(List<Json> l, Json q, Json Function(Json) f) {
    final from = int.tryParse('${q['cursor'] ?? 0}') ?? 0, to = min(from + 10, l.length);
    return _ok([for (final x in l.sublist(min(from, l.length), to)) f(x)], {'next_cursor': to < l.length ? '$to' : null, 'total': l.length});
  }
}
