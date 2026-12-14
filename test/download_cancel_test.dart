import 'dart:async';

import 'package:dr_music_free/data/downloads/download_manager.dart';
import 'package:dr_music_free/data/library/library_repository.dart';
import 'package:dr_music_free/data/models/track.dart';
import 'package:dr_music_free/data/youtube/ytdlp.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// yt-dlp falso: la primera descarga falla con un error del motor; las siguientes funcionan.
class _FakeYt extends YtDlp {
  int downloads = 0;
  int deleted = 0;

  @override
  Stream<DownloadProgress> get downloadProgress => const Stream.empty();

  @override
  Future<DownloadResult> download(String id, {required String title, required String artist}) async {
    downloads++;
    if (downloads == 1) throw YtDlpException('ERROR: unable to download video data: HTTP Error 403: Forbidden');
    return DownloadResult('content://x/$id', 10, 'm4a', null, null, null);
  }

  @override
  Future<void> cancelDownload(String id) async {}
  @override
  Future<bool> deleteFile(String uri) async {
    deleted++;
    return true;
  }

  @override
  Future<void> notifyDownloads(String text, int progress) async {}
  @override
  Future<void> stopDownloadsNotification() async {}
}

class _FakeLibrary implements LibraryRepository {
  final saved = <String>[];

  @override
  String? localUri(String id) => null;

  @override
  Future<void> setDownloaded(Track t,
      {required String uri, required int size, required String ext, String? title, String? artist, String? album}) async {
    saved.add(t.id);
  }

  @override
  dynamic noSuchMethod(Invocation i) => null;
}

void main() {
  test('cancelar mientras se actualiza el motor no deja la descarga viva', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final yt = _FakeYt();
    final lib = _FakeLibrary();
    final update = Completer<void>();
    final manager = DownloadManager(yt, lib, prefs, null, () => update.future);

    manager.enqueue([const Track(id: 'abc12345678', title: 't', artist: 'a')]);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(manager.task('abc12345678')?.status, DownloadStatus.updatingEngine);

    await manager.cancel('abc12345678');
    update.complete();
    await Future<void>.delayed(const Duration(milliseconds: 100));

    expect(yt.downloads, 1, reason: 'no debe reintentar la descarga cancelada');
    expect(lib.saved, isEmpty, reason: 'no debe quedar como descargada');
    expect(manager.tasks, isEmpty);
    manager.dispose();
  });
}
