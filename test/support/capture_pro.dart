import 'package:vocabnotebook/core/billing.dart';

/// Force Pro for a store capture, through the state the app actually reads.
///
/// A store screenshot is a picture of the app as the person who pays sees it.
/// Two ways to get this wrong have already cost a screenshot set:
///
/// 1. Forcing it with a prefs key. In pelvicfloortrainer the tier was seeded as
///    `pft_tier_v1`; the tier then moved to the billing state, the seed became
///    a no-op, every capture quietly rendered the free tier, and the report
///    screenshot turned into the paywall that sells it - while the tests stayed
///    green, because nothing asserted on what was on the screen.
/// 2. Forcing the flag but leaving the store unreachable. anxietytoolkit's
///    paywall frame shipped "The store is not reachable right now" onto a
///    listing image, so the advertisement for the paid version said the paid
///    version could not be bought.
///
/// So: set the state the screen reads, and assert on the screen. Returns a
/// restore function; call it in addTearDown.
void Function() proForCapture() {
  final before = Billing.isPro.value;
  Billing.isPro.value = true;
  return () => Billing.isPro.value = before;
}
