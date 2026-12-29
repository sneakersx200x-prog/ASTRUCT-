# Stailo: what it routes, and what it cannot

Two lists, and the second one is the point. The router is a keyword table in
`lib/assistant/stailo_router.dart` and a match against the rows the design made.
It never guesses: a question it cannot place gets one clarifying question with
examples taken from the open project's own rows.

**Patterns: 186** - 62 for "why this number", 51 for "what is missing", 73 for
"what makes it pass". Counted from the three lists in the router, Arabic and
English together.

## The four answers

| Question | Answered from | What the reply carries |
| --- | --- | --- |
| why this number | the check row | its name, its clause, its printed page, the substitution with this project's numbers, the verdict |
| what is missing | `AppState.modelGaps` + the not-computed rows' own fill-in lines | the field's name, the screen it is entered on, how many checks it opens |
| what makes it pass | the engine, run again | the value changed, from and to, the ratio before and after, and whether it passes |
| I do not have that | nothing | the sentence, and the list of what it can answer |

A word of five letters or more matches anywhere in the sentence; a shorter one
must start a word, so «عليه» does not read as «ليه».

## The questions it cannot route, and why

Each of these has no data behind it in this app, so the honest reply is "I do not
have that" or a clarifying question - never an answer assembled from a nearby
number.

1. **The code's own text.** «الكود بيقول إيه في 6-2-1-2-3؟» - the app holds
   clause numbers, pages and the readings taken from them, not the clause
   sentences. Answering would mean writing the code's words from memory.
2. **Money and cost.** «تكلفة الحديد كام؟» - there is no price anywhere in the
   project. Quantities exist; prices do not.
3. **A comparison across elements.** «أحسن عمود في المبني إيه؟» - there is no
   ranking. The rows carry verdicts, not scores, and ranking them would be an
   opinion dressed as a number.
4. **History.** «ليه الرقم اتغير من آخر مرة؟» - the project keeps its current
   values, not a log of them. Two versions of one number are not both held.
5. **A value that is not a check row.** «الكمية دي جت إزاي؟» - the sheet is built
   from `Check` and `SourceRef`, and a quantity row carries neither. It would
   need a source of its own before Stailo could explain it.
6. **A design request.** «صمم لي بلاطة 6×5» - that is the design screens' work,
   not the assistant's. Stailo reads designs; it does not start one.
7. **A bare number.** «0.458؟» - no row is named, so nothing can be placed. It
   asks which row instead of picking the only failing one.
8. **Two rows with the same name.** A question that scores the same against two
   rows is a tie, and a tie is asked about rather than broken by a guess.
9. **"Are you sure?" about a row it cannot name.** The words route to the why
   sheet, and with no row named there is no sheet to open - it asks which row.
10. **Anything in a third language, or in transliterated Arabic** (franco):
    «el raqam da gay menin» - the table is Arabic script and English only.

## Where the boundary is

The assistant answers about **rows the engine made**. A question that would need
a number the engine did not compute gets "I do not have that", and a what-if that
the probe cannot move gets "I cannot compute this: none of the values this app
can vary moves this row". Both are answers; neither invents one.
