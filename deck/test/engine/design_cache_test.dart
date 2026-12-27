// The cache answers for the fingerprint it was given, counts what it did, and
// never reads an entry written by another version of the inputs.
//
// Each test here is one way a cache can lie: answering for a building that
// changed, answering from an entry written before a formula changed, or
// reporting a hit when it computed. The counters are the assertion, because a
// cache that computes every time and says nothing looks exactly like a cache
// that works.

import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design_cache.dart';

void main() {
  test('the same fingerprint is computed once and served after', () {
    final cache = DesignCache<int>(fingerprintVersion: 'v1');
    var runs = 0;
    int design() => ++runs;

    expect(cache.read('a|b|c', design), 1);
    expect(cache.read('a|b|c', design), 1);
    expect(runs, 1, reason: 'the engine ran once');
    expect(cache.hits, 1);
    expect(cache.misses, 1);
    expect(cache.stales, 0);
  });

  test('a changed input is a different fingerprint, and computes again', () {
    final cache = DesignCache<int>(fingerprintVersion: 'v1');
    var runs = 0;
    int design() => ++runs;

    cache.read('loads=30', design);
    final second = cache.read('loads=31', design);
    expect(second, 2, reason: 'a different load is a different answer');
    expect(cache.misses, 2);
    expect(cache.hits, 0);
    expect(cache.entries, 2);
  });

  test('a version that moves under a held entry makes it stale', () {
    final cache = DesignCache<int>(fingerprintVersion: 'v1');
    cache.read('a', () => 1);
    expect(cache.holds('a'), isTrue);
    // A cache built for another shape of the same inputs holds nothing.
    final moved = DesignCache<int>(fingerprintVersion: 'v2');
    expect(moved.holds('a'), isFalse);
    expect(moved.read('a', () => 2), 2);
    expect(moved.hits, 0);
  });

  test('a version bump makes every held entry stale, not a hit', () {
    final cache = DesignCache<int>(fingerprintVersion: 'v1');
    var runs = 0;
    int design() => ++runs;
    expect(cache.read('a', design), 1);
    cache.bumpVersion('v2');
    expect(cache.holds('a'), isFalse);
    expect(cache.read('a', design), 2, reason: 'computed again, not read');
    expect(cache.stales, 1);
    expect(cache.hits, 0);
    expect(cache.fingerprintVersion, 'v2');
  });

  test('invalidate makes the next request compute', () {
    final cache = DesignCache<int>(fingerprintVersion: 'v1');
    var runs = 0;
    int design() => ++runs;
    cache.read('a', design);
    cache.invalidate();
    expect(cache.read('a', design), 2);
    expect(cache.misses, 2);
    expect(cache.hits, 0);
  });

  test('one fingerprint can be dropped on its own', () {
    final cache = DesignCache<int>(fingerprintVersion: 'v1');
    cache.read('a', () => 1);
    cache.read('b', () => 2);
    cache.invalidateFingerprint('a');
    expect(cache.holds('a'), isFalse);
    expect(cache.holds('b'), isTrue);
  });

  test('the oldest answer goes when the cache is full', () {
    final cache = DesignCache<int>(fingerprintVersion: 'v1', maxEntries: 2);
    cache.read('a', () => 1);
    cache.read('b', () => 2);
    cache.read('c', () => 3);
    expect(cache.entries, 2);
    expect(cache.holds('a'), isFalse, reason: 'the oldest went first');
    expect(cache.holds('b'), isTrue);
    expect(cache.holds('c'), isTrue);
  });

  test('the engine runs only when the answer is not held', () {
    final cache = DesignCache<String>(fingerprintVersion: 'v1');
    var runs = 0;
    String design() {
      runs++;
      return 'design $runs';
    }

    for (var i = 0; i < 5; i++) {
      expect(cache.read('same', design), 'design 1');
    }
    expect(runs, 1);
    expect(cache.hits, 4);
    expect(cache.misses, 1);
  });
}
