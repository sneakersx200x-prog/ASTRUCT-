# تلات نتايج من تحويل المواصفات لكود

كل واحدة ليها مصدرها، واللي محتاج قراءة إضافية مكتوب «مش مقروء» بالصفحة اللي اتدور فيها.

## ١) `γ_c` في بند 4-2-4 مش مطبوع على ص.4-49

- **النص:** «يجب ألا يزيد الحد التصميمي الأقصى لحمل الارتكاز على `0.67 A₁ f_cu/γ_c`» — 4-2-4-1، ص.4-49.
- **اللي لقيناه:** الصفحة تطبع الرمز `γ_c` ومش بتطبع قيمته. قيم 1.5 و1.6 اللي في الباب الرابع بتخص بنود تانية.
- **الأثر:** في الكود `bearingResistance` الـ`γ_c` **باراميتر إلزامي** مش ثابت. اللي بيستدعي لازم يكون قراها.
- **مش مقروء:** قيمة `γ_c` الخاصة بالارتكاز — اتدور في ص.4-49 وصفحات 4-2-4 المجاورة، ومالقيناش قيمة مطبوعة.

## ٢) شرط المسافات في 6-7-3-2 بيعتمد على التربة مش على جساءة القاعدة

- **النص:** `K_r = E_c·I_b/(E_soil·b³)` [6-60a] و`β = ⁴√(K_r·b/(4·E_c·I))` [6-60b]، ص.6-74، والقاعدة جاسئة لو `K_r ≥ 0.50` أو المسافة `< 1.75/β`.
- **اللي لقيناه:** لو عوّضت `K_r` في `β` بيسقط `E_c·I`:
  `β = (1/(4·E_soil·b²))^0.25`.
  يعني شرط المسافات **مش بيعتمد على جساءة القاعدة أصلاً** — على معامل تربة التربة وعرض الشريحة بس. على `E_soil` = 20 MN/m² وشريحة 3 م الحد = **286 م**، ومفيش مسافة أعمدة حقيقية توصله.
- **الأثر:** تصميم بيقول «جاسئة» من الشرط ده بيقولها **عن التربة**، مش عن القاعدة. مسجّلة في `combined_footing_rigidity.dart` وفي تست بيتحقق من التبسيط نفسه.
- **مصدر:** ص.6-74 (البند نفسه، مفيش قراءة إضافية مطلوبة).

## ٣) `f_ctr` في بند الخزان باراميتر لحد ما تتقرا (4-71-ب)

- **النص:** `f_ct = [f_ct(N) + f_ct(M)] ≤ f_ctr/(η₁η)` [4-88] ص.4-74، و`f_ctr` «إجهاد حد التشخير للخرسانة المعرضة للشد … من المعادلة (4-71-ب)» ص.4-75.
- **اللي لقيناه:** التاب بيحسب `C12 = 0.6*√f_cu` (يعني 3.55 عند f_cu 35) — وده متسق مع صيغة مقاومة الشد المعروفة، بس **المعادلة نفسها مااتقروتش**.
- **الأثر:** في `water_section_engine.dart` الـ`f_ctr` **باراميتر**؛ مفيش صيغة مكتوبة له في المحرك.
- **مش مقروء:** معادلة (4-71-ب) — اتدور في الباب الرابع 4-3-1 (ص.4-60..4-66) والفهرس.

## The bill's picture, and its hash

The picture is taken from the widget the screen mounts
(`deck/lib/widgets/concrete_bill_table.dart`), not drawn: a widget test renders
it with a real project and writes `build/concrete-bill.png`, and the workflow
`concrete-bill-png.yml` runs that test on demand (`workflow_dispatch` only; it
gates nothing).

The picture on record was taken at `a1bebf25` from the default building
(15 × 12 m, 5 floors, 900 m², 140 mm slab). Its hash, over the PNG's own bytes,
is **0bad1352** (FNV-1a, 32 bits), re-taken at `a1bebf25` when the footings'
dimensions were corrected, recorded in
`test/widgets/concrete_bill_table.hash`. A row that moves, a total that changes
or a line that goes missing changes the picture and fails that test, so a
report cannot carry a picture of a table that has since changed.

