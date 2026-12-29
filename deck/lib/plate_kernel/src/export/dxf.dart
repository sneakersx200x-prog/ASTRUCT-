/// DXF R2000 ASCII, with layers, line types and pen weights.
///
/// The file is written for AutoCAD 2000 and reads in anything that reads DXF:
/// the layers carry their own colour, line type and 370 lineweight, the header
/// turns lineweight display on, and every entity repeats the layer it is on.
/// A hatch is written as the lines it is drawn with, on its own layer, so it
/// opens everywhere instead of depending on a hatch definition.
library;

import 'dart:math' as math;

import '../emit.dart';
import '../entity.dart';
import '../geom.dart';
import '../layer.dart';

class DxfWriter {
  const DxfWriter();

  String write(List<Prim> prims, {String layerStyle = 'STANDARD'}) {
    final b = _Buf();
    final xs = <double>[];
    final ys = <double>[];
    for (final p in prims) {
      final box = p.bounds;
      xs.addAll(<double>[box.minX, box.maxX]);
      ys.addAll(<double>[box.minY, box.maxY]);
    }
    final minX = xs.isEmpty ? 0.0 : xs.reduce(math.min);
    final maxX = xs.isEmpty ? 0.0 : xs.reduce(math.max);
    final minY = ys.isEmpty ? 0.0 : ys.reduce(math.min);
    final maxY = ys.isEmpty ? 0.0 : ys.reduce(math.max);

    _header(b, minX, minY, maxX, maxY);
    _tables(b, prims);
    _entities(b, prims);
    b.add('0', 'EOF');
    return b.toString();
  }

  void _header(_Buf b, double minX, double minY, double maxX, double maxY) {
    b.add('0', 'SECTION');
    b.add('2', 'HEADER');
    b.add('9', r'$ACADVER');
    b.add('1', 'AC1015');
    b.add('9', r'$INSUNITS');
    b.add('70', '4'); // millimetres
    b.add('9', r'$MEASUREMENT');
    b.add('70', '1');
    b.add('9', r'$LWDISPLAY');
    b.add('290', '1');
    b.add('9', r'$LTSCALE');
    b.add('40', '1.0');
    b.add('9', r'$PLINEWID');
    b.add('40', '0.0');
    b.add('9', r'$EXTMIN');
    b.add('10', _n(minX));
    b.add('20', _n(minY));
    b.add('30', '0.0');
    b.add('9', r'$EXTMAX');
    b.add('10', _n(maxX));
    b.add('20', _n(maxY));
    b.add('30', '0.0');
    b.add('0', 'ENDSEC');
  }

  void _tables(_Buf b, List<Prim> prims) {
    b.add('0', 'SECTION');
    b.add('2', 'TABLES');

    b.add('0', 'TABLE');
    b.add('2', 'LTYPE');
    b.add('70', '4');
    _ltype(b, 'CONTINUOUS', const <double>[]);
    _ltype(b, 'DASHED', const <double>[6, 3]);
    _ltype(b, 'CENTER', const <double>[12, 3, 2, 3]);
    _ltype(b, 'HIDDEN', const <double>[4, 2]);
    b.add('0', 'ENDTAB');

    final layers = <String, (double, LineType)>{};
    for (final p in prims) {
      layers[p.layer] = (p.weightMm, p.lineType);
    }
    // The mask layer is the paper, not ink. It is declared whenever the sheet
    // carries words, because every word gets a box of it under it.
    if (prims.any((Prim p) => p.kind == PrimKind.text)) {
      layers['MASK'] = (LineWeight.w013, LineType.continuous);
    }
    b.add('0', 'TABLE');
    b.add('2', 'LAYER');
    b.add('70', '${layers.length}');
    final catalog = LayerCatalog.standard;
    layers.forEach((name, pen) {
      // MASK is white on white paper: a solid on it hides what it covers
      // instead of drawing over it. Every other layer takes its catalogue
      // colour, and a layer the catalogue does not know prints black.
      final int aci = name == 'MASK'
          ? 255
          : (catalog.has(name) ? catalog[name].aciColor : 7);
      b.add('0', 'LAYER');
      b.add('2', name);
      b.add('70', '0');
      b.add('62', '$aci');
      b.add('6', catalog.has(name)
          ? catalog[name].lineType.dxfName
          : pen.$2.dxfName);
      b.add('370', '${(pen.$1 * 100).round()}');
    });
    b.add('0', 'ENDTAB');

    b.add('0', 'TABLE');
    b.add('2', 'STYLE');
    b.add('70', '1');
    b.add('0', 'STYLE');
    b.add('2', 'STANDARD');
    b.add('70', '0');
    b.add('40', '0.0');
    b.add('41', '1.0');
    b.add('50', '0.0');
    b.add('71', '0');
    b.add('42', '2.5');
    b.add('3', 'txt');
    b.add('4', '');
    b.add('0', 'ENDTAB');

    b.add('0', 'ENDSEC');
  }

  void _ltype(_Buf b, String name, List<double> pattern) {
    b.add('0', 'LTYPE');
    b.add('2', name);
    b.add('70', '0');
    b.add('3', '');
    b.add('72', '65');
    b.add('73', '${pattern.length}');
    b.add('40', _n(pattern.fold<double>(0, (a, b) => a + b)));
    for (final d in pattern) {
      b.add('49', _n(d));
    }
  }

