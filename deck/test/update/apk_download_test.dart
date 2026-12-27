import 'dart:convert';
import 'dart:io';

import 'package:astruct/update/apk_download.dart';
import 'package:astruct/update/download_report.dart';
import 'package:astruct/update/sha256.dart';
import 'package:flutter_test/flutter_test.dart';

/// The download, against a real HTTP server on this machine.
///
/// Every case here is one the phone can hit: a file that arrives whole, a file
/// that arrives wrong, a file that stops short, and a release whose asset is
/// gone. The one rule behind all four is that a file which does not verify is
/// never handed to the installer, and never left where a later launch would
/// find it.
void main() {
  late HttpServer server;
  late Directory dir;
  late String base;

  /// What the server answers, per path.
  late List<int> served;
  late int status;
  late bool truncate;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('apk-download-test');
    served = utf8.encode('the published bytes');
    status = 200;
    truncate = false;
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((HttpRequest request) async {
      request.response.statusCode = status;
      request.response.headers.contentLength = served.length;
      if (truncate) {
        // Half the bytes and a socket that is torn down: a connection that died
        // mid-file, which is what a phone that changed network leaves behind.
        final Socket socket = await request.response.detachSocket(writeHeaders: true);
        socket.add(served.sublist(0, served.length ~/ 2));
        await socket.flush();
        socket.destroy();
        return;
      }
      request.response.add(served);
      await request.response.close();
    });
    base = 'http://${server.address.host}:${server.port}';
  });

  tearDown(() async {
    await server.close(force: true);
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  String digest() => Sha256.of(served);

  test('a file that matches its published hash is kept under the real name',
      () async {
    final DownloadResult result = await downloadApk(
      '$base/app.apk',
      onProgress: (_, __) {},
      expectedSha256: digest(),
      expectedSize: served.length,
      intoPath: dir.path,
    );
    expect(result.ok, isTrue, reason: '${result.failure} ${result.detail}');
    expect(File(result.path).readAsBytesSync(), served);
    expect(File('${dir.path}/astruct-update.apk.part').existsSync(), isFalse);
  });

  test('a file that does not match its hash is never offered', () async {
    final DownloadResult result = await downloadApk(
      '$base/app.apk',
      onProgress: (_, __) {},
      // A digest of something else: the bytes that arrived are not the release.
      expectedSha256: 'c' * 64,
      intoPath: dir.path,
    );
    expect(result.ok, isFalse);
    expect(result.failure, DownloadFailure.corrupt);
    expect(File('${dir.path}/astruct-update.apk').existsSync(), isFalse);
    // The bytes are kept as evidence under a name nothing can install.
    expect(File('${dir.path}/astruct-update.apk.bad').existsSync(), isTrue);
  });

  test('a file shorter than the release says is named as that', () async {
    final DownloadResult result = await downloadApk(
      '$base/app.apk',
      onProgress: (_, __) {},
      expectedSha256: digest(),
      expectedSize: served.length + 10,
      intoPath: dir.path,
    );
    expect(result.ok, isFalse);
    expect(result.failure, DownloadFailure.size);
    expect(result.detail, contains('of ${served.length + 10} bytes'));
  });

  test('a connection that dies mid-file fails as a short file', () async {
    truncate = true;
    final DownloadResult result = await downloadApk(
      '$base/app.apk',
      onProgress: (_, __) {},
      expectedSha256: digest(),
      expectedSize: served.length,
      intoPath: dir.path,
    );
    expect(result.ok, isFalse);
    expect(
      result.failure,
      anyOf(DownloadFailure.server, DownloadFailure.size),
      reason: 'a half file is a failure, whichever check catches it first',
    );
    expect(File('${dir.path}/astruct-update.apk').existsSync(), isFalse);
  });

  test('a release whose asset is gone says so', () async {
    status = 404;
    final DownloadResult result = await downloadApk(
      '$base/app.apk',
      onProgress: (_, __) {},
      expectedSha256: digest(),
      intoPath: dir.path,
    );
    expect(result.failure, DownloadFailure.notFound);
  });

  test('a release with no usable hash is not downloaded at all', () async {
    final DownloadResult result = await downloadApk(
      '$base/app.apk',
      onProgress: (_, __) {},
      expectedSha256: '',
      intoPath: dir.path,
    );
    expect(result.failure, DownloadFailure.unverified);
    expect(dir.listSync(), isEmpty);
  });

  test('a file an earlier attempt left is reused only while it matches',
      () async {
    final File good = File('${dir.path}/astruct-update.apk')
      ..writeAsBytesSync(served);
    expect(
      await verifiedApk(digest(), intoPath: dir.path, expectedSize: served.length),
      good.path,
    );

    // The wrong length is caught before the hash: one number, no read.
    expect(
      await verifiedApk(digest(), intoPath: dir.path, expectedSize: 5),
      isNull,
    );
    expect(good.existsSync(), isFalse, reason: 'a stale file is deleted');

    final File wrong = File('${dir.path}/astruct-update.apk')
      ..writeAsBytesSync(utf8.encode('not the release'));
    expect(await verifiedApk(digest(), intoPath: dir.path), isNull);
    expect(wrong.existsSync(), isFalse);
  });
}
