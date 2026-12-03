/// Response of the WordPress `/mobile-auth` endpoint.
///
/// The Mobile Payments SDK authorizes with a Square OAuth *access token*
/// (limited scopes: PAYMENTS_WRITE, PAYMENTS_WRITE_IN_PERSON,
/// MERCHANT_PROFILE_READ) plus a location ID. The server keeps the refresh
/// token and hands out the current access token. Older servers returned a
/// Reader-SDK-style `authorization_code`, which the SDK rejects; it is only
/// read as a fallback.
class MobileAuth {
  final String accessToken;
  final String locationId;
  final DateTime expiresAt;

  MobileAuth({required this.accessToken, required this.locationId, required this.expiresAt});

  factory MobileAuth.fromJson(Map<String, dynamic> json) {
    return MobileAuth(
      accessToken: (json['access_token'] ?? json['authorization_code']) as String,
      locationId: json['location_id'] as String,
      expiresAt: DateTime.parse(json['expires_at'] as String),
    );
  }
}
