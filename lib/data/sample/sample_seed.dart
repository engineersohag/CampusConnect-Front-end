import '../models.dart';

/// Starting content for the sample backend. Same people and posts as the approved design.
const sampleMeta = {
  'institutes': ['Dhaka Polytechnic Institute', 'Rajshahi Polytechnic Institute', 'Chattogram Polytechnic Institute', 'Bogura Polytechnic Institute', 'Khulna Polytechnic Institute'],
  'technologies': ['Computer', 'Electrical', 'Civil', 'Mechanical', 'Electronics', 'Power'],
  'sessions': ['2026-27', '2025-26', '2024-25', '2023-24', '2022-23', '2021-22'],
  'positions': ['Instructor', 'Junior instructor', 'Chief instructor', 'Principal'],
  'districts': ['Dhaka', 'Gazipur', 'Chattogram', 'Khulna', 'Rajshahi', 'Sylhet', 'Outside Bangladesh'],
};

String pic(String n) => 'asset:assets/sample/pics/$n.png';
String face(String n) => 'asset:assets/sample/avatars/$n.png';

const _dpi = 'Dhaka Polytechnic Institute';

Json _u(int id, String key, String name, String role, String tech, {int? sem, int? year, String job = '', String company = '', String city = 'Dhaka', String position = '', bool verified = false, bool mentoring = false, bool online = false, String headline = '', int connections = 60, String cover = 'campus', String roll = '', List<Json> work = const []}) => {
      'id': id, 'name': name, 'role': role, 'technology': tech, 'institute': _dpi, 'avatar_url': face(key), 'cover_url': pic(cover),
      'semester': sem, 'passing_year': year, 'job_title': job, 'company': company, 'city': city, 'position': position, 'verified': verified,
      'open_to_mentoring': mentoring, 'open_to_work': false, 'online': online, 'headline': headline, 'about': '', 'skills': <String>[],
      'connections_count': connections, 'session': sem == null ? '' : '2023-24', 'roll': roll, 'email': '$key@example.com',
      'email_verified': true, 'roll_verified': role != 'teacher' && roll.isNotEmpty, 'review_status': verified ? 'approved' : 'none', 'password': 'campus2026', 'work': work,
      'education': [
        if (role == 'alumni') {'title': _dpi, 'place': 'Diploma in $tech Technology', 'period': 'Passed $year'},
        if (role == 'student') {'title': _dpi, 'place': '$tech Technology', 'period': 'Session 2023-24'},
      ],
    };

