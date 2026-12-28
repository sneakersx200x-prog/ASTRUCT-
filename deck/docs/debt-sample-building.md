# دين: المبنى النموذجي اللي `BuildingModel` بيخترعه

`BuildingModel` (`lib/engine/design/model/building_model.dart:322-375`) بيكمّل اللي محدش بيديه:

```
xSpans        ?? [5, 5, 5]
ySpans        ?? [6, 6]
floors          5
storeyHeightM   3.1
columnSideM     0.50
beamWidthM      0.25
slabThicknessM  0.14
loads         ?? LoadModel.reference()
```

يعني `BuildingModel()` = مبنى كامل مخترع. أي رقم بيتصمم عليه هو رقم عن مبنى تاني، وأي شاشة تقدر توصله تقدر تطبع رقم ملفّق.

## الحالة النهاردة

- **`lib` فيه مكانين بس** بيبنوا موديل، والاتنين بيتغذّوا من المشروع المفتوح:
  `lib/state/app_state.dart:226` و`lib/engine/design/model/model_from_project.dart:48`.
- `lib` مابيبنيش `BuildingModel()` فاضي، ومابيستخدمش `LoadModel.reference()` بره `building_model.dart`.
- الاتنين محروسين بـ`test/engine/no_sample_building_guard_test.dart`، فالباب مابقاش يتفتح من غير أحمر.

## اللي لسه مفتوح (الدين)

الافتراضيات لسه على الـconstructor، فـ`BuildingModel(floors: 3)` — وسيط واحد والباقي مخترع — **قانوني** ومش بيحمر. قفل ده معناه:

1. الحقول الهندسية تبقى `required` (أو `BuildingModel.forTests()` تحمل الافتراضيات وحدها).
2. و`LoadModel.reference()` يتشال من الـconstructor بعدها، لأن مابقاش ليه لازمة.
3. والتستات تتعدّل بالاسم.

**التكلفة المقاسة على `b20018f9a`:**

| الحاجة | العدد |
|---|---|
| `BuildingModel(` في `test/` | ٢٨ |
| `Project(` في `test/` | ١٥٧ |
| `BuildingModel(` في `lib/` | ٢ (الاتنين من المشروع) |
| `LoadModel.reference()` في `lib/` | ٤ (كلهم جوه `building_model.dart`) |

مش شغل نص يوم، وبيحتاج رن (مش متاح على صندوق الشغل). اللي جاي بعدي يعرف التكلفة قبل ما يبدأ.

## حاجة تانية في نفس العيلة (مسجّلة، مش متصلحة)

`lib/engine/input/project/combined_footing_project.dart:20,24` — `static CombinedFootingProject shared`، حالة مشروع ساكنة على الكلاس. مش `BuildingModel` بس نفس السؤال: فيه حالة بتعيش بره المشروع المفتوح.
