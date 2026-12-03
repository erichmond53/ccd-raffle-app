import 'dart:io' show Platform;

import 'package:square_mobile_payments_sdk/square_mobile_payments_sdk.dart';
import 'package:uuid/uuid.dart';
import 'api_client.dart';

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
  final ApiClient _api = ApiClient();
  final Uuid _uuid = const Uuid();

  /// Authorizes against Square if not already authorized this session.
  /// Fetches the current limited-scope access token from our server. The SDK
  /// stays authorized across launches, so this only runs when it isn't.
  Future<void> ensureAuthorized() async {
    final state = await _sdk.authManager.getAuthorizationState();
    if (state == AuthorizationState.authorized) return;

    final auth = await _api.getMobileAuth();
    await _sdk.authManager.authorize(auth.accessToken, auth.locationId);
  }

  /// iOS only: Tap to Pay on iPhone needs the merchant's Apple Account linked
  /// once per device (Apple shows its own Tap to Pay terms sheet). Must run
  /// after [ensureAuthorized]. No-op once linked, and on Android.
  Future<void> ensureTapToPayLinked() async {
    if (!Platform.isIOS) return;
    final settings = _sdk.tapToPaySettings;
    if (await settings.isAppleAccountLinked()) return;
    await settings.linkAppleAccount();
  }

  /// Square's own prompt just says "Connect hardware" when no reader is ready.
  /// Fail early instead, with the Tap to Pay state spelled out, so staff (and
  /// whoever supports them) can see which prerequisite is missing.
  Future<void> _ensureCardInputAvailable() async {
    final methods = await _sdk.paymentManager.getAvailableCardEntryMethods();
    if (methods.isNotEmpty) return;

    final parts = <String>[];
    if (Platform.isIOS) {
      final settings = _sdk.tapToPaySettings;
      parts.add('capable=${await settings.isDeviceCapable()}');
      parts.add('linked=${await settings.isAppleAccountLinked()}');
    }
    final readers = await _sdk.readerManager.getReaders();
    if (readers.isEmpty) parts.add('readers=none');
    for (final r in readers) {
      final st = r.statusInfo;
      final why = [st.unavailableReason?.name, st.unavailableReasonTitle, st.unavailableReasonDetail]
          .whereType<String>()
          .join(' / ');
      parts.add('${r.model.name}:${st.status.name}${why.isEmpty ? '' : ' ($why)'}');
      if (st.status != ReaderStatusInfoStatus.ready && (r.isConnectionRetryable ?? false)) {
        await _sdk.readerManager.retryConnection(r.id);
      }
    }
    throw SquarePaymentException('No card reader is ready. Tap to Pay status: ${parts.join(', ')}');
  }

  /// Prompts the buyer to tap their card and returns the real Square payment
  /// ID once the charge succeeds. Throws [SquarePaymentException] if the SDK
  /// reports anything other than success — callers should NOT record a local
  /// sale on failure, unlike a successful charge which must be recorded
  /// before any network call.
  Future<String> charge({required int amountCents}) async {
    await ensureAuthorized();
    await ensureTapToPayLinked();
    await _ensureCardInputAvailable();

    final paymentAttemptId = _uuid.v4();

    final Payment payment = await _sdk.paymentManager.startPayment(
      PaymentParameters(
        amountMoney: Money(amount: amountCents, currencyCode: CurrencyCode.usd),
        paymentAttemptId: paymentAttemptId,
        processingMode: ProcessingMode.autoDetect,
        allowCardSurcharge: false,
      ),
      const PromptParameters(
        additionalPaymentMethods: [],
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
