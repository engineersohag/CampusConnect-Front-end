import 'dart:convert';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart' show XFile;
import 'package:sutro/data/api_client.dart';
import 'package:sutro/data/models.dart';
import 'package:sutro/data/repositories.dart';
import 'package:sutro/data/sample/sample_backend.dart';
import 'package:sutro/state/video_upload.dart';

/// Answers like a Laravel server and remembers what the app sent.
class FakeServer implements HttpClientAdapter {
  FakeServer(this.answer);
  final (int, Object) Function(RequestOptions o, List<int> body) answer;
  final seen = <RequestOptions>[];
  final bodies = <List<int>>[];
  @override
  Future<ResponseBody> fetch(RequestOptions o, Stream<Uint8List>? s, Future<void>? cancel) async {
    final b = <int>[];
    if (s != null) {
      await for (final x in s) {
        b.addAll(x);
      }
    }
    seen.add(o);
    bodies.add(b);
    final (status, json) = answer(o, b);
    return ResponseBody.fromString(jsonEncode(json), status, headers: {'content-type': ['application/json']});
  }

  @override
  void close({bool force = false}) {}
}

(ApiClient, FakeServer) live((int, Object) Function(RequestOptions o, List<int> body) answer) {
  final s = FakeServer(answer);
  final dio = Dio(BaseOptions(baseUrl: 'https://api.test/api/v1'))..httpClientAdapter = s;
  return (ApiClient(HttpTransport('https://api.test/api/v1', dio: dio)), s);
}

/// Fails after [failAfter] pieces, like a lost connection.
class DroppingTransport implements Transport {
  DroppingTransport(this.inner, this.failAfter);
  final Transport inner;
  int failAfter;
  int pieces = 0;
  @override
  Future<Json> send(String method, String path, {Json? query, Json? body, XFile? file, Uint8List? bytes, String? token}) {
    if (bytes != null) {
      pieces++;
      if (failAfter-- == 0) throw ApiException('No internet');
    }
    return inner.send(method, path, query: query, body: body, file: file, bytes: bytes, token: token);
  }
}

void main() {
  group('live Laravel API', () {
    test('sends the token and reads data and cursor', () async {
      final (api, s) = live((_, _) => (200, {'data': [{'id': 7, 'text': 'Hi', 'author': {'id': 1, 'name': 'A', 'role': 'student'}}], 'meta': {'next_cursor': 'abc'}}));
      api.token = 't0k';
      final page = await Repos(api).posts.list('/feed', query: {'type': null});
      expect(s.seen.single.uri.toString(), 'https://api.test/api/v1/feed');
      expect(s.seen.single.headers['Authorization'], 'Bearer t0k');
      expect(page.items.single.text, 'Hi');
      expect(page.next, 'abc');
    });

    test('shows Laravel validation messages', () async {
      final (api, _) = live((_, _) => (422, {'message': 'The given data was invalid.', 'errors': {'email': ['This email is taken.']}}));
      await expectLater(api.post('/auth/register', {}), throwsA(isA<ApiException>().having((e) => e.status, 'status', 422).having((e) => e.fields['email'], 'email', 'This email is taken.')));
    });

    test('hides server crash details', () async {
      final (api, _) = live((_, _) => (500, {'message': 'SQLSTATE[42S02]'}));
      await expectLater(api.get('/feed'), throwsA(isA<ApiException>().having((e) => e.message, 'message', isNot(contains('SQL')))));
    });

    test('a 401 logs the member out once a token was used', () async {
      final (api, _) = live((_, _) => (401, {'message': 'Unauthenticated.'}));
      var out = 0;
      api.onLoggedOut = () => out++;
      await expectLater(api.get('/me'), throwsA(isA<ApiException>()));
      expect(out, 0);
      api.token = 'old';
      await expectLater(api.get('/me'), throwsA(isA<ApiException>()));
      expect(out, 1);
    });

    test('sends a photo as a form file', () async {
      final (api, s) = live((_, _) => (200, {'data': {'id': 5, 'type': 'image', 'url': 'u'}}));
      final m = await Repos(api).media.send(XFile.fromData(Uint8List.fromList([1, 2, 3]), name: 'card.jpg'), 'image');
      expect(m.id, 5);
      expect('${s.seen.single.headers['content-type']}', contains('multipart/form-data'));
      expect(latin1.decode(s.bodies.single), contains('name="file"'));
    });

    test('sends a video in pieces with the right offsets', () async {
      var got = 0;
      final (api, s) = live((o, b) {
        if (o.method == 'PUT') got += b.length;
        return (200, {'data': {'id': 'u1', 'received': got}});
      });
      final up = VideoUpload(Repos(api).media, maxBytes: 1024, pieceBytes: 4);
      await up.choose(XFile.fromData(Uint8List(10), name: 'a.mp4'));
      expect(up.stage, UploadStage.ready);
      final puts = s.seen.where((o) => o.method == 'PUT').toList();
      expect([for (final o in puts) o.queryParameters['offset']], [0, 4, 8]);
      expect(puts.last.headers['Content-Length'], 2);
      expect(got, 10);
    });
  });

  group('video upload', () {
    (VideoUpload, DroppingTransport) make(int failAfter, {int maxBytes = 1000}) {
      final t = DroppingTransport(SampleBackend(delay: Duration.zero), failAfter);
      return (VideoUpload(Repos(ApiClient(t)..token = 'sample-1').media, pieceBytes: 100, maxBytes: maxBytes), t);
    }

    test('continues from where the internet stopped', () async {
      final (up, t) = make(3);
      await up.choose(XFile.fromData(Uint8List(1000), name: 'a.mp4'));
      expect(up.stage, UploadStage.failed);
      expect(up.sent, 300);
      await up.resume();
      expect(up.stage, UploadStage.ready);
      expect(t.pieces, 11, reason: '10 pieces and the one that failed');
      expect((await up.finish(title: 'Lathe', description: '')).isVideo, isTrue);
    });

    test('refuses a file over the limit without sending it', () async {
      final (up, t) = make(-1);
      await up.choose(XFile.fromData(Uint8List(1001), name: 'a.mp4'));
      expect(up.stage, UploadStage.tooBig);
      expect(t.pieces, 0);
    });
  });
}
