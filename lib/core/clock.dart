/// The one place the app asks what time it is.
///
/// A capture build pins the instant: a frame that reads the wall clock goes
/// stale as the calendar moves ("This week" counts, dates on recent rows), and
/// two recording runs on different days would draw different pictures. A person
/// using the app gets the real clock, because captureMode is false outside
/// --dart-define=CAPTURE_MODE=true and always false in a release build.
class Clock {
  Clock._();

  static const bool captureMode =
      bool.fromEnvironment('CAPTURE_MODE') && !bool.fromEnvironment('dart.vm.product');

  /// 2026-12-17 12:00 UTC, the Thursday of the week the example records are dated in.
  static final DateTime _pinned = DateTime.utc(2026, 12, 17, 12);

  static DateTime now() => captureMode ? _pinned : DateTime.now();
}
