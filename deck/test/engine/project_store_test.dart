// The load path: a project written to the phone's own folder and read back.
//
// The deck had no persistence, so nothing could feed the engines. This is the
// store the app has always used, on the same directories and the same file
// format, so a project saved by the shipped build opens here unchanged. The
// test runs it on a temporary directory rather than a phone, which is what the
// store's own root/docs hooks are for.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/engine/input/project/project_store.dart';

void main() {
  late Directory dir;
  late ProjectStore store;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('astruct-store');
    store = ProjectStore(root: dir, docsRoot: dir);
  });

  tearDown(() {
    store.dispose();
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  test('a project is written, listed and read back with its values', () async {
    final p = await store.create('مشروع جديد');
    p.setValue('slab', 'fcu', 35);
    p.setValue('slab', 'fy', 420);
    p.setValue('cover', 'beam', 30);
    await store.save(p);

    final listed = await store.list();
    expect(listed, hasLength(1));
    expect(listed.single.name, 'مشروع جديد');
    expect(listed.single.value<num>('slab', 'fcu'), 35);
    expect(listed.single.value<num>('cover', 'beam'), 30);

    final again = await store.list();
    expect(again.single.value<num>('slab', 'fy'), 420,
        reason: 'a second read of the same file must give the same numbers');
  });

  test('the inputs are built from the project that was loaded', () async {
    final p = await store.create('مشروع');
    p.setValue('slab', 'fcu', 30);
    p.setValue('slab', 'fy', 400);
    p.setValue('cover', 'beam', 25);
    p.setValue('cover', 'slab', 20);
    p.setValue('cover', 'column', 25);
    p.setValue('footings', 'cover', 50);
    p.setValue('cover', 'fireHours', 2);
    p.setValue('cover', 'slabThickness', 140);
    p.setValue('cover', 'exposure', 'carbonation');
    p.setValue('cover', 'aggregate', 'carbonate');
    await store.save(p);
    final loaded = (await store.list()).single;

    final inputs = ProjectInputs(
      project: loaded,
      beamWidthMm: 250,
      columnLeastDimensionMm: 300,
    );
    expect(inputs.supplied, isTrue);
    expect(materialsReadiness(inputs).fcu, 30);
    expect(materialsReadiness(inputs).fy, 400);
    expect(coverReadiness(inputs).covers.beamMm, 25);
    expect(coverReadiness(inputs).complete, isTrue);
  });

  test('a project file is plain json with the format the app already writes',
      () async {
    final p = await store.create('مشروع');
    await store.save(p);
    final file = File('${dir.path}/${p.fileName}');
    expect(file.existsSync(), isTrue, reason: 'the store names the file');
    final text = file.readAsStringSync();
    expect(text.trimLeft().startsWith('{'), isTrue);
    expect(text.contains('"modules"'), isTrue);
  });
}
