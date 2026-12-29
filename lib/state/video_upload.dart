import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart' show XFile;
import '../core/config.dart';
import '../data/api_client.dart';
import '../data/models.dart';
import '../data/repositories.dart';

enum UploadStage { empty, tooBig, uploading, paused, failed, ready }

/// Sends a video of up to 1 GB in 4 MB pieces. After a pause or a lost
/// connection it asks the server how much arrived and continues from there.
class VideoUpload extends ChangeNotifier {
  VideoUpload(this._repo, {this.maxBytes = AppConfig.maxVideoBytes, this.pieceBytes = AppConfig.uploadChunkBytes});
  final MediaRepo _repo;
  final int maxBytes, pieceBytes;

  UploadStage stage = UploadStage.empty;
  XFile? file;
  int size = 0, sent = 0;
  String? _id;
  int _run = 0;
  bool _closed = false;
  double get progress => size == 0 ? 0 : sent / size;

  void _to(UploadStage s) {
    stage = s;
    if (!_closed) notifyListeners();
  }

  Future<void> choose(XFile f) async {
    _run++;
    file = f;
    size = await f.length();
    sent = 0;
    _id = null;
    if (size > maxBytes) return _to(UploadStage.tooBig);
    await resume();
  }

  void pause() {
    _run++;
    _to(UploadStage.paused);
  }

  Future<void> resume() async {
    final run = ++_run;
    _to(UploadStage.uploading);
    try {
      if (_id == null) {
        final s = await _repo.start(name: file!.name, size: size);
        _id = s.id;
        sent = s.received;
      } else {
        sent = (await _repo.status(_id!)).received;
      }
      while (sent < size) {
        if (run != _run) return;
        final end = sent + pieceBytes > size ? size : sent + pieceBytes;
        final b = BytesBuilder(copy: false);
        await for (final part in file!.openRead(sent, end)) {
          b.add(part);
        }
        final s = await _repo.piece(_id!, sent, b.takeBytes());
        if (run != _run) return;
        if (s.received <= sent) throw ApiException('The upload stopped. Try again.', status: 500);
        sent = s.received;
        if (!_closed) notifyListeners();
      }
      if (run == _run) _to(UploadStage.ready);
    } catch (_) {
      if (run == _run) _to(UploadStage.failed);
    }
  }

  Future<Media> finish({required String title, required String description, int duration = 0}) =>
      _repo.finish(_id!, title: title, description: description, duration: duration, localPath: AppConfig.useSample ? file!.path : null);

  @override
  void dispose() {
    _closed = true;
    _run++;
    super.dispose();
  }
}
