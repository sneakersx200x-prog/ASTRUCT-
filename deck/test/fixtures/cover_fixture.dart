/// The cover a test fixture is pinned at.
///
/// fixture: the cover is pinned so the test measures the steel and not the
/// cover. It is not a default and it is not the app's number: the engine takes
/// the cover as a required argument now, and a test that wrote 25 as a bare
/// literal would read as a default the engine still carries.
const double testCoverMm = 25;
