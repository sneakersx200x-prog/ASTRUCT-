# Arabic glossary and the queue of sentences still in English

Two things live here: the words this app uses for its engineering terms, and the
list of sentences a reader still meets in English on an Arabic sheet.

## The words

One term per thing. A new term is added here in the same commit that first uses
it, not after.

| English | Arabic | Note |
| --- | --- | --- |
| beam | كمرة | the member, never «عارضة» |
| slab | بلاطة | |
| footing | قاعدة | separate footing |
| combined footing | قاعدة مشتركة | |
| pile cap | هامة خازوق | «هامة» alone once the row is about caps |
| column | عمود | |
| wall | حائط | |
| stair / flight | سلم / قلبة | the whole stair, then one flight of it |
| landing | بسطة | |
| riser / going | قائمة / نائمة | |
| crank (of a bar) | كسر السيخ | the bend where a bar changes plane |
| bend diameter | قطر الانحناء | table 4-7 |
| hook | جنش | |
| lap | تراكب | |
| anchorage length | طول التماسك | L_d |
| development length | طول التثبيت | where the sheet means development, not L_d |
| cover | الغطاء | |
| clear span | البحر الصافي | |
| effective depth | العمق الفعّال | d |
| stirrup / link | كانة / كانات | |
| critical region | المنطقة الحرجة | seismic |
| ductility (grade) | المطيلية (الدرجة) | limited / adequate: محدودة / كافية |
| seismic frame | إطار زلزالي | |
| service load | حمل الخدمة | |
| ultimate load | الحمل النهائي | |
| factored load | الحمل المصمم | |
| design load | حمل التصميم | |
| allowable bearing | قدرة التحمل المسموحة | |
| punching shear | القص الثاقب | |
| one-way solid slab | بلاطة مصمتة باتجاه واحد | |
| hollow block slab | بلاطة بلوك مفرغ | |
| panelled beam | كمرة متنسوب البسطة | «كمرة متنسوب» in the schedule |
| practice (not a clause) | قاعدة عملية | never «PRACTICE» on an Arabic sheet |
| not applicable | مش منطبق | |
| neglected (in the check) | مهملة | |
| governs | الحاكم | the check that decides the number |
| warning | تحذير | starts the sentence |

Numbers, clause numbers, equation numbers and page marks stay Latin and are
never Arabised: `6-8-2-2-2`, `Eq 4-66`, `p.6-84`, `Table 4-7`.

## The queue

`python3 tool/display_sentences.py` lists every sentence a screen hands to a
widget as a display parameter. At the start of this pass:

- 1152 rows in the report, 632 of them not a key of the Arabic map;
- 494 of those are English sentences (the rest are Arabic already, or shorter
  than a sentence).

Order of work: beams and slabs first, then the rest, geotechnics last. A
sentence leaves this list only when the screen has been photographed with it in
Arabic.

### Done

- **Beams** — the beam line screen's design rows and seismic stirrup table, and
  the five seismic stirrup notes in `beam_engine.dart` that carry no number:
  `_SheetLine` and `_row` now translate both halves, the notes are keys of the
  map, and the seismic table's requirement and value labels are translated.
  Photograph: `/downloads/beams-ar/line.png`.

- **Beams, the fire cover line** — `CoverInputs.verdictLine` now builds the
  sentence with `trf` and puts the reference on a second line, and the row that
  prints it keeps that second line left to right: «غطاء الكمرة 25 مم أقل من 30
  مم المطلوبة عند ساعتين…» then `cl 2-4-4-3-2-2, 2 h, Table 2-26`. The table
  word is written `Table` in the reference, not «جدول»: an Arabic word beside a
  Latin number is the one run bidi cannot keep.

### Strings built with a number inside: `trf` templates, counted apart

These are not translation work, they are a shape change: the string is built in
an engine with the number already in it, so `tr` on it finds no key. They are
counted here so they do not disappear into the queue.

- **Beams: 8** — the seismic stirrup note (`needs $missing`), the critical
  region note, and the three table values (`h/4 = …, 8 d_b = …, 24 d_s = …`,
  «the lesser of h/2 and 200 -> 155 mm», the clause/page pair), plus the two
  source strings built from `$clause`/`$page`.

### Left in English on purpose

- **The beam line screen's refusal** («This line is not designed: the concrete
  and steel grades are not entered…») — the sentence names two keys the reader
  is asked to fill, and its translation needs the same sentence with the keys
  left Latin; not done yet, recorded here rather than half-done.
- **The fire cover sentence** on the same screen — it carries `(cl 2-4-4-3-2-2,
  2 h, جدول 26-2)` inside the sentence, and the clause has to move to its own
  LTR line before the sentence is translated, or the translation repeats the
  bidi fault.
- **The interpolated engine rows** (`h/4 = …, 8 d_b = …, 24 d_s = …`,
  «critical region <= 155 mm (set by h/4, …)») — these are strings built with
  numbers in the engine, so they need `trf` templates with slots; translating
  the finished string does nothing. Listed, not guessed.
