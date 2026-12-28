import 'package:astruct/release_identity.dart';
import 'package:astruct/update/apk_signature.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// The file's signature, before it is allowed near the installer.
///
/// Every case here is a refusal except the first: a digest that matches says the
/// file is the published one, and only the signature says Android will take it.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const MethodChannel channel = MethodChannel('astruct/update');
  final List<MethodCall> calls = <MethodCall>[];

  void answer(String? cert, {PlatformException? error}) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall call) async {
      calls.add(call);
      if (error != null) throw error;
      return cert;
    });
  }

  setUp(calls.clear);
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('the release certificate is the one that installs', () async {
    answer(kReleaseCertSha256);
    expect(await signatureOf('/tmp/a.apk', channel: channel),
        ApkSignature.matches);
    expect(calls.single.method, 'certificateOf');
    expect((calls.single.arguments as Map)['path'], '/tmp/a.apk');
  });

  test('the same certificate written another way still matches', () async {
    // Android hands the fingerprint back without the colons, and a comparison
    // that needed them would refuse the app's own release.
    answer(kReleaseCertSha256.replaceAll(':', '').toLowerCase());
    expect(await signatureOf('/tmp/a.apk', channel: channel),
        ApkSignature.matches);
  });

  test('a file signed by another key is refused, and says why', () async {
    answer('00' * 32);
    expect(await signatureOf('/tmp/a.apk', channel: channel),
        ApkSignature.other);
  });

  test('a file with no signature is refused, and is not "another key"', () async {
    answer(null);
    expect(await signatureOf('/tmp/a.apk', channel: channel),
        ApkSignature.unsigned);
    answer('');
    expect(await signatureOf('/tmp/a.apk', channel: channel),
        ApkSignature.unsigned);
  });

  test('a file the phone cannot read is refused', () async {
    answer(null, error: PlatformException(code: 'unreadable'));
    expect(await signatureOf('/tmp/a.apk', channel: channel),
        ApkSignature.unreadable);
    answer(null, error: PlatformException(code: 'unsigned'));
    expect(await signatureOf('/tmp/a.apk', channel: channel),
        ApkSignature.unsigned);
  });
}