List<Json> seedUsers() => [
      _u(1, 'tanvir', 'Tanvir Hasan', 'student', 'Computer', sem: 5, roll: '512847', connections: 128, headline: 'Flutter learner, CST 5th semester. Looking for an internship in Dhaka.')
        ..addAll({'email': 'tanvir.cst@example.com', 'skills': ['Flutter', 'Laravel', 'Networking'], 'open_to_work': true, 'celebration': {'type': 'semester', 'semester': 5}, 'about': 'Learning app development. Looking for an internship in Dhaka.'}),
      _u(2, 'nusrat', 'Nusrat Jahan', 'alumni', 'Electrical', year: 2016, job: 'Design engineer', company: 'Meghna Solar Works', city: 'Gazipur', verified: true, mentoring: true, online: true, connections: 612, cover: 'solar', roll: '271604', headline: 'Design engineer in solar power. Happy to review CVs of final year students.', work: [
        {'title': 'Design engineer', 'place': 'Meghna Solar Works, Gazipur', 'period': '2019 to now'},
        {'title': 'Junior engineer', 'place': 'Padma Switchgear', 'period': '2016 to 2019'},
      ]),
      _u(3, 'rafi', 'Rafiul Islam', 'alumni', 'Civil', year: 2014, job: 'Site engineer', mentoring: true, online: true, connections: 243, headline: 'Site engineer in Dhaka. Civil Technology, passed 2014.', work: [
        {'title': 'Site engineer', 'place': 'Dhaka', 'period': '2018 to now'},
      ])
        ..addAll({'email': 'rafiul.civil@example.com'}),
      _u(4, 'kamrul', 'Md. Kamrul Hasan', 'teacher', 'Mechanical', position: 'Instructor', verified: true, connections: 840, cover: 'lab', headline: 'Workshop and machine tools. I post every practical class.')..addAll({'email': 'kamrul.mech@example.com'}),
      _u(5, 'sadia', 'Sadia Afrin', 'student', 'Computer', sem: 7, roll: '498120', online: true, connections: 215, cover: 'circuit', headline: 'Robotics club, CST 7th semester.'),
      _u(6, 'imran', 'Imran Hossain', 'student', 'Electronics', sem: 7, roll: '498355', online: true, connections: 176, cover: 'circuit', headline: 'Electronics 7th semester. Power circuits.'),
      _u(7, 'mitu', 'Mitu Akter', 'student', 'Civil', sem: 3, roll: '530411', online: true, connections: 64, headline: 'Civil 3rd semester.'),
      _u(8, 'shakil', 'Shakil Ahmed', 'alumni', 'Computer', year: 2018, job: 'Web developer', city: 'Sylhet', connections: 390, cover: 'circuit', headline: 'Free Laravel class every Friday at 9 PM.', work: [
        {'title': 'Web developer', 'place': 'Sylhet', 'period': '2018 to now'},
      ]),
      _u(9, 'farhana', 'Farhana Yasmin', 'teacher', 'Electronics', position: 'Instructor', verified: true, online: true, connections: 505, cover: 'lab', headline: 'Electronics. Lab manuals and exam help.'),
      _u(10, 'arif', 'Arif Chowdhury', 'alumni', 'Electrical', year: 2012, job: 'Plant manager', city: 'Khulna', verified: true, mentoring: true, connections: 720, cover: 'reunion', headline: 'Plant manager. Organising the 2026 reunion.', work: [
        {'title': 'Plant manager', 'place': 'Khulna', 'period': '2017 to now'},
      ]),
      _u(11, 'ritu', 'Ritu Das', 'student', 'Civil', sem: 3, roll: '530502'),
      _u(12, 'sabbir', 'Sabbir Rahman', 'student', 'Computer', sem: 5, roll: '512902'),
      _u(13, 'polash', 'Polash Mia', 'alumni', 'Mechanical', year: 2016, job: 'Maintenance engineer', city: 'Chattogram'),
      _u(14, 'jui', 'Jui Khatun', 'student', 'Electrical', sem: 5, roll: '513044'),
      _u(15, 'rokeya', 'Rokeya Begum', 'teacher', 'Civil', position: 'Chief instructor', verified: true),
      _u(16, 'rakib', 'Rakib Mia', 'student', 'Power', sem: 3, roll: '531180'),
      _u(17, 'rubel', 'Rubel Hossain', 'alumni', 'Civil', year: 2012, job: 'Contractor', city: 'Rajshahi'),
    ];

/// [me, other, state]; "a>b" means a asked b.
const seedConnections = [
  [1, 2, 'c'], [1, 4, 'c'], [1, 5, 'c'], [1, 6, 'c'], [10, 1, '>'], [7, 1, '>'], [8, 1, '>'],
  [2, 4, 'c'], [3, 4, 'c'], [2, 10, 'c'], [3, 5, 'c'], [2, 3, '>'], [12, 2, '>'], [4, 9, 'c'], [6, 4, 'c'], [16, 4, '>'],
];

const reunionText = 'আমাদের অফিসে ৪ জন ইলেকট্রিক্যাল ইন্টার্ন নিচ্ছি। শেষ সেমিস্টারের ছাত্রছাত্রীরা আমাকে মেসেজ দাও, আমি নিজে CV দেখে দিব।';

String minsAgo(int m) => DateTime.now().subtract(Duration(minutes: m)).toUtc().toIso8601String();
const _h = 60, _d = 1440;

Json _photo(String n) => {'type': 'image', 'url': pic(n)};
Json _video(int id) => {'type': 'video', 'id': id};

