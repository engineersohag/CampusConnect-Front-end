import 'package:flutter/foundation.dart';
import '../data/models.dart';
import '../data/repositories.dart';

/// Tells open screens that something changed: bus.bump('groups').
class DataBus extends ChangeNotifier {
  final _v = <String, int>{};
  bool _closed = false;
  int version(String topic) => _v[topic] ?? 0;
  void bump(String topic) {
    _v[topic] = version(topic) + 1;
    if (!_closed) notifyListeners(); // A screen may finish its work while the app closes.
  }

  @override
  void dispose() {
    _closed = true;
    super.dispose();
  }
}

/// One copy of every post on screen, so a like shows everywhere at once.
class PostStore extends ChangeNotifier {
  PostStore(this._repo);
  final PostRepo _repo;
  final _posts = <int, Post>{};
  final _gone = <int>{};

  Post? operator [](int id) => _posts[id];
  bool gone(int id) => _gone.contains(id);

  void put(Iterable<Post> list) {
    for (final p in list) {
      _posts[p.id] = p;
    }
    notifyListeners();
  }

  void clear() {
    _posts.clear();
    _gone.clear();
  }

  /// Shows the change at once and takes it back if the server refuses.
  Future<void> _try(int id, Json change, Future<void> Function() call) async {
    final old = _posts[id];
    if (old == null) return;
    _posts[id] = old.copy(change);
    notifyListeners();
    try {
      await call();
    } catch (_) {
      _posts[id] = old;
      notifyListeners();
      rethrow;
    }
  }

  Future<void> react(int id, String? type) {
    final p = _posts[id]!;
    final n = p.reactions + (type == null ? 0 : 1) - (p.myReaction == null ? 0 : 1);
    return _try(id, {'my_reaction': type, 'reactions_count': n}, () => _repo.react(id, type));
  }

  Future<void> save(int id, bool on) => _try(id, {'saved': on}, () => _repo.save(id, on));

  Future<void> vote(int id, int option) async => put([await _repo.vote(id, option)]);

  Future<void> pin(int id, bool on) async => put([await _repo.pin(id, on)]);
  Future<void> answerEvent(int id, String? answer) async => put([await _repo.answerEvent(id, answer)]);

  Future<Post> edit(int id, String text, {String? title, DateTime? eventAt, String? eventPlace}) async {
    final p = await _repo.edit(id, text, title: title, eventAt: eventAt, eventPlace: eventPlace);
    put([p]);
    return p;
  }

  void uncommented(int id, int n) {
    final p = _posts[id];
    if (p != null) put([p.copy({'comments_count': p.comments - n < 0 ? 0 : p.comments - n})]);
  }

  void commented(int id) {
    final p = _posts[id];
    if (p != null) put([p.copy({'comments_count': p.comments + 1})]);
  }

  Future<void> _remove(Iterable<int> ids, Future<void> Function() call) async {
    final l = ids.toList();
    _gone.addAll(l);
    notifyListeners();
    try {
      await call();
    } catch (_) {
      _gone.removeAll(l);
      notifyListeners();
      rethrow;
    }
  }

  Future<void> hide(int id) => _remove([id], () => _repo.hide(id));
  Future<void> delete(int id) => _remove([id], () => _repo.delete(id));
  Future<void> removeAuthor(int userId, Future<void> Function() call) => _remove(_posts.values.where((p) => p.author.id == userId).map((p) => p.id), call);
}
