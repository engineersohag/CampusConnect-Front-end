import '../core/l10n.dart';

typedef Json = Map<String, dynamic>;

List<T> listOf<T>(dynamic v, T Function(Json) f) => [for (final x in (v as List? ?? const [])) f(Map<String, dynamic>.from(x as Map))];
Json? _map(dynamic v) => v == null ? null : Map<String, dynamic>.from(v as Map);
DateTime _date(dynamic v) => v == null ? DateTime.now() : DateTime.parse(v as String).toLocal();
DateTime? _dateOrNull(dynamic v) => v == null ? null : DateTime.parse(v as String).toLocal();

enum Role { student, teacher, alumni }

class Experience {
  Experience({required this.title, required this.place, required this.period});
  final String title, place, period;
  factory Experience.fromJson(Json j) => Experience(title: j['title'] ?? '', place: j['place'] ?? '', period: j['period'] ?? '');
}

class User {
  User(this.j);
  final Json j;
  factory User.fromJson(Json j) => User(j);

  int get id => j['id'];
  String get name => j['name'] ?? '';
  String get firstName => name.replaceFirst('Md. ', '').split(' ').first;
  Role get role => Role.values.byName(j['role'] ?? 'student');
  String? get avatar => j['avatar_url'];
  String? get cover => j['cover_url'];
  String get headline => j['headline'] ?? '';
  String get about => j['about'] ?? '';
  String get city => j['city'] ?? '';
  String get institute => j['institute'] ?? '';
  String get technology => j['technology'] ?? '';
  String get session => j['session'] ?? '';
  int? get semester => j['semester'];
  int? get passingYear => j['passing_year'];
  String get jobTitle => j['job_title'] ?? '';
  String get company => j['company'] ?? '';
  String get position => j['position'] ?? '';

  /// Alumni: card checked by an admin. Teacher: teacher ID checked by an admin.
  bool get verified => j['verified'] == true;
  bool get mentoring => j['open_to_mentoring'] == true;
  bool get openToWork => j['open_to_work'] == true;
  bool get online => j['online'] == true;
  bool get muted => j['muted'] == true;
  bool get following => j['following'] == true;
  int get connections => j['connections_count'] ?? 0;

  /// self, none, sent, received, connected
  String get connection => j['connection'] ?? 'none';
  List<String> get skills => List<String>.from(j['skills'] ?? const []);
  List<Experience> get work => listOf(j['work'], Experience.fromJson);
  List<Experience> get education => listOf(j['education'], Experience.fromJson);

  /// People between me and this member, first to last.
  List<User> get path => listOf(j['connection_path'], User.fromJson);
  DateTime? get nextSemesterAt => _dateOrNull(j['next_semester_at']);

  /// The line under a name, for example "Computer, 5th semester".
  String get subtitle => switch (role) {
        Role.student => semester == null ? technology.tr : '${technology.tr}, ${'{0} semester'.trf([ordinal(semester!)])}',
        Role.teacher => position.isEmpty ? technology.tr : '${position.tr}, ${'{0} Technology'.trf([technology.tr])}',
        Role.alumni => ['${technology.tr}${passingYear == null ? '' : ' ${digits('$passingYear')}'}', if (jobTitle.isNotEmpty) jobTitle.toLowerCase()].join(', '),
      };
}

/// The logged in member: a [User] plus private fields.
class Me extends User {
  Me(super.j);
  factory Me.fromJson(Json j) => Me(j);
  String get email => j['email'] ?? '';
  String get roll => j['roll'] ?? '';
  bool get emailVerified => j['email_verified'] == true;
  bool get rollVerified => j['roll_verified'] == true;

  /// none, pending, approved, rejected
  String get review => j['review_status'] ?? 'none';

  /// What the admin wrote when a card was not accepted.
  String get reviewReason => j['review_reason'] ?? '';

  /// Set by the server once per event: {type: semester|alumni|alumni_verified, semester: 6}
  Json? get celebration => _map(j['celebration']);

  /// Email for everyone. Roll number for students. Teacher ID check for teachers.
  bool get canEnter => emailVerified && switch (role) { Role.student => rollVerified, Role.teacher => verified, Role.alumni => true };
}

class Media {
  Media(this.j);
  final Json j;
  factory Media.fromJson(Json j) => Media(j);
  int get id => j['id'] ?? 0;
  bool get isVideo => j['type'] == 'video';
  String get url => j['url'] ?? '';
  String? get thumb => j['thumb_url'];
  int get seconds => j['duration'] ?? 0;
  String get title => j['title'] ?? '';
}

class PollOption {
  PollOption(this.id, this.text, this.votes);
  final int id, votes;
  final String text;
  factory PollOption.fromJson(Json j) => PollOption(j['id'], j['text'], j['votes'] ?? 0);
}

class Poll {
  Poll({required this.question, required this.options, required this.myVote, required this.endsAt});
  final String question;
  final List<PollOption> options;
  final int? myVote;
  final DateTime? endsAt;
  int get total => options.fold(0, (a, o) => a + o.votes);
  factory Poll.fromJson(Json j) => Poll(question: j['question'] ?? '', options: listOf(j['options'], PollOption.fromJson), myVote: j['my_vote'], endsAt: _dateOrNull(j['ends_at']));
}

