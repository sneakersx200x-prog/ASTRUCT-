p = 'lib/dxf/footing_dxf.dart'
s = open(p, encoding='utf-8').read()

old = """    // The bars, as a line near the bottom face, both ways read as one line in
    // section.
    // The bottom mat, as the bars it is: a dot per bar at the count and spacing
    // the engine chose, at the cover the section is detailed to.
    final barY = y + config.coverMm + config.footingBarMm / 2;"""
new = """    // The bars, as a line near the bottom face, both ways read as one line in
    // section.
    //
    // A section of a footing carries the bar's SHAPE, not only its position: the
    // engine adds 2 x 12 phi to the length, which is a hook's tail, and a dot on
    // the paper says nothing about what happens at the end of the bar. Drawn
    // here as the line it is, with a 12 phi turn up at each end, which is the
    // shape the length already assumes. When the code's hook clause is read and
    // the 12 phi is confirmed or replaced, this drawing moves with it.
    final barY = y + config.coverMm + config.footingBarMm / 2;
    final barLeft = x + config.coverMm;
    final barRight = x + b - config.coverMm;
    doc.line(barLeft, barY, barRight, barY, layer: DxfLayers.bars);
    for (final at in [barLeft, barRight]) {
      doc.line(
        at,
        barY,
        at,
        barY + 12 * config.footingBarMm,
        layer: DxfLayers.bars,
      );
    }"""
assert old in s, 'section bars'
s = s.replace(old, new, 1)
open(p, 'w', encoding='utf-8').write(s)
print('footing section carries the bar shape')
