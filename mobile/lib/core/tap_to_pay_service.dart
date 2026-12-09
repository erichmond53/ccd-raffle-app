import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:square_mobile_payments_sdk/square_mobile_payments_sdk.dart';

import 'api_client.dart';
import 'staff_session.dart';

/// Where Tap to Pay on iPhone stands on this phone. Drives the readiness
/// indicator (Apple requirement 3.9.1) and the "initializing" state at
/// checkout (5.7).
enum TapToPayStatus {
  /// Not checked yet, or the app isn't signed in with a staff PIN.
  unknown,

  /// Android, or an iPhone that can't do Tap to Pay (older than XS).
  unsupported,

  /// The merchant's Tap to Pay on iPhone terms haven't been accepted for
  /// this phone yet.
  notEnabled,

  /// Terms accepted; the phone is still being configured / connecting.
  preparing,

  /// Ready to take a payment.
  ready,

  /// Something failed; see [TapToPayService.errorMessage].
  error,
}

/// One place that owns Tap to Pay on iPhone state for the whole app:
/// - warms up the reader when the app opens or returns to the foreground
///   (Apple requirements 1.5 / 5.6),
/// - reads "enabled" from Apple via Square every time instead of caching
///   it (1.6),
/// - runs the enable flow (Apple's own terms screen) and then shows Apple's
///   merchant education (4.1 / 4.2),
/// - exposes a readiness status for the progress indicator (3.9.1 / 5.7).
class TapToPayService extends ChangeNotifier with WidgetsBindingObserver {
  TapToPayService._();
  static final TapToPayService instance = TapToPayService._();

  static const _channel = MethodChannel('ccd_raffle/tap_to_pay');

  final SquareMobilePaymentsSdk _sdk = SquareMobilePaymentsSdk();
  final ApiClient _api = ApiClient();

  TapToPayStatus _status = TapToPayStatus.unknown;
  String? _errorMessage;
  Timer? _poll;
  bool _started = false;
  Future<void>? _refreshing;

  TapToPayStatus get status => _status;
  String? get errorMessage => _errorMessage;
  bool get isIOS => Platform.isIOS;