What the picture shows, in order: the concrete member by member with each
part's total, the two measures of the concrete with the whole difference named,
the steel's five items with the sheet's method beside the execution one, the tie
beams' reason, and the inventory - counted 6, short 2, not represented in the
model 5.

## The steel's 8 % is the sheet's number, not a structural one

`جداول Tables`!C81 is one cell: 8 %, applied to the sheet's reinforcement
total. The bill applies the same rate, and gives each family its share of it -
beams 8 % of their four measured items, footings 8 % of theirs - so the
families add up to the bill. That is **agreement with the sheet, not a claim
that one rate is right for every member**: a footing's steel is a mesh and
dowels, a beam's is bars and links, and their waste is not obviously the same
number. The sheet has no per-member rate to follow, and none is invented here.
If a per-member rate is wanted, it needs a source, and this line is the place
to record it.

**One source, one failure.** The sheet carries a single number for the whole
building, so an error in it is an error in every element at the same rate. The
bill inherits that: 8 % is not a check on anything, it is the sheet's own
assumption applied to the app's own measured items. **One source, one failure -
and no second crossing to check it against.**

**A support is dropped in silence.** `BuildingModel.columns` skips a column
when its grid intersection falls outside the site polygon or inside an opening.
The beam lines are built from the grid, not from the columns, so the beam that
crossed that intersection keeps its span and its design still treats the end as
supported: **a beam counted as supported on a column that is not there**. The
cantilever entry in `member-inventory.md` is the same fault seen from the other
side. It is dormant on the default building (12 intersections, 12 columns), and
it is not dormant on any plan with a set-back, a void or a balcony.

**The bill says a quantity, not how to cut it.** Waste taken as a percentage of
weight means the bill never tells the man that a bar cut at 11.4 m off a 12 m
stock loses half a metre, or how many such cuts there are. The better answer is
not a finer percentage, it is a cut plan; that is not today's work and it is
recorded here as the next thing the steel needs.

**What the 8 % is taken on, exactly.** The allowance is a percentage of the
four measured items' **weight** (`measured * steelWastePercentFromSheet / 100`),
not of their lengths and not of a bar count. That matters: waste in steel is
cut-offs and laps, which are born of **lengths** - a bar cut at 11.4 m off a
12 m stock wastes 0.6 m whatever it weighs. A percentage of the weight is the
sheet's way of avoiding the cut plan, and it is an **approximation, not a
calculation**. It is applied that way because the sheet applies it that way, and
this line is where a reader finds that out.

## The board is built, the call is missing

`QuantityBoard.of` has no caller in `lib/` outside the bill widget and the
tests. So the dashboard cards that were removed as "not wired" are not wired
because nothing builds the board: the engine side is finished and green, and the
missing piece is one call from a screen. Until a screen builds the board, no
number in this work reaches the app.

## The merge with deck-main, attempted and stopped

Attempted at `c1cf88f5` against `deck-main` `f79e0521`, on a scratch branch, and
abandoned rather than forced:

| | before | after merging deck-main |
|---|---|---|
| main steel | 23,428.6 | 19,059.4 |
| stirrups | 3,866.6 | 2,496.3 |
| total | 32,553.2 | 25,861.0 |

**After `deck/wire-load-path`, `modelColumnDesign` returns zero groups on the
quantities model - the bill loses 24 column groups.** The numbers moved because
the path broke, not because a design changed:
`modelColumnDesign` returns **zero column groups** on the default building once
deck-main is merged - no column concrete, no column steel - so the bill after
the merge is the bill of a building with no columns. The cause is not the field
that was removed (`BeamDesign.stirrupKg`, restored from `chosen.stirrupKg`, the
same `tie.outerKg`); it is the column chain, which now wants inputs the model
here does not carry.

Two things must happen before this branch can go into `deck-main`:

1. whoever owns the column chain says what the column design now needs, and the
   model supplies it - until then a merge loses every column;
2. the picture workflow was removed from this branch, by decision: `deck-main`
   now refuses any workflow that is not `analyze.yml`, `deck-apk.yml` or
   `deck-goldens.yml`, and the picture had already done its job - it was there
   to be looked at, and it was looked at. The test that takes it stays, behind
   `BILL_PNG`, so the picture can still be taken by hand.

Neither is a reason to change a number here: a bill with no columns is not a
bill, and the branch stays at 32,553.2 until the columns come back.

