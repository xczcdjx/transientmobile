import 'dart:async';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';

void main() {
  test('cache keeps downloading to EOF after the initial playback range ends',
      () async {
    final directory = await Directory.systemTemp.createTemp('just-cache-');
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final continueDownload = Completer<void>();
    var hits = 0;
    server.listen((request) async {
      hits++;
      request.response.headers.contentType = ContentType('audio', 'mpeg');
      request.response.headers.set(HttpHeaders.acceptRangesHeader, 'bytes');
      request.response.bufferOutput = false;
      request.response.contentLength = 32768;
      request.response.add(List<int>.filled(16384, 1));
      await request.response.flush();
      await continueDownload.future;
      request.response.add(List<int>.filled(16384, 2));
      await request.response.close();
    });
    final file = File('${directory.path}/song.mp3');
    final uri = Uri.parse('http://127.0.0.1:${server.port}/song.mp3');
    final source = LockCachingAudioSource(uri, cacheFile: file);
    final fractions = <double>[];
    final subscription = source.downloadProgressStream.listen(fractions.add);
    addTearDown(() async {
      await subscription.cancel();
      await server.close(force: true);
      await directory.delete(recursive: true);
    });
    final response = await source.request(0, 512);
    final bytes = await response.stream
        .fold<int>(0, (count, chunk) => count + chunk.length);
    expect(bytes, 512);
    // No further player requests: downloading must continue on its own.
    continueDownload.complete();
    for (var i = 0; i < 200 && !await file.exists(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(await file.length(), 32768);
    expect(fractions.last, 1);
    expect(fractions.any((value) => value > 0 && value < 1), isTrue);
    expect(hits, 1);
    expect(await file.readAsBytes(), [
      ...List<int>.filled(16384, 1),
      ...List<int>.filled(16384, 2),
    ]);
    final cached = LockCachingAudioSource(uri, cacheFile: file);
    expect(await cached.resolve(), isA<UriAudioSource>());
    expect(hits, 1);
    // This fails on Windows if the completed file still has its writer open.
    final renamed = await file.rename('${directory.path}/renamed.mp3');
    await renamed.delete();
    expect(await renamed.exists(), isFalse);
    expect(await File('${file.path}.part').exists(), isFalse);
  });

  test('an interrupted download closes its partial file and reports the error',
      () async {
    final directory =
        await Directory.systemTemp.createTemp('just-cache-error-');
    final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final connections = <Socket>[];
    final disconnect = Completer<void>();
    server.listen((socket) {
      connections.add(socket);
      var sent = false;
      socket.listen((_) async {
        if (sent) return;
        sent = true;
        socket.write('HTTP/1.1 200 OK\r\nContent-Type: audio/mpeg\r\n'
            'Accept-Ranges: bytes\r\nContent-Length: 32768\r\n\r\n');
        socket.add(List<int>.filled(16384, 1));
        await socket.flush();
        await disconnect.future;
        socket.destroy();
      }, onError: (Object _) {});
    });
    final file = File('${directory.path}/song.mp3');
    final source = LockCachingAudioSource(
        Uri.parse('http://127.0.0.1:${server.port}/song.mp3'),
        cacheFile: file);
    final failure = Completer<Object>();
    final subscription =
        source.downloadProgressStream.listen((_) {}, onError: (Object error) {
      if (!failure.isCompleted) failure.complete(error);
    });
    addTearDown(() async {
      if (!disconnect.isCompleted) disconnect.complete();
      await subscription.cancel();
      for (final connection in connections) {
        connection.destroy();
      }
      await server.close();
      await directory.delete(recursive: true);
    });
    final response = await source.request(0, 512);
    expect(
        await response.stream.fold<int>(0, (size, data) => size + data.length),
        512);
    disconnect.complete();
    expect(await failure.future.timeout(const Duration(seconds: 5)),
        isA<Exception>());
    expect(await file.exists(), isFalse);
    expect(await File('${file.path}.part').exists(), isFalse);
    await source.clearCache();
  });
}
