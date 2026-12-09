import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/json.dart';
import '../models/models.dart';
import '../net/api_client.dart';

/// The API client; each app overrides this in `main()` after creating it.
final apiClientProvider = Provider<ApiClient>(
  (ref) => throw UnimplementedError('apiClientProvider must be overridden'),
);

/// Typed calls to the API, one group per area. Each method maps to one endpoint in API_DOCUMENTATION.md.
class Repos {
  const Repos(this._api);

  final ApiClient _api;

  // Auth
  Future<Me> login(String loginId, String password) => _api.post(
    'auth/login',
    body: {'loginId': loginId.trim(), 'password': password, 'rememberMe': true},
    parse: (json) => Me.fromJson(asJson(json)),
  );

  Future<Me> me() => _api.get('auth/me', parse: (json) => Me.fromJson(asJson(json)));

  /// The signed-in person's profile: activity this month and all time, latest trips.
  Future<Profile> myProfile() => _api.get('auth/me/profile', parse: (json) => Profile.fromJson(asJson(json)));

  /// The signed-in person's own photo, from their profile in either app (D-068).
  Future<Me> uploadMyPhoto(List<int> jpegBytes) => _api.upload(
    'auth/me/photo',
    bytes: jpegBytes,
    fileName: 'me.jpg',
    mimeType: 'image/jpeg',
    parse: (json) => Me.fromJson(asJson(json)),
  );

  Future<Me> removeMyPhoto() => _api.delete('auth/me/photo', parse: (json) => Me.fromJson(asJson(json)));

  Future<void> logout() => _api.postNoContent('auth/logout');

  Future<void> changePassword(String currentPassword, String newPassword) => _api.postNoContent(
    'auth/change-password',
    body: {'currentPassword': currentPassword, 'newPassword': newPassword},
  );

  // Scan, start and end (D-073; guards only)
  /// The scanned vehicle and whether it goes Out or comes In (G-02, G-04).
  Future<VehicleLookup> lookupVehicle({String? qr, String? registration}) => _api.get(
    'vehicles/lookup',
    query: {'qr': qr, 'registration': registration},
    parse: (json) => VehicleLookup.fromJson(asJson(json)),
  );

  /// Sends the vehicle out from the guard's lot (G-03).
  Future<TripDetail> startTrip({String? vehicleQrToken, String? vehicleRegistration, required String signaturePngBase64}) =>
      _api.post(
        'trips',
        body: {
          'vehicleQrToken': ?vehicleQrToken,
          'vehicleRegistration': ?vehicleRegistration,
          'signaturePngBase64': signaturePngBase64,
        },
        parse: (json) => TripDetail.fromJson(asJson(json)),
      );

  /// Brings the vehicle in to the guard's lot (G-04); any guard can end any trip.
  Future<TripDetail> endTrip(int tripId) =>
      _api.post('trips/$tripId/end', parse: (json) => TripDetail.fromJson(asJson(json)));

  /// G-05: open trips the guard started and those that ended today.
  Future<GuardTrips> myTrips() => _api.get('trips/mine', parse: (json) => GuardTrips.fromJson(asJson(json)));

  Future<TripDetail> trip(int id) => _api.get('trips/$id', parse: (json) => TripDetail.fromJson(asJson(json)));

  // Lots
  Future<List<Lot>> lots() => _api.get('lots', parse: (json) => asList(json, Lot.fromJson));

  /// Vehicles parked at the lot now (D-077). Guards: their own lot only.
  Future<List<LotVehicle>> lotVehicles(int lotId) =>
      _api.get('lots/$lotId/vehicles', parse: (json) => asList(json, LotVehicle.fromJson));

  // Notifications
  Future<NotificationPage> notifications({int page = 1, bool unreadOnly = false}) => _api.get(
    'notifications',
    query: {'page': page, 'pageSize': 50, 'unreadOnly': unreadOnly ? true : null},
    parse: (json) => NotificationPage.fromJson(asJson(json)),
  );

  Future<void> markNotificationRead(int id) => _api.postNoContent('notifications/$id/read');

  Future<void> markAllNotificationsRead() => _api.postNoContent('notifications/read-all');

  // Push notifications (D-061): this phone's Firebase token for the signed-in person.
  Future<void> registerPushToken(String token) => _api.putNoContent('devices/push-token', body: {'token': token});

  Future<void> removePushToken(String token) => _api.deleteNoContent('devices/push-token', body: {'token': token});
}

final reposProvider = Provider<Repos>((ref) => Repos(ref.watch(apiClientProvider)));

/// The signed-in person's profile (both apps' Profile screen); pull to refresh reloads it.
final myProfileProvider = FutureProvider.autoDispose<Profile>((ref) => ref.watch(reposProvider).myProfile());
