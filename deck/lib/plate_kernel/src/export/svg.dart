/// SVG: the plate as vector graphics, in millimetres.
library;

import 'dart:math' as math;

import '../emit.dart';
import '../entity.dart';
import '../geom.dart';
import '../paper.dart';

class SvgWriter {
  const SvgWriter();

  String write(List<Prim> prims, Paper paper) {
    final w = paper.widthMm;
    final h = paper.heightMm;
    final b = StringBuffer();
    b.writeln('<?xml version="1.0" encoding="UTF-8"?>');
    b.writeln('<svg xmlns="http://www.w3.org/2000/svg" '
        'width="${w}mm" height="${h}mm" viewBox="0 0 $w $h">');
    b.writeln('<rect x="0" y="0" width="$w" height="$h" fill="white"/>');
    for (final p in prims) {
      switch (p.kind) {
        case PrimKind.line:
          if (p.pts.length < 2) break;
          final d = StringBuffer();
          for (var i = 0; i < p.pts.length; i++) {
            final q = p.pts[i];
            d.write('${i == 0 ? 'M' : 'L'}${_n(q.x)},${_n(h - q.y)} ');
          }
          b.writeln('<path d="${d.toString().trim()}" fill="none" '
              'stroke="black" stroke-width="${p.weightMm}" '
              '${_dash(p)}/>');
        case PrimKind.fill:
          if (p.pts.length < 3) break;
          final d = StringBuffer('M${_n(p.pts.first.x)},${_n(h - p.pts.first.y)} ');
          for (final q in p.pts.skip(1)) {
            d.write('L${_n(q.x)},${_n(h - q.y)} ');
          }
          d.write('Z');
          b.writeln('<path d="$d" fill="black" stroke="none"/>');
        case PrimKind.circle:
          b.writeln('<circle cx="${_n(p.center!.x)}" cy="${_n(h - p.center!.y)}" '
              'r="${_n(p.radiusMm)}" fill="none" stroke="black" '
              'stroke-width="${p.weightMm}" ${_dash(p)}/>');
        case PrimKind.arc:
          b.writeln(_arcPath(p, h));
        case PrimKind.text:
          b.writeln(_text(p, h));
      }
    }
    b.writeln('</svg>');
    return b.toString();
  }

  String _dash(Prim p) {
    final d = p.lineType.dashPatternMm;
    if (d.isEmpty) return '';
    return 'stroke-dasharray="${d.join(',')}"';
  }

  String _arcPath(Prim p, double h) {
    final c = p.center!;
    final r = p.radiusMm;
    final steps = math.max(4, (p.sweepDeg.abs() / 5).ceil());
    final d = StringBuffer();
    for (var i = 0; i <= steps; i++) {
      final a = degToRad(p.startDeg + p.sweepDeg * i / steps);
      final x = c.x + r * math.cos(a);
      final y = c.y + r * math.sin(a);
      d.write('${i == 0 ? 'M' : 'L'}${_n(x)},${_n(h - y)} ');
    }
    return '<path d="${d.toString().trim()}" fill="none" stroke="black" '
        'stroke-width="${p.weightMm}"/>';
  }

  String _text(Prim p, double h) {
    final anchor = switch (p.align) {
      HAlign.left => 'start',
      HAlign.center => 'middle',
      HAlign.right => 'end',
    };
    final baseline = switch (p.valign) {
      VAlign.baseline => 'alphabetic',
      VAlign.bottom => 'text-after-edge',
      VAlign.middle => 'middle',
      VAlign.top => 'text-before-edge',
    };
    final x = p.at!.x;
    final y = h - p.at!.y;
    final rot = p.rotationDeg == 0 ? '' : ' transform="rotate(${-p.rotationDeg} ${_n(x)} ${_n(y)})"';
    final text = (p.text ?? '')
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;');
    return '<text x="${_n(x)}" y="${_n(y)}" font-family="Helvetica, Arial, '
        'sans-serif" font-size="${p.heightMm}" text-anchor="$anchor" '
        'dominant-baseline="$baseline"$rot>$text</text>';
  }

  String _n(double v) => v.toStringAsFixed(3);
}
