// Table (4-1) of ECP 201, read off printed p.31-32, and the three kinds of row
// in it that are not a single number.
//
// The app had one live load for every building. These tests hold the table, the
// roof row the slope picks, and the rule that a value below the table is refused
// rather than stored: §1-4 of printed p.30 says these are minimums.
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/input/loads/live_load_table.dart';

void main() {
  test('every row carries its printed page, and the table is the code\'s', () {
    expect(LiveLoadTable.all, isNotEmpty);
    for (final LiveLoadRow r in LiveLoadTable.all) {
      expect(r.page, anyOf('p.31', 'p.32'), reason: r.id);
      expect(r.ar, isNotEmpty);
      expect(r.en, isNotEmpty);
    }
    expect(LiveLoadTable.roofs.length, 9);
    expect(LiveLoadTable.residential.length, 3);
    expect(LiveLoadTable.administrative.length, 5);
    expect(LiveLoadTable.hospitals.length, 6);
    expect(LiveLoadTable.schools.length, 7);
  });

  test('ids are unique: one row, one key in the project file', () {
    final Set<String> ids = <String>{};
    for (final LiveLoadRow r in LiveLoadTable.all) {
      expect(ids.add(r.id), isTrue, reason: 'duplicate id ${r.id}');
    }
  });

  test('the values are the printed ones', () {
    expect(LiveLoadTable.byId('residential.rooms')!.value, 2.0);
    expect(LiveLoadTable.byId('residential.stairs.kitchens.baths')!.value, 3.0);
    expect(LiveLoadTable.byId('residential.balconies')!.value, 3.0);
    expect(LiveLoadTable.byId('admin.offices')!.value, 2.5);
    expect(LiveLoadTable.byId('admin.archive')!.min, 5.0);
    expect(LiveLoadTable.byId('admin.archive')!.max, 10.0);
    expect(LiveLoadTable.byId('hospital.operating')!.value, 4.0);
    expect(LiveLoadTable.byId('school.gyms')!.value, 5.0);
    expect(LiveLoadTable.byId('school.book.stacks')!.value, 10.0);
    expect(LiveLoadTable.byId('roof.flat.unreachable.flexible')!.value, 0.6);
    expect(LiveLoadTable.byId('roof.flat.unreachable.rigid')!.value, 1.0);
    expect(LiveLoadTable.byId('roof.flat.accessible')!.value, 2.0);
  });

  test('a range with no value picked is incomplete, not the lower end', () {
    final LiveLoadRow archive = LiveLoadTable.byId('admin.archive')!;
    expect(
      LiveLoadTable.check(archive, null),
      LiveLoadVerdict.rangeNotPicked,
      reason: 'the lower end is the unsafe one, and picking it is a decision '
          'the engineer did not make',
    );
    expect(LiveLoadTable.check(archive, 5.0), LiveLoadVerdict.ok);
    expect(LiveLoadTable.check(archive, 10.0), LiveLoadVerdict.ok);
    expect(LiveLoadTable.check(archive, 4.0), LiveLoadVerdict.belowTable);
    expect(LiveLoadTable.check(archive, 11.0), LiveLoadVerdict.aboveRange);
  });

  test('per metre of height: no height, no load', () {
    final LiveLoadRow files = LiveLoadTable.byId('admin.file.rooms')!;
    expect(LiveLoadTable.check(files, 6.0), LiveLoadVerdict.heightMissing);
    // 2 kN/m2 per metre over 3 m of storage is 6 kN/m2.
    expect(LiveLoadTable.check(files, 6.0, heightM: 3), LiveLoadVerdict.ok);
    expect(
      LiveLoadTable.check(files, 5.0, heightM: 3),
      LiveLoadVerdict.belowTable,
    );
  });

  test('a value below the table is refused, not stored', () {
    final LiveLoadRow rooms = LiveLoadTable.byId('residential.rooms')!;
    expect(LiveLoadTable.check(rooms, 1.5), LiveLoadVerdict.belowTable);
    expect(LiveLoadTable.check(rooms, 2.0), LiveLoadVerdict.ok);
    // Above the table's figure is allowed: §1-4 makes it a minimum, and raising
    // it is the engineer's call.
    expect(LiveLoadTable.check(rooms, 3.0), LiveLoadVerdict.ok);
  });

  test('the roof row follows the slope, and no slope is no row', () {
    expect(
      LiveLoadTable.roofRow(tanSlope: null, accessible: false, rigid: true),
      isNull,
      reason: 'an unstated slope is not a flat roof: the row changes both ways',
    );
    expect(
      LiveLoadTable.roofRow(tanSlope: 0.0, accessible: false, rigid: true)!.id,
      'roof.flat.unreachable.rigid',
    );
    expect(
      LiveLoadTable.roofRow(tanSlope: 0.60, accessible: false, rigid: false)!.id,
      'roof.sloped.to06.unreachable.flexible',
    );
    expect(
      LiveLoadTable.roofRow(tanSlope: 0.9, accessible: false, rigid: false)!.id,
      'roof.sloped.over06.unreachable.flexible',
    );
    expect(
      LiveLoadTable.roofRow(tanSlope: 0.0, accessible: true, rigid: false)!.id,
      'roof.flat.accessible',
    );
    expect(
      LiveLoadTable.roofRow(tanSlope: 0.9, accessible: true, rigid: false)!.id,
      'roof.sloped.over06.accessible',
    );
  });
}
