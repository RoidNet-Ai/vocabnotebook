import 'package:flutter_test/flutter_test.dart';
import 'package:vocabnotebook/core/billing.dart';

import 'support/capture_pro.dart';

/// The capture fixture itself is tested, because a fixture that silently stops
/// forcing Pro turns every store screenshot into an advert for a paywall and
/// nothing else goes red.
void main() {
  test('a capture can force Pro, and putting it back closes the gate again', () {
    expect(Billing.gating, isTrue, reason: 'the gate must start closed');
    final restore = proForCapture();
    expect(Billing.isPro.value, isTrue);
    expect(Billing.gating, isFalse, reason: 'a capture of a paid screen must render paid');
    restore();
    expect(Billing.isPro.value, isFalse);
    expect(Billing.gating, isTrue);
  });
}
