// The banner has one rule and it is a comparison: is this answer the same one
// he already closed, or a different one.
//
// The two ways it can be wrong are both silent. A save that failed and then
// worked, with the banner still saying it failed, is a person told to fix
// something that is already fixed. A save that worked and then failed, with the
// banner still shut from the success, is a save that did not happen and nobody
// told him - the one failure this banner exists to prevent.
import 'package:astruct/state/project_store.dart';
import 'package:astruct/widgets/save_banner.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final StorageFailure broken = StorageFailure(
    step: 'writing the project',
    path: '/data/projects/a.json',
    cause: 'the disk is full',
  );
  final SaveResult failed = SaveResult.failed(broken);
  final SaveResult saved = SaveResult.saved(DateTime.utc(2026, 12, 31, 9, 30));

  test('nothing saved yet shows nothing', () {
    expect(saveBannerKey(null), isNull);
  });

  test('a failure then a save is a different answer, so the banner changes',
      () {
    expect(saveBannerKey(saved), isNot(saveBannerKey(failed)),
        reason: 'the banner would keep saying it failed after it worked');
  });

  test('a save then a failure is a different answer, so it is not hidden', () {
    expect(saveBannerKey(failed), isNot(saveBannerKey(saved)),
        reason: 'an old success would keep the failure off the screen');
  });

  test('the same failure twice is the same answer, and stays closed', () {
    expect(saveBannerKey(SaveResult.failed(broken)), saveBannerKey(failed));
  });

  test('two saves are two answers: the second has its own time', () {
    final SaveResult later =
        SaveResult.saved(DateTime.utc(2026, 12, 31, 9, 31));
    expect(saveBannerKey(later), isNot(saveBannerKey(saved)));
  });
}