List<Json> seedPosts() => [
      {'id': 1, 'by': 2, 'text': reunionText, 'created_at': minsAgo(2 * _h), 'media': [_photo('solar')], 'base': 184, 'base_comments': 43, 'community': 1, 'category': 'job'},
      {'id': 2, 'by': 4, 'text': "Taper turning on the lathe, full class recording. Watch before Sunday's practical.", 'created_at': minsAgo(26 * _h), 'media': [_video(1)], 'base': 312, 'base_comments': 58, 'group': 1, 'react': {1: 'like'}},
      {'id': 3, 'by': 5, 'text': 'Our line follower robot finally finished the track. Thanks to everyone who stayed late in the lab.', 'created_at': minsAgo(30 * _h), 'media': [_photo('circuit')], 'base': 97, 'base_comments': 21},
      {'id': 4, 'by': 8, 'text': 'Free Laravel class every Friday night at 9. Beginners are welcome, bring your questions.', 'created_at': minsAgo(2 * _d), 'media': [], 'base': 266, 'base_comments': 34, 'group': 2},
      {'id': 5, 'by': 1, 'text': 'Final year project er jonno smart irrigation system banacchi. Electrical theke keu team e join korte chaile janio.', 'created_at': minsAgo(3 * _d), 'media': [_photo('circuit')], 'base': 41, 'base_comments': 9},
      {'id': 6, 'by': 3, 'text': 'Civil er jara site visit korte chao, ei shukrobar amar site e aste paro.', 'created_at': minsAgo(3 * _d + 200), 'media': [], 'base': 52, 'base_comments': 14},
      {'id': 7, 'by': 9, 'text': 'When should we hold the extra practical class?', 'created_at': minsAgo(8 * _h), 'media': [], 'base': 12, 'base_comments': 3, 'group': 1, 'only_group': true, 'pinned': true, 'poll': {'question': 'When should we hold the extra practical class?', 'ends_at': DateTime.now().add(const Duration(days: 1)).toUtc().toIso8601String(), 'options': [{'id': 1, 'text': 'Sunday, 10 AM', 'votes': 21}, {'id': 2, 'text': 'Tuesday, 2 PM', 'votes': 13}]}},
      {'id': 8, 'by': 10, 'text': 'Reunion 2026 er registration cholche. Batch er shobaike niye chole ashen.', 'created_at': minsAgo(4 * _d), 'media': [_photo('reunion')], 'base': 420, 'base_comments': 77, 'group': 4},
      {'id': 9, 'by': 15, 'text': 'Kindly bring your registration card to the exam section before 12 January.', 'title': 'Semester final form fill-up', 'kind': 'notice', 'created_at': minsAgo(5 * _h), 'media': [], 'base': 18, 'base_comments': 2, 'community': 1, 'category': 'notice', 'only_group': true},
      {'id': 10, 'by': 5, 'text': 'Data structure er tree chapter ta keu bujhiye dite parben? Kal quiz.', 'created_at': minsAgo(4 * _h), 'media': [], 'base': 23, 'base_comments': 17, 'community': 1, 'category': 'help'},
      {'id': 11, 'by': 10, 'text': 'Bring your family. Registration at the gate from 9 AM.', 'title': 'Alumni reunion 2026', 'kind': 'event', 'event_at': DateTime.now().add(const Duration(days: 38)).toUtc().toIso8601String(), 'event_place': 'Institute field', 'base_going': 64, 'base_interested': 120, 'created_at': minsAgo(2 * _d), 'media': [], 'base': 150, 'base_comments': 12, 'community': 1, 'category': 'event', 'only_group': true},
      {'id': 12, 'by': 2, 'text': 'CV te project er chobi ar tomar kaj ta ki chilo, eta ek line e likhba. Onek help kore.', 'created_at': minsAgo(6 * _d), 'media': [], 'base': 233, 'base_comments': 19},
      {'id': 13, 'by': 6, 'text': 'Power supply board ta first try tei kaj koreche.', 'created_at': minsAgo(5 * _d), 'media': [_photo('lab')], 'base': 66, 'base_comments': 8},
      {'id': 14, 'by': 4, 'text': 'Reading a wiring diagram, step by step.', 'created_at': minsAgo(8 * _d), 'media': [_video(2)], 'base': 142, 'base_comments': 16},
      {'id': 15, 'by': 9, 'text': 'Chapter 4 er lab manual group e diye diyechi. Print kore niye esho.', 'created_at': minsAgo(9 * _d), 'media': [], 'base': 48, 'base_comments': 6},
      {'id': 16, 'by': 13, 'text': 'Maintenance e chakri korte chaile PLC shikho. Amar kache kichu note ache, message dio.', 'created_at': minsAgo(10 * _d), 'media': [], 'base': 118, 'base_comments': 22},
      {'id': 17, 'by': 4, 'text': 'Soldering without cold joints.', 'created_at': minsAgo(12 * _d), 'media': [_video(3)], 'base': 95, 'base_comments': 7},
      {'id': 18, 'by': 7, 'text': 'First survey class! Theodolite ta onek bhari.', 'created_at': minsAgo(13 * _d), 'media': [_photo('campus')], 'base': 39, 'base_comments': 5},
    ];

