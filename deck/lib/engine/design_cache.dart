// A design kept against the fingerprint of the inputs it was computed from.
//
// The expensive engines in this app take a building and answer in hundreds of
// milliseconds. The same building asked twice is the same answer, and asking
// again is time the reader spends looking at a spinner. This keeps the answer
// against a key the caller builds - and only the caller can build it, because
// only the caller knows what its engine reads.
//
// Three rules this file is built to keep, and the reason it has no defaults:
//
//   * The fingerprint is required, positional and has no fallback. A cache that
//     invents its own key from part of the inputs is a cache that lies quietly:
//     it returns a design for a building that no longer exists, and nothing on
//     the screen says so. A caller that cannot state its inputs does not get a
//     cache.
//
//   * The version is required and part of every stored entry. When the shape of
//     an engine's inputs changes - a field added, a unit changed, a formula
//     corrected - the version is bumped, and an entry written by the old shape
//     is counted as stale and recomputed rather than read as if it were current.
//
//   * Every outcome is counted. A hit, a miss and a stale entry are three
//     different facts, and a cache whose counters are all zero on the second
//     call of one building is a cache that is not being used. The tests read
//     these counters, and so can a screen that wants to say where its number
//     came from.

/// What a [DesignCache] did with one request.
enum DesignCacheOutcome {
  /// The fingerprint was held and the version matched: the stored answer.
  hit,

  /// The fingerprint was not held: the engine ran.
  miss,

  /// The fingerprint was held by an entry from another fingerprint version:
  /// the engine ran, and the old entry is gone.
  stale,
}

/// One engine's answers, keyed by a fingerprint its caller builds.
class DesignCache<T> {
  DesignCache({required String fingerprintVersion, this.maxEntries = 8})
      : assert(maxEntries > 0, 'a cache that holds nothing is not a cache'),
        _version = fingerprintVersion;

  /// The shape of the inputs this cache's engine reads. [bumpVersion] moves it
  /// when that shape changes, so an entry written before the change is counted
  /// as stale and recomputed rather than read as if it were current.
  String _version;
  String get fingerprintVersion => _version;

  /// How many answers are kept. The oldest goes first: a reader opens one
  /// project at a time, and eight is more than the screens that can be open.
  final int maxEntries;

  final Map<String, _Held<T>> _held = {};

  int _hits = 0;
  int _misses = 0;
  int _stales = 0;

  /// Answers served from the cache.
  int get hits => _hits;

  /// Requests the cache had never seen.
  int get misses => _misses;

  /// Requests whose entry was written by another fingerprint version.
  int get stales => _stales;

  /// Answers currently held.
  int get entries => _held.length;

  /// Whether [fingerprint] is held **and** current. A stale entry is not held:
  /// it is what the next request replaces.
  bool holds(String fingerprint) =>
      _held[fingerprint]?.version == fingerprintVersion;

  /// The answer for [fingerprint], computed by [compute] when it is not held.
  ///
  /// [compute] is called only on a miss or a stale entry, and its answer is
  /// what this returns - so a caller cannot get a value the engine did not
  /// produce for that fingerprint.
  T read(String fingerprint, T Function() compute) {
    final held = _held[fingerprint];
    if (held != null && held.version == fingerprintVersion) {
      _hits++;
      return held.value;
    }
    if (held != null) {
      _stales++;
      _held.remove(fingerprint);
    } else {
      _misses++;
    }
    final value = compute();
    if (_held.length >= maxEntries) {
      // The oldest entry: a Map keeps insertion order, and a hit does not move
      // an entry, so this is the one that has gone longest without being read.
      _held.remove(_held.keys.first);
    }
    _held[fingerprint] = _Held<T>(fingerprintVersion, value);
    return value;
  }

  /// Moves the fingerprint version. Every held entry becomes stale: the next
  /// request for its fingerprint computes again and counts a stale, which is
  /// what an engine whose inputs changed shape needs.
  void bumpVersion(String version) {
    _version = version;
  }

  /// Drops everything. Called when the reader changes something the fingerprint
  /// does not describe - a unit, a setting, a language - and wants the next
  /// request to compute rather than to be answered from a world that moved.
  void invalidate() => _held.clear();

  /// Drops one fingerprint, for a caller that knows exactly what it changed.
  void invalidateFingerprint(String fingerprint) => _held.remove(fingerprint);
}

class _Held<T> {
  const _Held(this.version, this.value);
  final String version;
  final T value;
}
