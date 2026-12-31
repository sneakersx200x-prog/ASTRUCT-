// The citation on the live-load table, held to the page read it came from.
//
// It said «ECP 201/2011 … printed p.31-32»: right code, right table, wrong
// edition and two pages short. Nobody noticed because the number beside it was
// right. The read record and the transcription are in docs/references/, and this
// test is what keeps the sentence and the record from drifting apart again.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/loads/live_load_table.dart';

void main() {
  test('the live-load citation names the edition and the pages that were read', () {
    final String source = LiveLoadTable.sourceEn;
    expect(source, contains('ECP 201/2012'),
        reason: 'the read record holds the 2012 edition: ${LiveLoadTable.sourceEn}');
    expect(source, contains('table (4-1)'));
    expect(source, contains('pp.31-34'),
        reason: 'the table runs to ص.٣٤, not the two pages it claimed');
    // The rows the app designs on, against the transcription of the read pages.
    expect(LiveLoadTable.byId('residential.rooms')!.value, 2.0);
    expect(LiveLoadTable.byId('admin.offices')!.value, 2.5);
    expect(LiveLoadTable.byId('school.classrooms')!.value, 3.0);
    expect(LiveLoadTable.byId('residential.rooms')!.page, 'p.32');
    expect(LiveLoadTable.byId('roof.flat.accessible')!.page, 'p.31');
  });
}
