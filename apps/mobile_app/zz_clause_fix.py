p = 'lib/stair_detailing.dart'
s = open(p).read()

# ---- the family: a flight is a one-way slab, and its clauses are 6-2-1-2-x
before = s.count('6-2-1-1-1 to 6-2-1-3')
assert before == 9, before
s = s.replace('6-2-1-1-1 to 6-2-1-3', '6-2-1-2-1 to 6-2-1-2-3')

def rep(old, new, count=1):
    global s
    assert s.count(old) == count, (old[:70], s.count(old))
    s = s.replace(old, new)

# ---- main steel provided keeps its badge: the flexure is arithmetic
rep(
    """          source: tr('6-2-1-2-1 to 6-2-1-2-3'),""",
    """          // The one-way family, and the minimum inside it. What is above the
          // minimum is the flexural design - arithmetic on the section - so the
          // row is not CODE: the clause it would stand on, 4-2-1-2 for a section
          // under bending, has not been read here.
          source:
              '6-2-1-2-3 item 1 on printed 6-6 and 6-7 (PDF 197, 198) for the '
              'minimum; the area above it is the flexural design, arithmetic',""",
)

# ---- main bar spacing: item 4, read, so CODE (two rows, two indents)
rep(
    """        source: tr('6-2-1-3 item 4'),""",
    """        source:
            '6-2-1-2-3 item 4 on printed 6-7 (PDF 198): the greatest spacing of '
            'the main bars in the moment regions is 200 mm',
        tag: StairTag.codeVerified,""",
)
rep(
    """          source: tr('6-2-1-3 item 4'),""",
    """          source:
              '6-2-1-2-3 item 4 on printed 6-7 (PDF 198): the greatest spacing '
              'of the main bars in the moment regions is 200 mm',
          tag: StairTag.codeVerified,""",
)

# ---- hogging steel: a third of the main steel is the app's choice, not item 5
rep(
    """          source: tr('6-2-1-3 item 5, placed at the top face'),""",
    """          // A third of the main steel for the top face is this app's choice.
          // Item 5 of 6-2-1-2-3 prints a third for the BOTTOM bars extended to
          // the supports, and borrowing it for the top face would be a citation
          // that says something the page does not.
          source:
              'this app: the top steel over the support is taken as a third of '
              'the main steel. Item 5 of 6-2-1-2-3 on printed 6-7 (PDF 198) sets '
              'a third for the bottom bars at the supports, not for the top '
              'face',""",
)

# ---- distribution steel: item 7, read, so CODE
rep(
    """          source: tr('6-2-1-3 item 7'),""",
    """          source:
              '6-2-1-2-3 item 7 on printed 6-7 (PDF 198): not less than a fifth '
              'of the main steel, and not fewer than four bars a metre - this '
              'app floors the count at five and says so',
          tag: StairTag.codeVerified,""",
)

# ---- the crank row: its page is printed 4-52, inside 4-2-5-1
rep(
    """        source:
            'printed 4-52: D = 6 phi for a high-grade bar up to 25 mm, '
            '4 phi at a 240 grade, 8 phi from 25 mm',""",
    """        source:
            'printed 4-52: D = 6 phi for a high-grade bar up to 25 mm, '
            '4 phi at a 240 grade, 8 phi from 25 mm',
        tag: StairTag.codeVerified,""",
)

# ---- a new row: the smallest main bar, item 8
anchor = """    // The drop: the bottom landing sits below the floor level and the main bars
    // turn down into it,"""
assert s.count(anchor) == 1
new_row = """    // Item 8 of the one-way slab clause: the smallest main bar is 6 mm for a
    // straight bar and 8 mm for a bent one. A flight's main bar is bent at the
    // crank - that is what the crank row above measures - so the floor here is
    // 8 mm, and nothing refused a 6 mm cranked bar before this row.
    checks.add(
      StairCheck(
        name: tpl(
          'Main bar diameter against the minimum',
          'قطر الحديد الرئيسي مقابل الحد الأدنى',
          const [],
        ),
        passes: base.barMm + 1e-6 >= 8.0,
        value: '${base.barMm.toStringAsFixed(0)} mm',
        limit: '8 mm',
        detail: tpl(
          'the main bar is {0}, and a bent bar is not smaller than {1}: the '
              "flight's bar is bent at the crank",
          'الحديد الرئيسي {0}، والحديد المكسح مش أصغر من {1}: سيخ الرحلة '
              'متكسر عند الكرانك',
          [iso('${base.barMm.toStringAsFixed(0)} mm'), iso('8 mm')],
        ),
        source:
            '6-2-1-2-3 item 8 on printed 6-7 (PDF 198): the smallest main bar is '
            '6 mm straight and 8 mm bent',
        tag: StairTag.codeVerified,
      ),
    );

""" + anchor
s = s.replace(anchor, new_row)

open(p, 'w').write(s)
print('ok')
