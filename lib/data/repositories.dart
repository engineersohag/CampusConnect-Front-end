import 'package:image_picker/image_picker.dart' show XFile;
import 'api_client.dart';
import 'models.dart';

/// Every server call in the app lives in this file. docs/API.md lists the same calls for Laravel.
class Repos {
  Repos(this.api);
  final ApiClient api;
  late final auth = AuthRepo(api);
  late final posts = PostRepo(api);
  late final stories = StoryRepo(api);
  late final people = PeopleRepo(api);
  late final groups = GroupRepo(api);
  late final communities = CommunityRepo(api);
  late final chats = ChatRepo(api);
  late final notices = NoticeRepo(api);
  late final media = MediaRepo(api);
}

Json _d(Json r) => Map<String, dynamic>.from(r['data'] as Map);
Page<T> _page<T>(Json r, T Function(Json) f) => Page(listOf(r['data'], f), r['meta']?['next_cursor'] as String?, r['meta']?['total'] as int?);

class AuthRepo {
  AuthRepo(this._a);
  final ApiClient _a;

  Future<(String, Me)> _session(Future<Json> f) async {
    final d = _d(await f);
    return (d['token'] as String, Me.fromJson(Map<String, dynamic>.from(d['user'] as Map)));
  }

  Future<(String, Me)> login({required String by, required String login, required String password}) => _session(_a.post('/auth/login', {'by': by, 'login': login, 'password': password}));
  Future<(String, Me)> google(String idToken) => _session(_a.post('/auth/google', {'id_token': idToken}));
  Future<(String, Me)> register(Json form) => _session(_a.post('/auth/register', form));
  Future<void> logout() => _a.post('/auth/logout');
  Future<String> forgot(String login) async => _d(await _a.post('/auth/password/forgot', {'login': login}))['masked_email'];
  Future<void> reset(String login, String code, String password) => _a.post('/auth/password/reset', {'login': login, 'code': code, 'password': password});

  Future<Me> me() async => Me.fromJson(_d(await _a.get('/me')));
  Future<Me> update(Json change) async => Me.fromJson(_d(await _a.patch('/me', change)));
  Future<void> deleteAccount() => _a.delete('/me');
  Future<void> sendEmailCode() => _a.post('/me/email/send-code');
  Future<Me> verifyEmail(String code) async => Me.fromJson(_d(await _a.post('/me/email/verify', {'code': code})));
  Future<Me> verifyRoll(String roll, String registration) async => Me.fromJson(_d(await _a.post('/me/roll/verify', {'roll': roll, 'registration_no': registration})));

  /// A card photo for an admin to check. [purpose]: roll, alumni or teacher.
  Future<Me> sendReview({required String purpose, required String documentType, required int mediaId, String roll = '', String note = ''}) async =>
      Me.fromJson(_d(await _a.post('/me/review', {'purpose': purpose, 'document_type': documentType, 'media_id': mediaId, 'roll': roll, 'note': note})));
  Future<void> celebrationSeen() => _a.post('/me/celebration/seen');
  Future<Json> settings() async => _d(await _a.get('/me/settings'));
  Future<Json> saveSettings(Json change) async => _d(await _a.patch('/me/settings', change));

  /// Institute, technology and other pick lists.
  Future<MetaLists> lists() async => MetaLists(_d(await _a.get('/meta')));

  /// Remote switches: ads, ways to log in and size limits.
  Future<Json> config() async => _d(await _a.get('/config'));
}

class PostRepo {
  PostRepo(this._a);
  final ApiClient _a;

  /// [source] is a list address such as /feed, /users/4/posts or /groups/2/posts.
  Future<Page<Post>> list(String source, {String? cursor, Json? query}) async => _page(await _a.get(source, {...?query, 'cursor': cursor}), Post.fromJson);
  Future<Post> one(int id) async => Post.fromJson(_d(await _a.get('/posts/$id')));
  Future<Post> create(Json body) async => Post.fromJson(_d(await _a.post('/posts', body)));
  Future<Post> edit(int id, String text, {String? title, DateTime? eventAt, String? eventPlace}) async => Post.fromJson(_d(await _a.patch('/posts/$id', {'text': text, 'title': ?title, 'event_at': ?eventAt?.toUtc().toIso8601String(), 'event_place': ?eventPlace})));
  Future<Post> pin(int id, bool on) async => Post.fromJson(_d(await _a.put('/posts/$id/pin', {'pinned': on})));

