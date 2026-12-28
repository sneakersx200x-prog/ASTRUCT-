# الشاشات: ١٩ شاشة في الشجرة القديمة، وحالة كل واحدة في `deck`

الشجرة القديمة: `apps/mobile_app/lib/**/*_screen.dart` (١٩ ملفًا).
الشجرة الجديدة: `deck/lib/screens/` (inputs · projects · dashboard · placeholder · splash · soil/floors sections · slab).

الحالة: **في deck** = الشاشة موجودة. **محتاج نقل** = موجودة في القديم بس. **محتاج ربط** = موجودة في deck بس مش بتقرا محرك.

| # | الشاشة (القديمة) | أسطر | في deck؟ | المحرك اللي بتستدعيه | الحالة |
|---|---|---|---|---|---|
| 1 | `slab_screen.dart` | 222 | آه — `lib/screens/slab/slab_screen.dart` | `slab_engine` | **موصولة** (٥ حقول → المحرك → صفوف) · مش على الشِل |
| 2 | `slabs_screen.dart` | 333 | لأ | `loads_engine` + `slab_engine` | محتاج نقل |
| 3 | `beams_screen.dart` | 166 | لأ | `designBeamLineWithLoads` | محتاج نقل |
| 4 | `beam_line_screen.dart` | 210 | لأ | `designBeamLineWithLoads` | محتاج نقل |
| 5 | `column_screen.dart` | 864 | لأ | `column_engine` | محتاج نقل |
| 6 | `footing_screen.dart` | 187 | لأ | `footing_engine` | **مش من نصيبي** — وكيل حمل العمود بيبنيها (`footingsFromColumns`) |
| 7 | `combined_footing_screen.dart` | 223 | لأ | — (مفيش import محرك) | **مش من نصيبي** — مع وكيل حمل العمود |
| 8 | `pile_cap_screen.dart` | 216 | لأ | `pile_cap_engine` | محتاج نقل |
| 9 | `plan_screen.dart` | 507 | لأ | `loads_engine` | محتاج نقل |
| 10 | `panel_screen.dart` | 218 | لأ | `slab_engine` | محتاج نقل |
| 11 | `loads_screen.dart` | 329 | لأ | `loads_engine` | محتاج نقل |
| 12 | `new_project_screen.dart` | 178 | لأ | — | محتاج نقل |
| 13 | `projects_screen.dart` | 307 | آه — `lib/screens/projects_screen.dart` | — | **موجودة** · محتاج ربط بالمحركات الجديدة |
| 14 | `inputs_screen.dart` | 616 | آه — `lib/screens/inputs_screen.dart` | محرك الركام + التربة + المناسيب | **موصولة جزئيًا** (تربة ✓ · مناسيب ✓ · زلازل ✗) |
| 15 | `settings_screen.dart` | 174 | لأ | — | محتاج نقل |
| 16 | `frame_loads_screen.dart` | 472 | لأ | — | محتاج نقل |
| 17 | `frame_actions_screen.dart` | 333 | لأ | — | محتاج نقل |
| 18 | `design_system_screen.dart` | 117 | لأ | — | محتاج نقل |
| 19 | `splash_screen.dart` | 62 | آه — `lib/splash/splash_screen.dart` | — | **موجودة** |

## اللي مش من الـ١٩ وموجود في deck

- `dashboard_screen.dart` — الشاشة الحقيقية، وبتقرا المشروع المفتوح.
- **الخمس كروت اتشالت** (`checks_card` · `donut_card` · `elevation_card` · `indicators_card` · `plan_card`) مع `lib/data/mock_data.dart` و`painters/plan_painter.dart` و`painters/range_bar_painter.dart`، في `deck/drop-mock-dashboard`. كانت بتقرا `Sample` — مبنى مكتوب بالإيد — ومفيش فيها استيراد محرك واحد. ترجع بلوكات على الداشبورد موصولة بمحركاتها: جدول الفحوصات من صفوف `Check`، والدونات من محرك الكميات، والمسقط من `model.storeyHeights`، والمؤشرات من الكميات مع `project_cost`، والمخطط من geometry الـ`plan_editor`.
- `placeholder_screen.dart` — شاشة مؤقتة، تتشال لما الشاشات توصل.

## قاعدة النقل

نفس الحقول، نفس الترتيب، نفس الأسماء. الشاشة بتقرا `Check` من `toChecks()` لما يتدمج (الباتشات موجودة، مش على الفرع)؛ لحد ساعتها بتقرا `List<Computed>` من المحرك زي `slab`. `definition` بيتعرض صف تعريف بلا حكم. `notComputed` مش `fail`.
