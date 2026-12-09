import 'dart:io' show Platform;

import 'package:square_mobile_payments_sdk/square_mobile_payments_sdk.dart';
import 'package:uuid/uuid.dart';
import 'tap_to_pay_service.dart';

class SquarePaymentException implements Exception {
  final String message;
  SquarePaymentException(this.message);

  @override
  String toString() => message;
}

/// Thin wrapper around the Square Mobile Payments SDK. Owns the
/// authorize-before-charging dance so screens never touch the SDK directly.
class SquarePaymentService {
  final SquareMobilePaymentsSdk _sdk = SquareMobilePaymentsSdk();
  final Uuid _uuid = const Uuid();

  /// Makes sure Tap to Pay on iPhone is enabled and ready before charging.
  /// If this phone hasn't accepted Apple's Tap to Pay terms yet, the button
  /// opens them right here in checkout (Apple requirements 3.7 / 5.3). If the
  /// reader is still being prepared, waits for it; the payment screen shows
  /// an "initializing" state meanwhile (5.7).
  Future<void> _ensureTapToPayReady() async {
    final ttp = TapToPayService.instance;
    await ttp.ensureAuthorized();
    if (!Platform.isIOS) return;

    await ttp.refresh();
    if (ttp.status == TapToPayStatus.notEnabled) {
      final enabled = await ttp.enable();
      if (!enabled) {
        throw SquarePaymentException(ttp.errorMessage ??
            'Tap to Pay on iPhone isn\'t turned on yet. Accept the terms to start taking payments.');
      }
    }
    if (ttp.status == TapToPayStatus.unsupported) {
      throw SquarePaymentException('This iPhone can\'t use Tap to Pay on iPhone. It needs an iPhone XS or later.');
    }
    if (ttp.status == TapToPayStatus.error) {
      throw SquarePaymentException(ttp.errorMessage ?? 'Tap to Pay on iPhone isn\'t available right now.');
    }
    if (!await ttp.waitUntilReady()) {
      throw SquarePaymentException(ttp.errorMessage ??
          'Tap to Pay on iPhone is still getting ready. Check the internet connection and try again in a moment.');
    }
  }

  /// Prompts the buyer to tap their card and returns the real Square payment
  /// ID once the charge succeeds. Throws [SquarePaymentException] if the SDK
  /// reports anything other than success — callers should NOT record a local
  /// sale on failure, unlike a successful charge which must be recorded
  /// before any network call.
  Future<String> charge({required int amountCents}) async {
    await _ensureTapToPayReady();

    final paymentAttemptId = _uuid.v4();

    final Payment payment = await _sdk.paymentManager.startPayment(
      PaymentParameters(
        amountMoney: Money(amount: amountCents, currencyCode: CurrencyCode.usd),
        paymentAttemptId: paymentAttemptId,
        processingMode: ProcessingMode.autoDetect,
        allowCardSurcharge: false,
      ),
      PromptParameters(
        // On iOS, Square treats Tap to Pay on iPhone as an "additional" method:
        // without it the default prompt only says "Connect hardware". Manual
        // keyed entry and cash stay off on purpose.
        additionalPaymentMethods: Platform.isIOS ? const [AdditionalPaymentMethodType.tapToPay] : const [],
        mode: PromptMode.defaultMode,
      ),
    );

    final paymentId = payment.id;
    if (paymentId == null || paymentId.isEmpty) {
      throw SquarePaymentException('Square reported success but returned no payment ID.');
    }
    return paymentId;
  }
}
