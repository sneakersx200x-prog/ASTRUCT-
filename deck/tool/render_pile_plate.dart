// A picture of S-04, for a human to look at.
//
// The plate is a DXF, and a DXF has no renderer in this tree. This walks the
// drawing's own entities and writes an SVG of them - the same shapes, the same
// coordinates - so the sheet can be looked at before it is sent. It is a tool,
// not a deliverable: nothing in lib imports it, and it draws nothing the
// drawing does not already carry.
import 'dart:io';

import 'package:astruct/dxf/dxf_document.dart';
import 'package:astruct/dxf/pile_layout_dxf.dart';
import 'package:astruct/dxf/sheet_frame.dart';
import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/effective_length.dart';
import 'package:astruct/engine/design/foundation/pile_cap_from_model.dart';
import 'package:astruct/engine/design/geotech/geotech_engine.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/geotech_project.dart';
import 'package:astruct/engine/input/project/project.dart';

String _esc(String s) => s
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;');

void main(List<String> args) {
  final bool arabic = args.contains('--ar');
  final Project p = Project(name: 'render');
  p.setValue(kGeotechModule, 'foundingDepth', 2.0);
  p.setValue(kGeotechModule, 'gwt', 6.0);
  p.setValue(kGeotechModule, 'soilKind', SoilKind.clay.index);
  p.setValue(kGeotechModule, 'layers', <Map<String, dynamic>>[
    geotechLayerRow(fromM: 0, toM: 2, kind: SoilKind.fill, sptN: 4, gammaKnm3: 17),
    geotechLayerRow(fromM: 2, toM: 9, kind: SoilKind.clay, cuKpa: 60, gammaKnm3: 18, qAllKpa: 120),
    geotechLayerRow(fromM: 9, toM: 20, kind: SoilKind.sand, sptN: 25, phiDeg: 32, gammaKnm3: 19, qAllKpa: 200),
  ]);
  p.setValue('slab', 'fcu', 30.0);
  p.setValue('slab', 'fy', 400.0);
  p.setValue('footings', 'serviceRatio', 1.45);
  p.setValue('footings', 'cover', 75.0);
  p.setValue('pileCap', 'aggregate', 20.0);

  const columns = ColumnsConfig(
    fcu: 30,
    fy: 400,
    topEndCase: ColumnEndCase.two,
    bottomEndCase: ColumnEndCase.two,
  );
  final design = workbookReferenceDesign(columns);
  final model = BuildingModel(xSpans: const <double>[5, 5, 5], ySpans: const <double>[6, 6], floors: 5);
  final caps = pileCapsFromColumns(design, config: pileDesignConfigOf(p), model: model);
  final onPlan = pileCapsOnModel(model, caps.caps);
  final plate = PileLayoutDxf(
    model: model,
    caps: onPlan.caps,
    unplaced: onPlan.unplaced,
    language: arabic ? SheetLanguage.arabic : SheetLanguage.english,
    pileCapacityKn: caps.decision?.capacityKN,
  ).build();

  // The drawing's own bounds, with a margin for the notes.
  var minX = double.infinity, maxX = -double.infinity;
  var minY = double.infinity, maxY = -double.infinity;
  void take(double x, double y) {
    if (x < minX) minX = x;
    if (x > maxX) maxX = x;
    if (y < minY) minY = y;
    if (y > maxY) maxY = y;
  }

  final b = StringBuffer();
  for (final e in plate.entities) {
    if (e is DxfLine) {
      take(e.a.x, e.a.y);
      take(e.b.x, e.b.y);
      b.writeln('<line x1="${e.a.x}" y1="${-e.a.y}" x2="${e.b.x}" y2="${-e.b.y}" stroke="#888" stroke-width="12"/>');
    } else if (e is DxfPolyline) {
      final pts = e.points.map((DxfPoint q) {
        take(q.x, q.y);
        return '${q.x},${-q.y}';
      }).join(' ');
      b.writeln('<polygon points="$pts" fill="none" stroke="#111" stroke-width="20"/>');
    } else if (e is DxfCircle) {
      take(e.centre.x - e.radiusMm, e.centre.y - e.radiusMm);
      take(e.centre.x + e.radiusMm, e.centre.y + e.radiusMm);
      b.writeln('<circle cx="${e.centre.x}" cy="${-e.centre.y}" r="${e.radiusMm}" fill="none" stroke="#c00" stroke-width="16"/>');
    } else if (e is DxfText) {
      take(e.at.x, e.at.y);
      take(e.at.x + e.heightMm * e.text.length * 0.6, e.at.y + e.heightMm);
      b.writeln('<text x="${e.at.x}" y="${-e.at.y}" font-size="${e.heightMm}" '
          'font-family="DejaVu Sans, sans-serif" fill="#000">${_esc(e.text)}</text>');
    } else if (e is DxfDimension) {
      take(e.a.x, e.a.y);
      take(e.b.x, e.b.y);
      final double x1 = e.a.x, y1 = e.a.y, x2 = e.b.x, y2 = e.b.y;
      if (e.axis == DxfDimAxis.x) {
        take(x1, e.lineAtMm);
        take(x2, e.lineAtMm);
        b.writeln('<line x1="$x1" y1="${-y1}" x2="$x1" y2="${-e.lineAtMm}" stroke="#06c" stroke-width="8"/>');
        b.writeln('<line x1="$x2" y1="${-y2}" x2="$x2" y2="${-e.lineAtMm}" stroke="#06c" stroke-width="8"/>');
        b.writeln('<line x1="$x1" y1="${-e.lineAtMm}" x2="$x2" y2="${-e.lineAtMm}" stroke="#06c" stroke-width="8"/>');
        b.writeln('<text x="${(x1 + x2) / 2}" y="${-e.lineAtMm - 60}" font-size="${e.textHeightMm}" '
            'text-anchor="middle" font-family="DejaVu Sans, sans-serif" fill="#06c">${e.measuredMm.toStringAsFixed(0)}</text>');
      } else if (e.axis == DxfDimAxis.y) {
        take(e.lineAtMm, y1);
        take(e.lineAtMm, y2);
        b.writeln('<line x1="$x1" y1="${-y1}" x2="${e.lineAtMm}" y2="${-y1}" stroke="#06c" stroke-width="8"/>');
        b.writeln('<line x1="$x2" y1="${-y2}" x2="${e.lineAtMm}" y2="${-y2}" stroke="#06c" stroke-width="8"/>');
        b.writeln('<line x1="${e.lineAtMm}" y1="${-y1}" x2="${e.lineAtMm}" y2="${-y2}" stroke="#06c" stroke-width="8"/>');
        b.writeln('<text x="${e.lineAtMm - 60}" y="${-(y1 + y2) / 2}" font-size="${e.textHeightMm}" '
            'text-anchor="end" font-family="DejaVu Sans, sans-serif" fill="#06c">${e.measuredMm.toStringAsFixed(0)}</text>');
      }
    }
  }
  final double w = maxX - minX, h = maxY - minY;
  final svg = StringBuffer()
    ..writeln('<svg xmlns="http://www.w3.org/2000/svg" viewBox="${minX - 500} ${-maxY - 500} ${w + 1000} ${h + 1000}" width="2400">')
    ..writeln('<rect x="${minX - 500}" y="${-maxY - 500}" width="${w + 1000}" height="${h + 1000}" fill="#fff"/>')
    ..write(b)
    ..writeln('</svg>');
  File(args.contains('--ar') ? '/tmp/pile_plate_ar.svg' : '/tmp/pile_plate.svg')
      .writeAsStringSync(svg.toString());
  // ignore: avoid_print
  print('caps=${onPlan.caps.length} unplaced=${onPlan.unplaced.length} '
      'piles=${onPlan.caps.fold<int>(0, (int s, PileCapOnPlan c) => s + c.count)} '
      'size=${w.toStringAsFixed(0)}x${h.toStringAsFixed(0)}');
}