List<Json> seedVideos() => [
      {'id': 1, 'post_id': 2, 'by': 4, 'title': 'Taper turning on the lathe', 'description': 'Full class recording from the machine shop.', 'thumb_url': pic('lab'), 'url': '', 'duration': 760, 'views_count': 4206, 'created_at': minsAgo(26 * _h)},
      {'id': 2, 'post_id': 14, 'by': 4, 'title': 'Reading a wiring diagram', 'description': '', 'thumb_url': pic('solar'), 'url': '', 'duration': 495, 'views_count': 1820, 'created_at': minsAgo(8 * _d)},
      {'id': 3, 'post_id': 17, 'by': 4, 'title': 'Soldering without cold joints', 'description': '', 'thumb_url': pic('circuit'), 'url': '', 'duration': 362, 'views_count': 960, 'created_at': minsAgo(12 * _d)},
    ];

List<Json> seedComments() => [
      {'id': 1, 'post': 1, 'by': 6, 'text': 'আপু, ৭ম সেমিস্টারের ইলেকট্রনিক্স থেকে আবেদন করা যাবে?', 'created_at': minsAgo(60), 'likes': <int>{1}},
      {'id': 2, 'post': 1, 'by': 2, 'parent_id': 1, 'text': 'হ্যাঁ ইমরান, পাওয়ার সার্কিটের ধারণা থাকলেই হবে।', 'created_at': minsAgo(48), 'likes': <int>{}},
      {'id': 3, 'post': 1, 'by': 4, 'text': 'Good opportunity. I will share this with the final year section.', 'created_at': minsAgo(30), 'likes': <int>{}},
    ];

List<Json> seedStories() => [
      {'id': 1, 'by': 2, 'text': '১০ বছর পর আবার ক্যাম্পাসে। চায়ের দোকানটা এখনো আছে!', 'media_url': pic('story'), 'created_at': minsAgo(3 * _h)},
      {'id': 2, 'by': 2, 'text': 'Solar site e ajker kaj shesh.', 'media_url': pic('solar'), 'created_at': minsAgo(2 * _h)},
      {'id': 3, 'by': 6, 'text': 'Lab exam shesh, ekhon ghum.', 'background': 'gold', 'created_at': minsAgo(5 * _h)},
      {'id': 4, 'by': 9, 'text': 'Sunday extra class, 10 AM', 'background': 'teal', 'created_at': minsAgo(6 * _h)},
      {'id': 5, 'by': 3, 'text': 'New site, new shoes.', 'media_url': pic('campus'), 'created_at': minsAgo(9 * _h), 'seen': <int>{1}},
      {'id': 6, 'by': 5, 'text': 'Robot ta ghure dariyeche!', 'media_url': pic('circuit'), 'created_at': minsAgo(12 * _h), 'seen': <int>{1}},
    ];