class Post {
  Post(this.j);
  final Json j;
  factory Post.fromJson(Json j) => Post(j);
  int get id => j['id'];
  late final User author = User.fromJson(_map(j['author'])!);
  String get text => j['text'] ?? '';
  late final DateTime at = _date(j['created_at']);
  late final List<Media> media = listOf(j['media'], Media.fromJson);
  late final Poll? poll = j['poll'] == null ? null : Poll.fromJson(_map(j['poll'])!);
  late final Post? shared = j['shared_post'] == null ? null : Post.fromJson(_map(j['shared_post'])!);
  int? get placeId => j['place']?['id'];
  String? get placeName => j['place']?['name'];

  /// group or community
  String? get placeType => j['place']?['type'];
  String? get myReaction => j['my_reaction'];
  int get reactions => j['reactions_count'] ?? 0;
  int get comments => j['comments_count'] ?? 0;
  bool get saved => j['saved'] == true;
  bool get pinned => j['pinned'] == true;

  /// normal, notice, event
  String get kind => j['kind'] ?? 'normal';
  String get title => j['title'] ?? '';

  /// True until a group admin approves the post.
  bool get waiting => j['status'] == 'waiting';
  bool get edited => j['edited'] == true;

  /// True when I run the group or community of this post: I may pin it or delete it.
  bool get canManage => j['can_manage'] == true;
  late final EventInfo? event = j['event'] == null ? null : EventInfo(_map(j['event'])!);
  Post copy(Json change) => Post({...j, ...change});
}

/// When and where, and who comes.
class EventInfo {
  EventInfo(this.j);
  final Json j;
  late final DateTime? at = _dateOrNull(j['at']);
  String get place => j['place'] ?? '';
  int get going => j['going_count'] ?? 0;
  int get interested => j['interested_count'] ?? 0;

  /// going, interested or null
  String? get mine => j['my_answer'];
  bool get over => at != null && at!.add(const Duration(hours: 6)).isBefore(DateTime.now());
}

class Comment {
  Comment(this.j);
  final Json j;
  factory Comment.fromJson(Json j) => Comment(j);
  int get id => j['id'];
  int? get parentId => j['parent_id'];
  late final User author = User.fromJson(_map(j['author'])!);
  String get text => j['text'] ?? '';
  late final DateTime at = _date(j['created_at']);
  bool get liked => j['liked'] == true;
  int get likes => j['likes_count'] ?? 0;
  bool get edited => j['edited'] == true;
  Comment copy(Json change) => Comment({...j, ...change});
}

class Story {
  Story(this.j);
  final Json j;
  factory Story.fromJson(Json j) => Story(j);
  int get id => j['id'];
  String get text => j['text'] ?? '';
  String? get mediaUrl => j['media_url'];
  bool get isVideo => j['media_type'] == 'video';

  /// Where the member put the photo and the texts. Older stories have none.
  Object? get layout => j['layout'];

  /// The colour behind everything: blue, gold, teal or black.
  String get background => j['background'] ?? 'blue';
  late final DateTime at = _date(j['created_at']);
  bool get seen => j['seen'] == true;

  /// Only on my own stories.
  int get views => j['views_count'] ?? 0;
  bool get liked => j['liked'] == true;
}

class StoryGroup {
  StoryGroup(this.user, this.stories);
  final User user;
  final List<Story> stories;
  bool get allSeen => stories.every((s) => s.seen);
  factory StoryGroup.fromJson(Json j) => StoryGroup(User.fromJson(_map(j['user'])!), listOf(j['stories'], Story.fromJson));
}

class VideoItem {
  VideoItem(this.j);
  final Json j;
  factory VideoItem.fromJson(Json j) => VideoItem(j);
  int get id => j['id'];
  String get title => j['title'] ?? '';
  String get description => j['description'] ?? '';
  String get url => j['url'] ?? '';
  String? get thumb => j['thumb_url'];
  int get seconds => j['duration'] ?? 0;
  int get views => j['views_count'] ?? 0;
  int get postId => j['post_id'] ?? 0;
  late final DateTime at = _date(j['created_at']);
  late final User author = User.fromJson(_map(j['author'])!);
  late final List<VideoItem> more = listOf(j['more'], VideoItem.fromJson);
}

class Group {
  Group(this.j);
  final Json j;
  factory Group.fromJson(Json j) => Group(j);
  int get id => j['id'];
  String get name => j['name'] ?? '';
  String get about => j['about'] ?? '';
  String? get cover => j['cover_url'];

  /// public, private, hidden
  String get privacy => j['privacy'] ?? 'public';
  int get members => j['members_count'] ?? 0;
  int get newPosts => j['new_posts_count'] ?? 0;

