# The register's codes are per citation, not per file

**Decision, 24 December.** A file's row in `tool/citation-codes.txt` is the
default book for the citations inside it, and a citation may name its own book
inline: `ECP 201 8-7-3-2-3`. An inline book is checked against that book's own
register, and the page is required exactly as it is for a defaulted citation.

**Why it has to be per citation.** The seismic module cites two books in one
file, and it is not a mistake in the module: chapter 8 of ECP 201 (2012) is
where the seismic loads are, and 203 (2025) is where the detailing they carry
is - 6-8-2-1 p.6-81 sends the loads to 201 and keeps the confinement for itself,
and 3-2-1-1 gives the combination the forces enter. `lib/seismic_engine.dart`
cites 201 for every load number and 203 for four detailing clauses, and
`lib/seismic_card.dart` does the same at a smaller scale. One code per file
cannot say that, so the register either mislabels 73 load clauses as concrete
clauses or refuses to hold the file at all.

**What it is not.** It is not a second register in the code: the books already
have separate registers (`tool/citations.txt` for 203, `tool/citations-201.txt`
for 201), and this only says which register a given citation is checked against.
It is also not a default code for an unread number: a citation with no inline
book still takes the file's declared code, and a file with no row is still an
error rather than an inheritance.

**Order of landing.** This waits for `tool/citations-201.txt` to be on `train`
(the wind work's bundle). Until then the seismic files keep the code the
register gives them and the 201 numbers they cite are unlisted: a known debt,
recorded here rather than papered over by putting 201 numbers into the 203 list,
which would have made the concrete register read as if it had verified them.

## The book is printed beside the number, not only checked against it

**Decision, 27 December.** A register that knows which book a citation belongs
to protects the file; it does not protect the man reading the paper. On paper
«8-6-3-2» with no book beside it reads as 203's - and 203 has no seismic chapter
at all, so that reading lands in quality control of concrete. 203's own 6-8-1
p.6-78 sends the seismic forces to code 201, so both readings name a real clause
and only one is the one applied.

`lib/seismic_citation.dart` is now the only place a clause and its page are
written together: `seismicCitation('8-6-3-2', 'p.129')` prints «8-6-3-2 (كود
٢٠١) · p.129» on an Arabic page and «(ECP 201)» on an English one. The book is a
field on `SeismicGate` and `SeismicCheck`, not something a renderer infers from
the shape of the number - the 6-8-2-3 gate and the detailing rows say 203, and
they are 203's. `test/seismic_citation_book_test.dart` holds it, including a
source guard: no seismic screen may compose a clause and a page without the book.