  /// [answer]: going, interested or null to take it back.
  Future<Post> answerEvent(int id, String? answer) async => Post.fromJson(_d(await _a.put('/posts/$id/event-answer', {'answer': answer})));
  Future<Page<(User, String)>> eventAnswers(int id, {String? cursor}) async => _page(await _a.get('/posts/$id/event-answers', {'cursor': cursor}), (j) => (User.fromJson(_d({'data': j['user']})), j['answer'] as String));
  Future<Page<(User, String)>> reactions(int id, {String? cursor}) async => _page(await _a.get('/posts/$id/reactions', {'cursor': cursor}), (j) => (User.fromJson(_d({'data': j['user']})), j['type'] as String));
  Future<void> delete(int id) => _a.delete('/posts/$id');
  Future<void> react(int id, String? type) => _a.put('/posts/$id/reaction', {'type': type});
  Future<void> save(int id, bool on) => _a.put('/posts/$id/save', {'saved': on});
  Future<void> hide(int id) => _a.post('/posts/$id/hide');
  Future<void> report(int id, String reason) => _a.post('/posts/$id/report', {'reason': reason});
  Future<Post> vote(int id, int optionId) async => Post.fromJson(_d(await _a.post('/posts/$id/vote', {'option_id': optionId})));
  Future<void> sendTo(int id, int userId) => _a.post('/posts/$id/send', {'user_id': userId});
  Future<Page<Comment>> comments(int id, {String? cursor}) async => _page(await _a.get('/posts/$id/comments', {'cursor': cursor}), Comment.fromJson);
  Future<Comment> comment(int id, String text, {int? parentId}) async => Comment.fromJson(_d(await _a.post('/posts/$id/comments', {'text': text, 'parent_id': parentId})));
  Future<void> likeComment(int id, bool on) => _a.put('/comments/$id/like', {'liked': on});
  Future<Comment> editComment(int id, String text) async => Comment.fromJson(_d(await _a.patch('/comments/$id', {'text': text})));
  Future<void> deleteComment(int id) => _a.delete('/comments/$id');
  Future<VideoItem> video(int id) async => VideoItem.fromJson(_d(await _a.get('/videos/$id')));
}

class StoryRepo {
  StoryRepo(this._a);
  final ApiClient _a;
  Future<List<StoryGroup>> list() async => listOf((await _a.get('/stories'))['data'], StoryGroup.fromJson);
  Future<void> create({required Json layout, String? background, int? mediaId}) => _a.post('/stories', {'layout': layout, 'background': background, 'media_id': mediaId});
  Future<void> seen(int id) => _a.post('/stories/$id/seen');
  Future<Page<(User, bool)>> viewers(int id, {String? cursor}) async => _page(await _a.get('/stories/$id/viewers', {'cursor': cursor}), (j) => (User.fromJson(_d({'data': j['user']})), j['liked'] == true));
  Future<void> like(int id, bool on) => _a.put('/stories/$id/like', {'liked': on});
  Future<void> reply(int id, String text) => _a.post('/stories/$id/reply', {'text': text});
  Future<void> delete(int id) => _a.delete('/stories/$id');
}

class PeopleRepo {
  PeopleRepo(this._a);
  final ApiClient _a;
  Future<User> one(int id) async => User.fromJson(_d(await _a.get('/users/$id')));

  /// [status]: received or connected.
  Future<Page<User>> connections(String status) async => _page(await _a.get('/connections', {'status': status}), User.fromJson);
  Future<Page<User>> suggestions() async => _page(await _a.get('/suggestions'), User.fromJson);
  Future<Page<User>> alumni({String q = '', String? technology, int? year, bool myInstitute = false, String? cursor}) async =>
      _page(await _a.get('/alumni', {'q': q, 'technology': technology, 'passing_year': year, 'my_institute': myInstitute ? 1 : null, 'cursor': cursor}), User.fromJson);