  /// none, asked, member, moderator, admin
  String get membership => j['membership'] ?? 'none';
  bool get joined => const ['member', 'moderator', 'admin'].contains(membership);
  bool get manages => const ['moderator', 'admin'].contains(membership);
  int? get chatId => j['chat_id'];
  bool get approvePosts => j['approve_posts'] == true;
  bool get teachersOnly => j['teachers_only'] == true;
  String get inviteUrl => j['invite_url'] ?? '';
}

class GroupMember {
  GroupMember(this.user, this.role);
  final User user;
  final String role;
  factory GroupMember.fromJson(Json j) => GroupMember(User.fromJson(_map(j['user'])!), j['role'] ?? 'member');
}

class GroupFile {
  GroupFile(this.name, this.url, this.size, this.by);
  final String name, url, by;
  final int size;
  factory GroupFile.fromJson(Json j) => GroupFile(j['name'], j['url'] ?? '', j['size'] ?? 0, j['uploaded_by'] ?? '');
}

class Community {
  Community(this.j);
  final Json j;
  factory Community.fromJson(Json j) => Community(j);
  int get id => j['id'];
  String get name => j['name'] ?? '';
  String get about => j['about'] ?? '';
  String? get cover => j['cover_url'];
  int get members => j['members_count'] ?? 0;
  bool get official => j['official'] == true;
  bool get joined => j['joined'] == true;

  /// True until an admin approves a new community.
  bool get pending => j['status'] == 'pending';
  bool get canPost => joined && j['can_post'] != false;

  /// Teachers and the people who run the community.
  bool get canNotice => j['can_notice'] == true;

  /// I am its owner or a moderator.
  bool get manages => j['can_manage'] == true;
}

class Chat {
  Chat(this.j);
  final Json j;
  factory Chat.fromJson(Json j) => Chat(j);
  int get id => j['id'];
  bool get isGroup => j['type'] == 'group';
  String get title => j['title'] ?? '';

  /// Direct chat: the other person. Group chat: a few faces for the picture.
  late final List<User> people = listOf(j['people'], User.fromJson);
  int get members => j['members_count'] ?? people.length;
  int get active => j['active_count'] ?? 0;
  int get unread => j['unread_count'] ?? 0;
  bool get muted => j['muted'] == true;
  int? get groupId => j['group_id'];
  late final Message? last = j['last_message'] == null ? null : Message.fromJson(_map(j['last_message'])!);
}

class Message {
  Message(this.j);
  final Json j;
  factory Message.fromJson(Json j) => Message(j);
  int get id => j['id'];
  late final User sender = User.fromJson(_map(j['sender'])!);

  /// text, image, video, audio
  String get type => j['type'] ?? 'text';
  String get text => j['text'] ?? '';
  String get url => j['media_url'] ?? '';
  String? get thumb => j['thumb_url'];
  int? get videoId => j['video_id'];
  int get seconds => j['duration'] ?? 0;
  late final DateTime at = _date(j['created_at']);
  bool get seen => j['seen'] == true;

  /// The sender took it back. Its place in the chat stays.
  bool get unsent => j['unsent'] == true;

  /// A few words of the message this one answers.
  late final Quote? replyTo = j['reply_to'] == null ? null : Quote(_map(j['reply_to'])!);

  /// (type, how many), the most used first.
  late final List<(String, int)> reactions = listOf(j['reactions'], (r) => (r['type'] as String, r['count'] as int? ?? 1));
  String? get myReaction => j['my_reaction'];
}

class Quote {
  Quote(this.j);
  final Json j;
  int get id => j['id'];
  String get type => j['type'] ?? 'text';
  String get text => j['text'] ?? '';
  String get name => j['name'] ?? '';
}

/// What one look at a chat brings: new messages, and older ones that changed since the last look.
class ChatNews {
  ChatNews(this.messages, this.changed, this.seenId, this.now);
  final List<Message> messages, changed;
  final int seenId;
  final int? now;
}

class AppNotice {
  AppNotice(this.j);
  final Json j;
  factory AppNotice.fromJson(Json j) => AppNotice(j);
  int get id => j['id'];

  /// like, comment, mention, connection_request, connection_accepted, group_invite, group_request, group_post, share, semester, review
  String get type => j['type'] ?? '';
  late final User? actor = j['actor'] == null ? null : User.fromJson(_map(j['actor'])!);
  String get body => j['body'] ?? '';
  late final DateTime at = _date(j['created_at']);
  bool get read => j['read'] == true;
  bool get isMention => j['mention'] == true;

  /// In-app path to open, for example /post/12
  String get link => j['link'] ?? '';
  int? get semester => j['semester'];
}

class Page<T> {
  Page(this.items, this.next, [this.total]);
  final List<T> items;
  final String? next;
  final int? total;
}

class MetaLists {
  MetaLists(this.j);
  final Json j;
  List<String> _l(String k) => List<String>.from(j[k] ?? const []);
  List<String> get institutes => _l('institutes');
  List<String> get technologies => _l('technologies');
  List<String> get sessions => _l('sessions');
  List<String> get positions => _l('positions');
  List<String> get districts => _l('districts');
}
