// The cover a test's fixture is designed at.
//
// Not a default and not a magic number. The engine refuses a config with no
// cover, because a cover is produced by the tables from the exposure class and
// the fire period; a test that designs a column states the cover it designs at,
// once, here, so a change to it is a change in one place and never a fallback
// inside the engine.
const double testCoverMm = 25;
