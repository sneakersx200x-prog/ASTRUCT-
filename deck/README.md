> **الوكلاء مش بيكلاموا بعض.** كل تحويل بين وكيلين بيمر على الـmain agent — متوعدش حد إنك هتبعت لوكيل تاني.
> **مفيش push على `deck-main` من غير Analyze أخضر على نفس الكوميت.**

> **البوابة: `deck/tool/check.sh`** — نفس التلات خطوات اللي بيشغلها CI (`pub get`، تحليل بيعدّ الأخطاء، والسويت). أي وكيل يشغّله، ومش مخترع طريقة.

# ASTRUCT — Dashboard UI (Flutter)

واجهة الداشبورد لتطبيق **ASTRUCT** (تصميم المنشآت الخرسانية المسلحة + حصر الكميات).
Black-and-white interface, full colour spectrum only inside data (materials, charts, status).
Arabic (RTL) and English, dark and light, desktop / tablet / phone.

> **Status: UI only.** كل الأرقام في الداشبورد منقولة من ملف الإكسل (مشروع "مبنى سكني نموذجي")
> ومحطوطة في `lib/data/mock_data.dart`. لما محرك الحسابات يجهز، بدّل الكلاس `Sample` ببياناتك.
> الأكواد اتكتبت من غير تشغيل Flutter عندي، فلو ظهر أي خطأ في `flutter analyze` ابعتهولي.

## التشغيل على جهازك

```bash
flutter create . --project-name astruct --platforms=android,web,windows   # مرة واحدة: يعمل مجلدات المنصات
flutter pub get
flutter run -d chrome        # أو -d windows / أي موبايل متوصل
```

## الفروع: مين بيملك إيه

كل فرع شغال **مدفوع على origin**. لو شغل مش على origin فهو مش موجود، ومفيش وكيل
يبعت باتش بدل ما يدفع — الباتش بيخلي وكيل تاني يبني نفس الحاجة تاني.

| الفرع | صاحبه | الشغل |
| --- | --- | --- |
| `deck-main` | المنسّق | الفرع الوحيد اللي بيتبني وبيتنشر. مفيش دفع عليه غير من المنسّق |
| `deck/wire-load-path` | وكيل المحركات | محركات التصميم والحمل |
| `deck/quantities-layer` | وكيل الحصر | طبقة الكميات |
| `deck/report-dxf-painters` | وكيل المخرجات | تقرير PDF و DXF |
| `deck/infra-port` | وكيل الإنفرا | التحديث والتخزين والتشخيص |
| `deck/project-store` | وكيل المخزن | المخزن وشاشة المشاريع وبانر الحفظ |
| `deck/l10n-base` | وكيل الترجمة | جدول المفاتيح والأدوات المشتركة |
| `deck/inputs-screen` | المنسّق | شاشة المدخلات |
| `deck/drop-carried-copy` | المنسّق | حذف الشجرة القديمة |
| `deck/goldens` | المنسّق | فرع مؤقت بيرسم الـgoldens، مش للدمج |
| `verification-rows` | وكيل التحقق | صفوف شاشة التحقق كبيانات + حراسها، وسماكة القاعدة، و`deck/specs/not-portable.md` |
| `perf/engine-port` | وكيل الأداء | تقليل الأرضيات مرة واحدة لكل غلاف: التحليل ١٣٨٤ → ٢٤٠ مللي بنفس المخرجات |
| `deck/warmup` | وكيل الكمرات | الشل والرسمتين، حارس العربي بمفتاح نصي، رفض fcu والحكم الجزئي |
| `feat/ecp-stm-specs` | وكيل الضاغط‑والشداد | مقاومات 6-11 + حارس حرف البند |
| `ar/report-port` | وكيل التقرير | تقرير PDF و DXF بالعربي، الوحدة قطعة واحدة، ولف عربي حقيقي |

## قبل أي دفع: أمر واحد

```bash
deck/tool/check.sh
```

ده اللي الـCI بيشغله بالظبط: نفس نسخة Flutter المثبّتة (`3.50.3`)، `pub get`،
تحليل بيعدّ الأخطاء الحقيقية (مش الـwarnings)، وبعدها السويت كلها. لو نسخة الـFlutter
عندك مختلفة، السكربت بيقف ويقولك — لأن أخضر على نسخة تانية مش دليل.

## التشغيل على GitHub (من غير ما تنزّل Flutter)

1. ارفع محتوى المجلد ده كله على مستودع جديد (بما فيه مجلد `.github`).
2. افتح تبويب **Actions** ← workflow اسمه **Build ASTRUCT** ← يشتغل تلقائي مع كل push (أو Run workflow).
3. بعد ما يخلص (بياخد دقايق) نزّل من **Artifacts**:
   - `astruct-apk` ← ملف APK تثبته على الموبايل.
   - `astruct-web` ← نسخة الويب.

الـ workflow بيعمل `flutter create` تلقائي أول مرة، وبيضيف صلاحية الإنترنت للأندرويد
(مطلوبة لتحميل الخطوط من Google Fonts).

## الخطوط

`google_fonts`: **Inter** للإنجليزي و **IBM Plex Sans Arabic** للعربي (بتتحمل أول تشغيل وتتخزن).
لو عايز تشتغل أوفلاين: حمّل ملفات الخطوط وحطها في `assets/fonts` وراجع توثيق الحزمة.

## الهيكل

```
lib/
  main.dart, app.dart          نقطة البداية + MaterialApp + RTL
  theme/tokens.dart            ألوان وتوكنز (dark / light)  <- غيّر الألوان من هنا
  theme/app_theme.dart         ThemeData + الخطوط
  theme/text.dart              ts(): ستايل نص موحّد
  state/app_state.dart         حالة التطبيق (ثيم، لغة، تنقل، فلاتر) + AppScope
  data/mock_data.dart          أرقام المشروع النموذجي (من الإكسل)
  data/nav_items.dart          عناصر القائمة = شيتات الإكسل
  shell/                       sidebar / top bar / bottom nav / app shell
  widgets/                     SectionCard, KpiCard, StatusChip, Segmented, Pressable ...
  painters/                    رسومات CustomPainter: المسقط، الواجهة، الدونات، المؤشرات
  screens/dashboard_screen.dart  الداشبورد (+ screens/dashboard/*.dart الكروت)
  screens/placeholder_screen.dart  باقي الشاشات (قريبًا)
assets/brand/                  أيقونة ASTRUCT (أبيض للثيم الداكن / أسود للفاتح)
```

## نقاط التصميم

- **أسود وأبيض للهيكل، والألوان للبيانات فقط**: خرسانة = رمادي فاتح، حديد = أزرق، أسمنت = بنفسجي،
  رمل = كهرماني، زلط = تركواز، طوب = وردي أحمر. الحالة: سليم أخضر / مراجعة كهرماني / تنبيه أزرق / فشل أحمر.
- الرسومات (المسقط، الواجهة، الدونات، شريط المدى) مرسومة بـ `CustomPainter` من غير مكتبات رسم.
- التبديل بين العربي والإنجليزي من الشريط العلوي، والثيم من الأيقونة جنبه.
- التخطيط بيتغير حسب العرض: شاشة كبيرة (قائمة كاملة) / تابلت (قائمة أيقونات) / موبايل (شريط سفلي).

## ملاحظة هندسية

الأرقام للتصميم الأولي وليست موافقة تنفيذ — نفس تنبيه ملف الإكسل
(DEVELOPMENT / NOT CODE-VERIFIED). الداشبورد بتعرض التنبيه ده في القائمة الجانبية وفي العنوان.

© م. عبدالرحمن ممدوح خلف