List<Json> seedGroups() => [
      {'id': 1, 'name': '5th semester workshop', 'about': 'Practical classes, files and dates.', 'cover_url': pic('lab'), 'privacy': 'private', 'members_count': 48, 'new_posts_count': 6, 'chat_id': 2, 'approve_posts': true, 'teachers_only': false, 'roles': {1: 'member', 4: 'admin', 9: 'moderator', 6: 'member', 7: 'member'}, 'asked': <int>{5, 16}},
      {'id': 2, 'name': 'Laravel learners BD', 'about': 'Weekly class and code review.', 'cover_url': pic('circuit'), 'privacy': 'public', 'members_count': 1240, 'new_posts_count': 22, 'approve_posts': false, 'teachers_only': false, 'roles': {1: 'member', 8: 'admin', 5: 'member'}, 'asked': <int>{}},
      {'id': 3, 'name': 'Smart irrigation team', 'about': 'Final year project work and files.', 'cover_url': pic('solar'), 'privacy': 'private', 'members_count': 5, 'new_posts_count': 0, 'chat_id': 5, 'approve_posts': false, 'teachers_only': false, 'roles': {1: 'admin', 7: 'member', 5: 'member'}, 'asked': <int>{6, 14}},
      {'id': 4, 'name': 'Electrical 2016 reunion', 'about': 'Date, place and photos.', 'cover_url': pic('reunion'), 'privacy': 'private', 'members_count': 86, 'new_posts_count': 3, 'approve_posts': false, 'teachers_only': false, 'roles': {2: 'member', 10: 'admin'}, 'asked': <int>{}},
      {'id': 5, 'name': 'Dhaka Polytechnic debate', 'about': 'Practice every Tuesday.', 'cover_url': pic('campus'), 'privacy': 'public', 'members_count': 212, 'new_posts_count': 0, 'approve_posts': false, 'teachers_only': false, 'roles': {15: 'admin'}, 'asked': <int>{}},
    ];

const seedFiles = {
  1: [
    {'name': 'Lab manual, chapter 4.pdf', 'size': 2516582, 'uploaded_by': 'Farhana Yasmin', 'url': ''},
    {'name': 'Class routine.xlsx', 'size': 38912, 'uploaded_by': 'Sadia Afrin', 'url': ''},
    {'name': 'Lathe practical.mp4', 'size': 775946240, 'uploaded_by': 'Md. Kamrul Hasan', 'url': ''},
  ],
};

List<Json> seedCommunities() => [
      {'id': 1, 'name': 'Dhaka Polytechnic Institute', 'about': 'Students, teachers and alumni of the institute.', 'cover_url': pic('campus'), 'members_count': 1640, 'official': true, 'owner': 4, 'joined': <int>{1, 2, 3, 4}},
      {'id': 2, 'name': 'Computer Technology BD', 'about': '', 'cover_url': pic('circuit'), 'members_count': 964, 'official': true, 'joined': <int>{1}},
      {'id': 3, 'name': 'Polytechnic alumni, Dhaka city', 'about': '', 'cover_url': pic('reunion'), 'members_count': 418, 'official': false, 'owner': 1, 'joined': <int>{1, 2, 3}},
      {'id': 4, 'name': 'Women in engineering', 'about': '', 'cover_url': pic('solar'), 'members_count': 702, 'official': false, 'joined': <int>{2}},
      {'id': 5, 'name': 'Civil Technology BD', 'about': '', 'cover_url': pic('campus'), 'members_count': 811, 'official': true, 'joined': <int>{3}},
      {'id': 6, 'name': 'Job preparation', 'about': '', 'cover_url': pic('lab'), 'members_count': 1305, 'official': false, 'joined': <int>{}},
    ];

Json _m(int id, int by, String text, int mins, {String type = 'text', String? url, String? thumb, int? video, int duration = 0}) => {'id': id, 'by': by, 'type': type, 'text': text, 'created_at': minsAgo(mins), 'media_url': url, 'thumb_url': thumb, 'video_id': video, 'duration': duration};