  /// Call once at startup. Also re-checks whenever the app comes back to
  /// the foreground.
  void start() {
    if (_started) return;
    _started = true;
    WidgetsBinding.instance.addObserver(this);
    StaffSession.instance.addListener(refresh);
    refresh();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) refresh();
  }

  void _set(TapToPayStatus s, [String? error]) {
    if (_status == s && _errorMessage == error) return;
    _status = s;
    _errorMessage = error;
    notifyListeners();
  }

  /// Authorizes with Square if needed. Fetches a limited-scope token from our
  /// server (requires the staff PIN). The SDK stays authorized across launches.
  Future<void> ensureAuthorized() async {
    final state = await _sdk.authManager.getAuthorizationState();
    if (state == AuthorizationState.authorized) return;
    final auth = await _api.getMobileAuth();
    await _sdk.authManager.authorize(auth.accessToken, auth.locationId);
  }

  /// Re-reads the real state from Square/Apple and warms up the reader.
  /// Safe to call often; concurrent calls share one run.
  Future<void> refresh() => _refreshing ??= _refresh().whenComplete(() => _refreshing = null);

  Future<void> _refresh() async {
    if (!StaffSession.instance.hasPin) {
      _set(TapToPayStatus.unknown);
      return;
    }
    try {
      await ensureAuthorized();
      if (!Platform.isIOS) {
        _set(TapToPayStatus.unsupported);
        return;
      }
      final settings = _sdk.tapToPaySettings;
      if (!await settings.isDeviceCapable()) {
        _set(TapToPayStatus.unsupported);
        return;
      }
      if (!await settings.isAppleAccountLinked()) {
        _set(TapToPayStatus.notEnabled);
        return;
      }
      await _updateReaderStatus();
    } catch (e) {
      _set(TapToPayStatus.error, describeError(e));
    }
  }

  /// Square authorizes and prepares the embedded Tap to Pay reader in the
  /// background once the account is linked; watch it until it's ready.
  Future<void> _updateReaderStatus() async {
    final readers = await _sdk.readerManager.getReaders();
    final ttp = readers.where((r) => r.connectionType == ReaderConnectionType.embedded).toList();
    final ready = ttp.any((r) => r.statusInfo.status == ReaderStatusInfoStatus.ready);
    if (ready) {
      _stopPolling();
      _set(TapToPayStatus.ready);
      return;
    }
    for (final r in ttp) {
      if (r.statusInfo.status == ReaderStatusInfoStatus.readerUnavailable &&
          r.statusInfo.unavailableReason == ReaderStatusInfoUnavailableReason.tapToPayIsNotLinked) {
        _stopPolling();
        _set(TapToPayStatus.notEnabled);
        return;
      }
      if ((r.isConnectionRetryable ?? false) &&
          r.statusInfo.status == ReaderStatusInfoStatus.readerUnavailable) {
        await _sdk.readerManager.retryConnection(r.id);
      }
    }
    _set(TapToPayStatus.preparing);
    _poll ??= Timer.periodic(const Duration(seconds: 1), (_) async {
      try {
        await _updateReaderStatus();
      } catch (e) {
        _stopPolling();
        _set(TapToPayStatus.error, describeError(e));
      }
    });
  }

  void _stopPolling() {
    _poll?.cancel();
    _poll = null;
  }

  /// Shows Apple's Tap to Pay on iPhone terms (via Square). When they're
  /// accepted, shows Apple's merchant education straight away (requirement
  /// 4.2). Returns true if Tap to Pay is now enabled.
  Future<bool> enable() async {
    if (!Platform.isIOS) return false;
    try {
      await ensureAuthorized();
      final settings = _sdk.tapToPaySettings;
      if (!await settings.isAppleAccountLinked()) {
        await settings.linkAppleAccount();
        if (!await settings.isAppleAccountLinked()) {
          await refresh();
          return false;
        }
        await showEducation();
      }
      await refresh();
      return true;
    } on TapToPayError catch (e) {
      if (e.code == TapToPayErrorCode.alreadyLinked) {
        await refresh();
        return true;
      }
      if (e.code == TapToPayErrorCode.linkingCanceled) {
        await refresh();
        return false;
      }
      _set(TapToPayStatus.error, describeError(e));
      return false;
    } catch (e) {
      _set(TapToPayStatus.error, describeError(e));
      return false;
    }
  }

  /// Apple's own "how to use Tap to Pay on iPhone" content
  /// (ProximityReaderDiscovery, iOS 18+). Returns false if unavailable.
  Future<bool> showEducation() async {
    if (!Platform.isIOS) return false;
    try {
      return await _channel.invokeMethod<bool>('showHowToTap') ?? false;
    } on PlatformException {
      return false;
    }
  }

  /// Waits (up to [timeout]) for the reader to be ready; used at checkout so
  /// staff see an "initializing" state instead of an error (requirement 5.7).
  Future<bool> waitUntilReady({Duration timeout = const Duration(seconds: 60)}) async {
    await refresh();
    if (_status == TapToPayStatus.ready) return true;
    if (_status != TapToPayStatus.preparing) return false;
    final done = Completer<bool>();
    void listener() {
      if (done.isCompleted) return;
      if (_status == TapToPayStatus.ready) done.complete(true);
      if (_status != TapToPayStatus.preparing) done.complete(false);
    }

    addListener(listener);
    try {
      return await done.future.timeout(timeout, onTimeout: () => false);
    } finally {
      removeListener(listener);
    }
  }

  /// Plain-language message for anything the Tap to Pay flow can throw.
  static String describeError(Object e) {
    if (e is TapToPayError) {
      switch (e.code) {
        case TapToPayErrorCode.unsupportedOSVersion:
          return 'Tap to Pay on iPhone needs a newer version of iOS. Update this iPhone in Settings > General > Software Update, then try again.';
        case TapToPayErrorCode.unsupportedDeviceModel:
          return 'This iPhone can\'t use Tap to Pay on iPhone. It needs an iPhone XS or later.';
        case TapToPayErrorCode.passcodeDisabled:
          return 'Tap to Pay on iPhone needs a passcode on this iPhone. Set one in Settings > Face ID & Passcode, then try again.';
        case TapToPayErrorCode.notAuthorized:
        case TapToPayErrorCode.banned:
          return 'This account isn\'t allowed to turn on Tap to Pay on iPhone. Ask the event organizer (the account administrator) to enable it.';
        case TapToPayErrorCode.noNetwork:
        case TapToPayErrorCode.networkError:
          return 'No internet connection. Connect to Wi-Fi or cellular and try again.';
        default:
          return 'Tap to Pay on iPhone couldn\'t be turned on (${e.message}). Try again, or ask the event organizer.';
      }
    }
    if (e is AuthorizeError) return 'Could not sign in to Square: ${e.message}';
    return e.toString();
  }
}
