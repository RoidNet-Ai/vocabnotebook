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

  /// The instant a capture should draw, for a test that is not built with
  /// --dart-define=CAPTURE_MODE=true.
  ///
  /// The capture tests run through plain `flutter test`, where captureMode is
  /// false and now() is the wall clock - so a frame that draws a date drew
  /// today's, and its golden went stale overnight. On 27 December the two
  /// signature frames failed for exactly that: the committed golden read
  /// 25/24/23 December and the run drew 26/25/24, one day later, with the
  /// picture otherwise identical. A test sets this and draws the instant a
  /// capture build draws.
  static DateTime? pinnedForTest;

  /// The instant a capture build pins to, so a test can use the same one.
  static DateTime get captureInstant => _pinned;

  static DateTime now() =>
      pinnedForTest ?? (captureMode ? _pinned : DateTime.now());
}