List<Json> seedChats() => [
      {'id': 1, 'type': 'direct', 'members': [1, 2], 'unread': {1: 2}, 'messages': [
        _m(1, 1, 'Assalamu alaikum apu, internship post ta dekhlam. Ami CST theke, apply kora jabe?', 40),
        _m(2, 2, 'Walaikum assalam Tanvir. Monitoring software er kaj ache, korte parba.', 32),
        _m(3, 2, 'Age kono project korecho?', 31),
        _m(4, 1, '', 20, type: 'image', url: pic('circuit')),
        _m(5, 1, 'Ji, smart irrigation. Sensor theke app porjonto amra korchi.', 19),
        _m(6, 2, '', 5, type: 'audio', duration: 18),
        _m(7, 2, 'CV ta PDF kore pathao', 2),
      ]},
      {'id': 2, 'type': 'group', 'title': '5th semester workshop', 'group_id': 1, 'members': [1, 4, 6, 9], 'members_count': 48, 'active_count': 9, 'unread': {1: 1}, 'messages': [
        _m(11, 4, 'Lathe practical er video group e diyechi. Class er age sobai dekhe asbe.', 55),
        _m(12, 4, '', 54, type: 'video', thumb: pic('lab'), video: 1, duration: 760),
        _m(13, 1, 'Sir, taper angle er formula ta ki exam e asbe?', 30),
        _m(14, 9, 'Hae, chapter 4 er shob formula dekhe nio.', 22),
        _m(15, 6, 'Sir, video ta peyechi', 14),
      ]},
      {'id': 3, 'type': 'direct', 'members': [1, 5], 'messages': [_m(21, 5, 'Kal lab e ashcho?', 70), _m(22, 1, 'Kal lab e dekha hobe', 62)]},
      {'id': 4, 'type': 'direct', 'members': [1, 4], 'messages': [_m(31, 4, 'Report ta Sunday er moddhe dio', 180)]},
      {'id': 5, 'type': 'group', 'title': 'Smart irrigation team', 'group_id': 3, 'members': [1, 7, 5], 'members_count': 5, 'active_count': 2, 'messages': [_m(41, 7, '', 1600, type: 'image', url: pic('solar'))]},
      {'id': 6, 'type': 'direct', 'members': [1, 3], 'messages': [_m(51, 3, 'Site visit e aste paro', 2900)]},
      {'id': 7, 'type': 'direct', 'members': [3, 4], 'messages': [_m(61, 4, 'Rafiul, final year er sathe ekta site visit kora jay?', 200)]},
    ];

List<Json> seedNotices() => [
      {'id': 1, 'to': 1, 'type': 'like', 'actor': 2, 'body': 'and 12 others liked your post about the irrigation project', 'created_at': minsAgo(5), 'link': '/post/5'},
      {'id': 2, 'to': 1, 'type': 'connection_accepted', 'actor': 6, 'body': 'accepted your connection', 'created_at': minsAgo(20), 'link': '/profile/6'},
      {'id': 3, 'to': 1, 'type': 'mention', 'actor': 4, 'body': 'mentioned you in 5th semester workshop', 'created_at': minsAgo(60), 'link': '/group/1', 'mention': true},
      {'id': 4, 'to': 1, 'type': 'comment', 'actor': 5, 'body': 'mentioned you in a comment: "Tanvir knows this well"', 'created_at': minsAgo(26 * _h), 'link': '/post/3', 'mention': true, 'read': true},
      {'id': 5, 'to': 1, 'type': 'group_invite', 'actor': 10, 'body': 'invited you to Electrical 2016 reunion', 'created_at': minsAgo(28 * _h), 'link': '/group/4', 'read': true},
      {'id': 6, 'to': 1, 'type': 'share', 'actor': 7, 'body': 'shared your post', 'created_at': minsAgo(2 * _d), 'link': '/post/5', 'read': true},
      {'id': 7, 'to': 1, 'type': 'semester', 'semester': 5, 'body': '', 'created_at': minsAgo(5 * _d), 'link': '/semester/5', 'read': true},
      {'id': 8, 'to': 2, 'type': 'like', 'actor': 1, 'body': 'and 184 others liked your post', 'created_at': minsAgo(60), 'link': '/post/1'},
      {'id': 9, 'to': 3, 'type': 'connection_request', 'actor': 2, 'body': 'wants to connect', 'created_at': minsAgo(90), 'link': '/network'},
      {'id': 10, 'to': 4, 'type': 'comment', 'actor': 6, 'body': 'commented on your video', 'created_at': minsAgo(30), 'link': '/post/2'},
    ];
