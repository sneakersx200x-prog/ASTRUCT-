# Golden bypasses

Every time a master is re-recorded over the drift limit with
`GOLDEN_ALLOW_DRIFT=1`, the run has to be able to find the decision written
here. `test/flutter_test_config.dart` refuses the bypass when the golden's file
name is not in this file, so this is not a note beside the work: it is the
condition for the work to run.

The drift limit is 25 % of the picture. Below it, a redraw is recorded without
asking. Above it, someone has to say what changed and that they looked.

| golden | measured drift | limit | why it moved | looked at the picture |
| --- | --- | --- | --- | --- |
| `load_chain_columns.png` | 26.9 % | 25 % | The chain's conservation was broken: one storey's input was compared with the whole building's soil, so every column read a 528 kN leak and the chip said LEAK over a footings figure that matched to 0.00. `LoadChain.buildingFloors` and `BuildingChain.soilKN` fixed it; the numbers on the screen moved (Load at the base 1185.90 → 766.40) and the chip went back to BALANCED. | yes — chip green, "MATCHES THE CHAIN", differs by 0.00 kN |
| `load_chain_panels.png` | 27.5 % | 25 % | Same fix, read from the slab end: S1's one-floor load is the beam ends' shares now (385.59 kN on 30.000 m2), and the wall that was read into every project is gone. | yes — BALANCED, S1 30.000 m2, B1/B4/B10/B12 listed |
| `footings_from_model.png` | 52.0 % | 25 % | The wall stopped being read into every project that never entered one, and the test that records this picture used to assert a row labelled "C1" that the screen has never printed (it failed the same way on `0eeffd51`, before any of this work). The test now asserts what the tab prints - the columns block and "the design follows these" - and the picture is recorded from that state. | yes — 12 COLUMNS, the soil report's numbers, REVIEW chip |

| `exposure_review_card.png` | new master | 25 % | Recorded from the Inputs screen as it is today: the screen is **still English** while the aggregate screen beside it is Arabic. The picture is right for the tree it was recorded on, and it will move the day `inputs_screen.dart` is translated - re-record it then, and read the new picture rather than accepting the diff. | yes - the exposure conflict notice, the 0 mm durability cover and the two cover verdicts all read as they should |

| `project_data_360.png` | 21.8 % | 25 % | The Exposure class row read `cover/exposure`, the name the one-home work retired: nothing writes it any more, so the row was frozen on whatever was saved before the move. It now reads `model/exposureClass` and works the name out when it draws. | partly - the sheet above the fold renders as before; the Exposure class row sits below the fold in this 360x800 crop and was not read off the pixels, so what is verified here is the source key, not the drawn row |
| `project_data_light_360.png` | 21.8 % | 25 % | The same row, the same fix, on the light sheet. | partly - same crop, same limit |

A bypass recorded here is not a judgement that the new picture is right. It is a
record of what was decided, by whom, and whether anyone looked.
| cost_card_view.png | 25.8% | 25% | The harness now hands `MaterialApp` the app's own theme instead of Material's default, so the card is drawn on the app's dark ground instead of white. Nothing in the card moved; the ground did. | yes - before and after read side by side |