  /// [action]: request, cancel, accept, ignore or remove. Returns the new state.
  Future<String> connect(int id, String action) async => _d(await _a.put('/users/$id/connection', {'action': action}))['connection'];
  Future<void> follow(int id, bool on) => _a.put('/users/$id/follow', {'following': on});
  Future<void> mute(int id, bool on) => _a.put('/users/$id/mute', {'muted': on});
  Future<void> block(int id, bool on) => _a.put('/users/$id/block', {'blocked': on});
  Future<List<User>> blocked() async => listOf((await _a.get('/me/blocked'))['data'], User.fromJson);
  Future<Page<Media>> photos(int id, {String? cursor}) async => _page(await _a.get('/users/$id/photos', {'cursor': cursor}), Media.fromJson);
  Future<void> report(int id, String reason) => _a.post('/users/$id/report', {'reason': reason});
  Future<SearchResult> search(String q) async {
    final d = _d(await _a.get('/search', {'q': q}));
    return SearchResult(listOf(d['people'], User.fromJson), listOf(d['groups'], Group.fromJson), listOf(d['videos'], VideoItem.fromJson), listOf(d['posts'], Post.fromJson));
  }
}

class SearchResult {
  SearchResult(this.people, this.groups, this.videos, this.posts);
  final List<User> people;
  final List<Group> groups;
  final List<VideoItem> videos;
  final List<Post> posts;
  bool get isEmpty => people.isEmpty && groups.isEmpty && videos.isEmpty && posts.isEmpty;
}

class GroupRepo {
  GroupRepo(this._a);
  final ApiClient _a;

  /// [scope]: mine or suggested.
  Future<List<Group>> list(String scope) async => listOf((await _a.get('/groups', {'scope': scope}))['data'], Group.fromJson);
  Future<Group> one(int id) async => Group.fromJson(_d(await _a.get('/groups/$id')));
  Future<Group> create({required String name, required String about, required String privacy, required bool chat, int? coverId}) async =>
      Group.fromJson(_d(await _a.post('/groups', {'name': name, 'about': about, 'privacy': privacy, 'with_chat': chat, 'cover_id': coverId})));
  Future<Group> update(int id, Json change) async => Group.fromJson(_d(await _a.patch('/groups/$id', change)));
  Future<Group> join(int id) async => Group.fromJson(_d(await _a.post('/groups/$id/join')));
  Future<void> leave(int id) => _a.post('/groups/$id/leave');
  Future<List<GroupMember>> members(int id) async => listOf((await _a.get('/groups/$id/members'))['data'], GroupMember.fromJson);
  /// [role]: admin, moderator or member.
  Future<void> setRole(int id, int userId, String role) => _a.put('/groups/$id/members/$userId', {'role': role});
  Future<void> removeMember(int id, int userId) => _a.delete('/groups/$id/members/$userId');
  Future<List<User>> requests(int id) async => listOf((await _a.get('/groups/$id/requests'))['data'], User.fromJson);
  Future<void> answerRequest(int id, int userId, bool approve) => _a.put('/groups/$id/requests/$userId', {'approve': approve});
  Future<List<Post>> waiting(int id) async => listOf((await _a.get('/groups/$id/waiting'))['data'], Post.fromJson);
  Future<void> answerPost(int id, int postId, bool approve) => _a.put('/groups/$id/waiting/$postId', {'approve': approve});
  Future<void> invite(int id, List<int> userIds) => _a.post('/groups/$id/invite', {'user_ids': userIds});
  Future<List<GroupFile>> files(int id) async => listOf((await _a.get('/groups/$id/files'))['data'], GroupFile.fromJson);
}

class CommunityRepo {
  CommunityRepo(this._a);
  final ApiClient _a;

  /// [scope]: joined or find.
  Future<List<Community>> list(String scope) async => listOf((await _a.get('/communities', {'scope': scope}))['data'], Community.fromJson);
  Future<Community> one(int id) async => Community.fromJson(_d(await _a.get('/communities/$id')));
  Future<Community> create({required String name, required String about, required String topic}) async => Community.fromJson(_d(await _a.post('/communities', {'name': name, 'about': about, 'topic': topic})));
  Future<Community> update(int id, Json change) async => Community.fromJson(_d(await _a.patch('/communities/$id', change)));
  Future<Community> join(int id, bool on) async => Community.fromJson(_d(await _a.put('/communities/$id/membership', {'joined': on})));
}

class ChatRepo {
  ChatRepo(this._a);
  final ApiClient _a;
  Future<List<Chat>> list() async => listOf((await _a.get('/chats'))['data'], Chat.fromJson);
  Future<Chat> one(int id) async => Chat.fromJson(_d(await _a.get('/chats/$id')));