## One beam and one column, added up by hand

A hand check of the steel, on the default building, from the design's own
numbers: bar count x cut length x d^2/162.2, and the lap at 1.3 Ld (cl
4-2-5-4-1). Kg/m: 16 mm 1.5783, 12 mm 0.8878, 8 mm 0.3946.

| item | by hand | engine |
|---|---|---|
| Beam X1, bottom 4 x 16 mm over 5.000 m | 4 x 5.000 x 1.5783 = **31.566** | **31.566** |
| Beam X1, top 3 x 12 mm over 5.000 m | 3 x 5.000 x 0.8878 = **13.317** | **13.317** |
| Beam X1, extra top 2 x 16 mm over 3.000 m | 2 x 3.000 x 1.5783 = **9.470** | **9.470** |
| Column C1-G1, main 8 x 16 mm over 9.50 m | 8 x 9.50 x 1.5783 = **119.951** | **119.951** |
| Column C1-G1, lap 8 bars at 1.3 x Ld, Ld 0.80 m | 8 x 1.040 x 1.5783 = **13.131** | **13.131** |
| Column C1-G1, outer ties 64 at 1.760 m | 64 x 1.760 x 0.3946 = **44.445** | **44.445** |
| Column C1-G1, inner ties | 44.445 x 0.6 x 1 = **26.667** (the sheet's allowance) | **26.667** |
| Waste, 8 % of the four measured items | 0.08 x 30,141.89 = **2,411.35** | **2,411.4** |

The first hand figure for the lap was 16.414 kg, from assuming Ld = 1.00 m. The
engine's 13.131 is 8 x 1.040 x 1.5783, i.e. Ld = 0.80 m for 16 mm at fcu 30 /
fy 400. The difference was in the assumption, not in the engine - which is what
a hand check is for.

**The inner ties check, and they are an allowance, not a length.** The first
reading of 26.667 kg was that it implies a 1.055 m tie, which the detail does not
print; the second reading is the right one - `innerTieWeightFactor` = 0.6, so the
inner tie counts as **0.6 of the outer tie's weight**, per the sheet, and
44.445 x 0.6 x 1 = 26.667 exactly. That is a **weight allowance standing in for a
length**, the same kind of assumption as the 8 % waste: the sheet does not
measure the inner tie, it discounts the outer one. Recorded here so nobody reads
26.667 kg as a measured tie.

## The slab and the footing, added up by hand

Same method, on the two members the beam and the column did not cover. Slab
panel S1 is 5.00 x 6.00 m; footing C1-G1 is 2.25 x 2.25 x 0.45 m with 11 bars
each way at 200 mm.

| item | by hand | engine |
|---|---|---|
| Slab S1, bottom short 38 x 10 mm over 5.750 m | 38 x 5.750 x 0.6165 = **134.710** | **134.713** |
| Slab S1, top short 98 x 10 mm over 1.400 m | 98 x 1.400 x 0.6165 = **84.587** | **84.589** |
| Slab S1, bottom long 26 x 10 mm over 6.750 m | 26 x 6.750 x 0.6165 = **108.200** | **108.202** |
| Slab S1, top long 76 x 10 mm over 1.650 m | 76 x 1.650 x 0.6165 = **77.312** | **77.314** |
| Footing C1-G1, mesh one way 11 x 16 mm over 2.534 m | 11 x 2.534 x 1.5783 = **43.993** | **43.993** (x2 ways = 87.987) |
| Footing C1-G1, bar count at 200 mm over 2.25 m less 50 mm cover each side | (2.25 - 0.10)/0.20 + 1 = 11.75, so 11 bars | **11** |

The slab's four rows differ by 0.002-0.003 kg because the hand sum rounds the
bar weight to four decimals (0.6165 against 10^2/162.2 = 0.61652...); the
footing's mesh matches exactly, and its bar count is the floor of the spacing
rule, which is what the drawing does.

**What this says about the engine:** the arithmetic is bar count x cut length x
d^2/162.2 wherever it can be checked, and the cut lengths come from the clauses
the rows name. What it does not say is that the *design* is right - these are
the weights of the bars the engine chose, checked against the engine's own cut
lengths.

**Two numbers in the bill are coefficients, not measurements:** the 8 % waste
(`Tables!C81`) and the inner tie's 0.6 of the outer (`innerTieWeightFactor`).
Both are marked as such here because a coefficient can be bought against as if
it were measured.

## The stair: what a number would need

The stair is not counted, and the honest state is a line that says so rather
than a number. What a stair volume would need, none of which the model holds:

- the flight's geometry: going, rise, number of steps, waist thickness, and the
  landing's size - `lib/engine/design/stair/` designs a flight from these, and
  nothing in `BuildingModel` carries them. `stairI` and `stairJ` name the panel
  the stair sits in, and that is all;
- the width, which the panel gives, and the number of flights per storey, which
  it does not;
- and a decision about what the bill counts: the waist, the steps, the landing,
  and whether the beams round the stair well are already in the beam lines.

So the line stays "not counted" until a stair is built from the model. An
estimated volume here would be the one number in the bill with nothing behind
it, in a bill whose whole point is that every number has something behind it.

**Cantilevers are printed as their own line.** Not because every building has
one, but because the model cannot say whether this one does: a beam with a free
end is carried as a span between two supports and takes no root moment. A bill
that cannot tell must not read as a bill that checked, so the inventory names it
with that sentence and the count of members not represented goes from 5 to 6.

## ناقص في الموديل — model gaps, not bill gaps

**In one line each: the stair is missing and says so; the cantilever is designed
wrong; the column that is not there leaves a span standing on air.**

Three things the bill cannot count because the model cannot hold them. They are
recorded here, apart from the inventory, because the answer to each is a change
in `BuildingModel`, not in the quantities.

**1. The stair's geometry.** `stairI` and `stairJ` name the panel the stair sits
in and nothing else. A flight needs its going, rise, number of steps, waist
thickness, landing size and flights per storey; `lib/engine/design/stair/`
designs a flight from those inputs and nothing feeds it from the model. Until it
does, the bill prints "not counted" for the stair, and no volume is guessed.

**2. A beam's free end.** `BeamNode` carries `id`, `axis`, `spanM`,
`tributaryWidthM`, the loads, the slab share and a `fromPanels` flag. There is no
field for a free end, so a cantilever is carried as a span between two supports:
the beam takes `wL²/8` in mid-span and **no root moment at all**, where the
cantilever has `wL²/2` at the root. This is the worst of the three because it is
not a gap that shows: the beam is designed, the number is printed, and the steel
at the root is short. A balcony on a drawing today produces a beam that cracks
at the root and a bill that says nothing about it.

**3. A column that is not there.** `BuildingModel.columns` skips a column when
its grid intersection falls outside the site polygon or inside an opening. The
beam lines are built from the grid, not from the columns, so the beam that
crossed that intersection keeps its span and is still designed as supported - a
beam standing on a column that is not there. Dormant on the default building
(12 intersections, 12 columns), live on any plan with a set-back, a void or a
balcony.

**Where the load goes: nowhere.** With an opening over a grid intersection on
the 15 x 12 m building, the model goes from 12 columns to 11, the columns'
tributary area from 180 m2 to 150 m2, and their reactions from 8,004 kN to
6,856 kN. The 30 m2 that belonged to the dropped column is not picked up by its
neighbours - their tributaries are unchanged - so **1,148 kN of reaction leaves
the model with the column**, and the footings are designed on what is left. So
the fault is in three places at once: the beam stands on a support that is not
there, the load it carries reaches no column, and the foundations are sized
without it. The line for `findings.md`: **the grid says there is a column, the
code believes it, and the column is not there.**

**Checked, not assumed.** A 4 x 5 m bay with an opening over the corner
intersection (4, 5): columns go from 4 to 3, and the beam spans stay exactly as
they were - 4 spans, X1 still 4.0 m - so the beam at that corner is designed as
supported where no column exists. That makes the third item worse than a model
gap: the beam's supports are decided from the **grid**, not from the columns
that exist, so nothing lengthens the span and nothing moves the reaction to a
neighbour. The geometry is right for the grid and the support is not there. The
answer is in the beam and column chain - a beam's supports should be the columns
it has - not in a field on `BeamNode`.

All three are dormant on the default building and none of them is dormant in
general. The inventory names the first two as members the model cannot
represent; the third is a fault in a member the model thinks it has.
