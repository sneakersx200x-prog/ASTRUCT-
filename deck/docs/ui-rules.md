# قواعد الواجهة — مكتوبة مرة واحدة، وكل شاشة بتطبّقها

## ١) مفيش رقم من الهوا — أهم قاعدة
`?? <value>` على حقل تصميم ممنوع، و`?? 0` أخطرهم. القيمة الناقصة `null`، والشاشة بتسمّي الناقص.
`app_state.model` بيرجّع `null`، و`modelGaps` بيسمّي كل ناقص.

## ٢) العرض: مفيش صف بيفيض
كل صف محتواه ممكن يتعدى عرض الشاشة يتحط في `SingleChildScrollView(scrollDirection: Axis.horizontal)` أو يتحول لعمود. مفيش صف بيسيب محتواه يطلع برة الحد.
**السبب:** شاشة الإطار القديمة كانت بتفيض ١١ بكسل على ٣٦٠، والصف اللي مش بيتلف هو الصنف، مش الشريط.

## ٣) التست: واحد بيلف، مش واحد لكل شاشة
`test/screens_360_test.dart` بيلف على كل شاشة على **٣٦٠×٧٨٠ في العربي والإنجليزي** ويسأل `takeException()`. شاشة جديدة تدخل القايمة في التست، مش تست جديد.
**أي تست بيتشغل بمقاس، المقاس في اسمه.**

## ٤) الرسمة جزء من الشاشة، مش إضافة
شاشة تصميم من غير رسمة مش شاشة تصميم. الرسمة بتتبني مع الشاشة في نفس الشغل، مش بعدها.
**الرسمة بمقياس مطبوع معلن** (مثلًا ١:١٠) والخانة بتتحسب منه — مش صندوق بيتمط والرسمة جوّاه بلا معنى.

## ٥) الحكم والغياب
`notComputed` مش `fail`. صف `definition` بيتعرض بلا كلمة حكم. رقم اتاحسب ومش مسنود ببند = `review` + `evidence: calculation` + `fillIn` بيسمّي الناقص.

## ٦) رقم ووحدة: وحدة واحدة
الرقم والوحدة بيتعزلوا مع بعض بـ`U+2066` (LRI) عشان يتقروا `115.0 mm`، ومش `mm 115.0`.
كل مرجع بند بيتعزل على الرقم نفسه: `جدول \u20662-25\u2069`.

## ٧) النص
عربي فصيح في الشاشات، لاتيني في الأرقام والخانات. كل نص بيعدي على `tr()` بمفتاح في القاموس — مفيش حرف عربي في `lib/` برة `l10n.dart` (تست الحارس بيمنع).

## ٨) قيمة واحدة، بيت واحد
مفيش حقل تعديل جوه كارت قراية. القيمة بتتكتب في مكان واحد، والشاشات التانية بتقراها.

## ٩) البُعد الصغير بيترسم برة العنصر
أي بُعد بيقيس مسافة صغيرة جوه عنصر (الغطا، سماكة طبقة، مسافة حديد) بيترسم **برة** العنصر بخط شاهد — مش جوّه. البُعد اللي جوه بيتلخبط مع اللي بيقيسه.

## ١٠) الفحص على مقاس الطباعة، مش على ثامبنيل
أي رسمة أو شيت التطبيق بيرسمه لازم يتحقق على مقاس الورق اللي هيطبع عليه (A3/A4) قبل ما يبقى جاهز. **الثامبنيل مش دليل:** الخط اللي بيبان على ١٠٠٪ بيختفي على ٤٠٪، والتصغير هو اللي بيخلي الشيت باهت.
الحد الأدنى: أوزان الخطوط، والحديد، والغطا، والأبعاد — كلهم يبانوا على مقاس الطباعة.

## ١١) الصورة بلغة واحدة على المسارين
صورة الشاشة تتبنى بلغة واحدة على المسارين — `AppTheme` و`AppState` — وإلا الصورة بتطلع بلغتين، واللي بيشوفها يقول الترجمة ناقصة وهي مش ناقصة.
ومعاها: أي دليل بصري لازم يبيّن النص اللي الكلام عنه، بحجم يتقري، باللغة اللي الكلام بيها.

## ١٢) رقم بيتحسب ومش معروض محدش بيلاقيه
محرّك بيرجّع رقم مالوش شاشة ولا ورقة ولا كارت = رقم ميت: محدش بيقدر يشوفه ولا يعترض عليه. ولو الشاشة موجودة ومش مربوطة بالقائمة، دي نفس الحالة بلبس تاني.
**الحالة:** عرض شرخ الكاب كان محسوب ومقروء من `quantity_board` بس، والفرق بينه وبين البند ٤-٣-٢ كان ٤٠٪ حديد ومحدش شايفه. وشاشة الفلات سلاب موجودة من غير أي عنصر في `Nav`.

## ١٣) حارس على الصنف، مش فحص على الحالة
القاعدة اللي بتتنفذ في كونستركتور واحد أو تست واحد بتتكسر من سابع مكان بينادي. الحارس يتكتب على الكلاس نفسه.
**الحالة:** حارس خطوط الرسام، وحارس `$INSUNITS` على كاتب الـDXF، و«كل `Check` لازم يظهر في تاب الفحوصات».

## ١٤) الحقل المملي من التطبيق بيقول إنه مملي
أي حقل بيبدأ بقيمة من عند التطبيق بيتعلّم `default`؛ الحقل اللي المهندس لازم يكتبه يبدأ فاضي؛ والرقم اللي التطبيق حسبه بيتعلّم إنه بتاع التطبيق — في الشاشة والـDXF والورقة.
**الحالة:** `adjacentDiff` كان في المحرك ومش في الشاشة؛ وحد التعرض للكاب كان ٠.٢٠ مم في المحرك ومش على أي شاشة.

## ١٥) سطر الحالة بيسمّي العنصر واللي ناقص فيه
«التصميم عدّى · التفصيل ناقص: طول حديد منتصف البحر» سطر المهندس بيتصرف عليه. `FAIL` مش سطر.
**الحالة:** تقرير الفلات سلاب.

## A right-anchored label sits 0.3 mm short of its ink

`SheetLabelAlign.centreRight` holds the label's **box** on the anchor point, not
its ink: the box's right edge is the point, and the glyph's right side bearing
inside it means the ink ends 0.30 mm before the point for digits, 0.11 mm for
`قطاع`, 0.14 mm for `mm`, 0.22 mm for a long Arabic word.

That is a label offset, not a dimension error. On an A2 sheet at 1:25 it is
7.5 mm on the ground, on a rebar schedule rather than a span. The fault it
replaced was the word shifting by its **whole width** (about 20 mm) for want of
a right anchor; 0.3 mm is the remainder, and it is written down here rather than
chased.

Why not the ink: `getBoxesForSelection` with `boxHeightStyle` and
`boxWidthStyle` both `tight` returns the **layout box** - for `450` in Manrope
at 2.5 mm its right edge is the advance to the last bit (4.4426 mm against an
advance of 4.4426 mm), so the bearing it reports is 0.00 for every word. The
only ink measurement we have is a raster table (`lib/painters/sheet_ink_bearings.dart`,
per mille of the em, 300 dpi), and its Arabic right bearing reads 0.195 mm for
`قطاع` where the 600 dpi raster measured 0.11: the table takes the last rune of
the shaped word as the right-hand glyph, which is the correct end for Latin and
the wrong end for a word that runs right to left.

So: two approximations, 0.3 mm apart, and neither is exact. The box anchor is
the one in the tree.
