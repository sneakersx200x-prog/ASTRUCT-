// The device's coordinate, read when the engineer asks for it.
//
// The permission is asked for at the moment the button is pressed, never at
// launch, and a refusal is an ordinary answer rather than an error: the page
// still opens, the picker still works, and the design is the same design. That
// is why this returns a null instead of throwing - the caller's refusal
// sentence already covers "off, refused, or no fix", and a thrown exception
// here would be a page that cannot be opened on a phone with the location off.
//
// The accuracy is carried through as the device states it, because the page
// refuses a fix whose accuracy is worse than the limit and has to say the
// number it refused.
import 'package:geolocator/geolocator.dart';

import 'site_resolver.dart';

/// The device's current fix, or null when there is none to be had.
Future<SiteFix?> readDeviceFix() async {
  try {
    if (!await Geolocator.isLocationServiceEnabled()) return null;
    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      return null;
    }
    final Position p = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 20),
      ),
    );
    return SiteFix(
      lat: p.latitude,
      lon: p.longitude,
      accuracyM: p.accuracy,
      at: p.timestamp.toUtc(),
    );
  } catch (_) {
    // No fix, a timeout, or a platform that has no location service at all:
    // the page answers with its refusal, and the picker is still there.
    return null;
  }
}