  void _entities(_Buf b, List<Prim> prims) {
    b.add('0', 'SECTION');
    b.add('2', 'ENTITIES');
    for (final p in prims) {
      switch (p.kind) {
        case PrimKind.line:
          for (var i = 0; i + 1 < p.pts.length; i++) {
            _line(b, p, p.pts[i], p.pts[i + 1]);
          }
        case PrimKind.fill:
          for (var i = 1; i + 1 < p.pts.length; i++) {
            _solid(b, p, p.pts[0], p.pts[i], p.pts[i + 1]);
          }
        case PrimKind.circle:
          b.add('0', 'CIRCLE');
          _pen(b, p);
          _pt(b, 10, p.center!);
          b.add('40', _n(p.radiusMm));
        case PrimKind.arc:
          b.add('0', 'ARC');
          _pen(b, p);
          _pt(b, 10, p.center!);
          b.add('40', _n(p.radiusMm));
          final start = p.sweepDeg >= 0 ? p.startDeg : p.startDeg + p.sweepDeg;
          final end = p.sweepDeg >= 0 ? p.startDeg + p.sweepDeg : p.startDeg;
          b.add('50', _n(normDeg(start)));
          b.add('51', _n(normDeg(end)));
        case PrimKind.text:
          // The paper under the word first: a hatch line that runs through a
          // number prints through it, and the number is what the sheet is for.
          _mask(b, p);
          _text(b, p);
      }
    }
    b.add('0', 'ENDSEC');
  }

  void _pen(_Buf b, Prim p) {
    b.add('8', p.layer);
    b.add('6', p.lineType.dxfName);
    b.add('370', '${(p.weightMm * 100).round()}');
  }

  void _line(_Buf b, Prim p, Pt a, Pt c) {
    b.add('0', 'LINE');
    _pen(b, p);
    _pt(b, 10, a);
    _pt(b, 11, c);
  }

  void _solid(_Buf b, Prim p, Pt a, Pt c, Pt d) {
    b.add('0', 'SOLID');
    _pen(b, p);
    _pt(b, 10, a);
    _pt(b, 11, c);
    _pt(b, 12, d);
    _pt(b, 13, d);
  }

  /// The white box a word sits on, as a SOLID on the MASK layer.
  ///
  /// Not a WIPEOUT: that entity is an image with a definition in the objects
  /// section, and a reader that does not implement it draws the drawing with
  /// the mask missing - which is the same sheet as before with a broken entity
  /// in it. A SOLID is a base entity: every CAD reads it, and white on white
  /// paper covers instead of drawing.
  void _mask(_Buf b, Prim p) {
    final List<Pt> q = textMaskQuad(p);
    if (q.isEmpty) return;
    b.add('0', 'SOLID');
    b.add('8', 'MASK');
    b.add('62', '255');
    // A SOLID's corners are written 1, 2, 4, 3: the third and fourth are the
    // far pair, and in polygon order the shape comes out as a bow tie.
    b.add('10', _n(q[0].x));
    b.add('20', _n(q[0].y));
    b.add('11', _n(q[1].x));
    b.add('21', _n(q[1].y));
    b.add('12', _n(q[3].x));
    b.add('22', _n(q[3].y));
    b.add('13', _n(q[2].x));
    b.add('23', _n(q[2].y));
  }

  void _text(_Buf b, Prim p) {
    b.add('0', 'TEXT');
    b.add('8', p.layer);
    b.add('10', _n(p.at!.x));
    b.add('20', _n(p.at!.y));
    b.add('30', '0.0');
    b.add('40', _n(p.heightMm));
    b.add('1', _esc(p.text ?? ''));
    b.add('50', _n(p.rotationDeg));
    final h = switch (p.align) {
      HAlign.left => 0,
      HAlign.center => 1,
      HAlign.right => 2,
    };
    final v = switch (p.valign) {
      VAlign.baseline => 0,
      VAlign.bottom => 1,
      VAlign.middle => 2,
      VAlign.top => 3,
    };
    b.add('72', '$h');
    b.add('73', '$v');
    b.add('11', _n(p.at!.x));
    b.add('21', _n(p.at!.y));
    b.add('31', '0.0');
  }

  void _pt(_Buf b, int code, Pt p) {
    b.add('$code', _n(p.x));
    b.add('${code + 10}', _n(p.y));
    b.add('${code + 20}', '0.0');
  }

  String _n(double v) => v.toStringAsFixed(4);

  /// Non-ASCII goes in as a DXF unicode escape, which every reader understands.
  String _esc(String s) {
    final out = StringBuffer();
    for (final r in s.runes) {
      if (r < 128) {
        out.writeCharCode(r);
      } else {
        out.write(r'\\U+');
        out.write(r.toRadixString(16).padLeft(4, '0').toUpperCase());
      }
    }
    return out.toString();
  }
}

class _Buf {
  final StringBuffer _s = StringBuffer();

  void add(String code, String value) {
    _s.writeln(code);
    _s.writeln(value);
  }

  @override
  String toString() => _s.toString();
}
