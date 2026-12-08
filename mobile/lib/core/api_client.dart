import 'dart:convert';
import 'package:http/http.dart' as http;
import 'api_config.dart';
import 'models/mobile_auth.dart';
import 'models/raffle_event.dart';
import 'models/sale_response.dart';
import 'staff_session.dart';

class ApiClient {
  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        'X-CCD-Raffle-App-Key': ApiConfig.apiKey,
        'X-CCD-Staff-PIN': StaffSession.instance.pin ?? '',
      };

  /// Upcoming, raffle-enabled, still-sellable events. Always fetch fresh —
  /// never cache across app sessions (an event can stop being sellable at
  /// any moment: raffle disabled, event ended, or a winner picked).
  Future<List<RaffleEvent>> getEvents() async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/events');
    final res = await http.get(uri, headers: _headers);

    if (res.statusCode != 200) {
      throw _exceptionFor(res);
    }

    final list = jsonDecode(res.body) as List;
    return list.map((e) => RaffleEvent.fromJson(e as Map<String, dynamic>)).toList();
  }

  /// Records one completed sale (Square charge or cash). Safe to call twice
  /// with the same [squarePaymentId] — the server returns the identical
  /// result both times rather than creating a duplicate order. For cash
  /// sales, [squarePaymentId] is actually a client-generated `CASH-<uuid>`
  /// (see payment_screen.dart) since there's no real Square charge to key on.
  Future<SaleResponse> postSale({
    required int eventId,
    String saleType = 'raffle',
    required int quantity,
    required String buyerFirstName,
    required String buyerLastName,
    required String buyerPhone,
    required String buyerEmail,
    required String squarePaymentId,
    required int amountChargedCents,
    String paymentMethod = 'card',
  }) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/sales');
    final res = await http.post(
      uri,
      headers: _headers,
      body: jsonEncode({
        'event_id': eventId,
        'sale_type': saleType,
        'quantity': quantity,
        'buyer_first_name': buyerFirstName,
        'buyer_last_name': buyerLastName,
        'buyer_phone': buyerPhone,
        'buyer_email': buyerEmail,
        'square_payment_id': squarePaymentId,
        'amount_charged_cents': amountChargedCents,
        'payment_method': paymentMethod,
        'device_id': StaffSession.instance.deviceId,
      }),
    );

    if (res.statusCode != 200) {
      throw _exceptionFor(res);
    }

    return SaleResponse.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
  }

  /// A limited-scope Square OAuth access token (payments only) plus the
  /// location ID. The server holds the refresh token and the app secret;
  /// the app never sees the account's full personal access token.
  /// See docs/api-contract.md and the WordPress /mobile-auth endpoint.
  Future<MobileAuth> getMobileAuth() async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/mobile-auth');
    final res = await http.get(uri, headers: _headers);

    if (res.statusCode != 200) {
      throw _exceptionFor(res);
    }

    return MobileAuth.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
  }

  ApiException _exceptionFor(http.Response res) {
    String code = 'unknown_error';
    String message = res.body;
    try {
      final body = jsonDecode(res.body) as Map<String, dynamic>;
      code = (body['code'] as String?) ?? code;
      message = (body['message'] as String?) ?? message;
    } catch (_) {
      // Non-JSON error body (e.g. a raw 502 from the server) — treat as transient below.
    }

    // The server rejected the staff PIN (changed, or never set on this phone):
    // forget it so the app asks again.
    if (code == 'invalid_staff_pin') {
      StaffSession.instance.clearPin();
      message = 'Staff PIN not accepted. Go back to the home screen and enter the current PIN.';
    }

    return ApiException(
      statusCode: res.statusCode,
      code: code,
      message: message,
      isTransient: res.statusCode >= 500,
    );
  }
}
