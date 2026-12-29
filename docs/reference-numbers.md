# Numbers the reference projects stand on

A screenshot says what a page looks like, not which project it is. Every number
here is written under the name of the project it came from, and each one has a
guard that fails when it moves. `bearing_single_source_test.dart` holds the
relation (utilisation x q_allow = gross pressure); this file's guard holds the
number. The relation is satisfied by every pair that keeps it, so on 29 Dec 2026
the pressure moved from 343 to 349 kN/m2 with the relation guard green.

## Project: the reference building

Built by `writeReferenceValues` in `lib/data/reference_project.dart`: 5 floors,
3 x 2 bays, 12 columns.

| what | value |
| --- | --- |
| allowable bearing | 250 kN/m2 |
| service ratio | 1.4449690837549183 = 12.853 / 8.895 |
| service load | 8.895 kN/m2 |
| ultimate floor load | 12.853 kN/m2 |

Gross pressure per pad, kN/m2 (utilisation in brackets):

| pad | q | u |
| --- | --- | --- |
| C1 | 231.8 | 0.927 |
| C2 | 248.7 | 0.995 |
| C3 | 231.8 | 0.927 |
| C8 | 245.1 | 0.980 |
| C9 | 243.9 | 0.976 |
| C10 | 245.1 | 0.980 |
| C15 | 245.1 | 0.980 |
| C16 | 243.9 | 0.976 |
| C17 | 245.1 | 0.980 |
| C22 | 231.8 | 0.927 |
| C23 | 248.7 | 0.995 |
| C24 | 231.8 | 0.927 |

Guard: `test/engine/footing_pressure_numbers_test.dart`.

## Project: the footings screen fixture

The project in `test/screens/footings_not_computed_shot_test.dart`: 2 floors,
5+5 by 6+6 m, slab 140 mm, column 500 mm, bearing 250 kN/m2.

The numbers on that page have NOT yet been read as numbers - the only record is
the picture and the comment beside it, and the two disagree (the comment says
343 and 1.37; the page has shown 349 and 1.39). Until they are read off the
engine and written here, this section is open, and the guard covers the
reference building only.