  /// One person opens (or reuses) a private chat, more people make a group chat.
  Future<Chat> open(List<int> userIds, {String name = ''}) async => Chat.fromJson(_d(await _a.post('/chats', {'user_ids': userIds, 'name': name})));

  /// Oldest first. [afterId] returns only newer messages, [beforeId] older ones.
  /// Also the newest message that someone else in the chat has read.
  Future<(List<Message>, int)> messages(int id, {int? afterId, int? beforeId}) async {
    final n = await news(id, afterId: afterId, beforeId: beforeId);
    return (n.messages, n.seenId);
  }

  /// [since] is `now` of the last answer. With [afterId] it also brings older messages that changed after it.
  Future<ChatNews> news(int id, {int? afterId, int? beforeId, int? since}) async {
    final r = await _a.get('/chats/$id/messages', {'after_id': afterId, 'before_id': beforeId, 'since': since}), m = r['meta'] as Map? ?? {};
    return ChatNews(listOf(r['data'], Message.fromJson), listOf(m['changed'], Message.fromJson), m['seen_id'] as int? ?? 0, m['now'] as int?);
  }

  Future<Message> send(int id, {String type = 'text', String text = '', int? mediaId, int? duration, int? replyTo}) async => Message.fromJson(_d(await _a.post('/chats/$id/messages', {'type': type, 'text': text, 'media_id': mediaId, 'duration': duration, 'reply_to_id': ?replyTo})));
  Future<Message> react(int id, int messageId, String? type) async => Message.fromJson(_d(await _a.put('/chats/$id/messages/$messageId/reaction', {'type': type})));
  Future<Message> unsend(int id, int messageId) async => Message.fromJson(_d(await _a.delete('/chats/$id/messages/$messageId')));
  Future<void> read(int id) => _a.post('/chats/$id/read');
  Future<void> mute(int id, bool on) => _a.put('/chats/$id/mute', {'muted': on});
  Future<void> addPeople(int id, List<int> userIds) => _a.post('/chats/$id/people', {'user_ids': userIds});
  Future<void> leave(int id) => _a.post('/chats/$id/leave');
  Future<List<GroupMember>> members(int id) async => listOf((await _a.get('/chats/$id/people'))['data'], GroupMember.fromJson);
  Future<List<Media>> media(int id) async => listOf((await _a.get('/chats/$id/media'))['data'], Media.fromJson);
}

class NoticeRepo {
  NoticeRepo(this._a);
  final ApiClient _a;
  Future<Page<AppNotice>> list({String filter = 'all', String? cursor}) async => _page(await _a.get('/notifications', {'filter': filter, 'cursor': cursor}), AppNotice.fromJson);
  Future<void> readAll() => _a.post('/notifications/read');
  Future<void> read(int id) => _a.post('/notifications/$id/read');

  /// {"notifications": 3, "chats": 2}
  Future<Json> counts() async => _d(await _a.get('/counts'));
}

class MediaRepo {
  MediaRepo(this._a);
  final ApiClient _a;

  /// Photos, card pictures and voice messages: one request.
  Future<Media> send(XFile f, String type) async => Media.fromJson(_d(await _a.upload('/media', f, {'type': type})));

  // Videos: start, send pieces, finish. The server reports how much it has, so a dropped upload continues.
  Future<UploadState> start({required String name, required int size}) async => UploadState.fromJson(_d(await _a.post('/uploads', {'name': name, 'size': size, 'type': 'video'})));
  Future<UploadState> status(String id) async => UploadState.fromJson(_d(await _a.get('/uploads/$id')));
  Future<UploadState> piece(String id, int offset, dynamic bytes) async => UploadState.fromJson(_d(await _a.putBytes('/uploads/$id', bytes, {'offset': offset})));
  Future<Media> finish(String id, {String title = '', String description = '', String? localPath, int duration = 0}) async =>
      Media.fromJson(_d(await _a.post('/uploads/$id/finish', {'title': title, 'description': description, 'duration': duration, 'local_path': ?localPath})));
}

class UploadState {
  UploadState(this.id, this.received);
  final String id;
  final int received;
  factory UploadState.fromJson(Json j) => UploadState('${j['id']}', j['received'] ?? 0);
}
