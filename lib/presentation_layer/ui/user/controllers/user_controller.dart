import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

enum UserNavigationEvent { none, navigateToHome, navigateToJoinCompany }

class BookedTrip {
  final String id;           // bookingId
  final String tripId;       // tripId في Firestore
  final String passengerId;  // userId / passengerId
  final String title;
  final String university;
  final String time;
  final LatLng departureLatLng;
  final String departureAddress;
  final LatLng arrivalLatLng;
  final String arrivalAddress;

  BookedTrip({
    required this.id,
    required this.tripId,
    required this.passengerId,
    required this.title,
    required this.university,
    required this.time,
    required this.departureLatLng,
    required this.departureAddress,
    required this.arrivalLatLng,
    required this.arrivalAddress,
  });
}

class UserController with ChangeNotifier {
  static final UserController _instance = UserController._internal();
  factory UserController() => _instance;
  UserController._internal();

  // ── Navigation ──────────────────────────────────────────────────────
  UserNavigationEvent _navigationEvent = UserNavigationEvent.none;
  UserNavigationEvent get navigationEvent => _navigationEvent;

  void consumeNavigationEvent() {
    _navigationEvent = UserNavigationEvent.none;
  }

  // ── Company membership ───────────────────────────────────────────────
  bool _hasJoinedCompany = false;
  bool get hasJoinedCompany => _hasJoinedCompany;

  String? _joinedCompanyName;
  String? get joinedCompanyName => _joinedCompanyName;

  void joinCompany(String companyName) {
    _hasJoinedCompany = true;
    _joinedCompanyName = companyName;
    _navigationEvent = UserNavigationEvent.navigateToHome;
    notifyListeners();
  }

  // ── Booking ──────────────────────────────────────────────────────────
  bool _isBookingLoading = false;
  bool get isBookingLoading => _isBookingLoading;

  final List<BookedTrip> _activeTrips = [];
  List<BookedTrip> get activeTrips => List.unmodifiable(_activeTrips);

  Future<bool> bookTrip({
    required String title,
    required String university,
    required String time,
    required LatLng departureLatLng,
    required String departureAddress,
    required LatLng arrivalLatLng,
    required String arrivalAddress,
    // [Production Cleanup]
    // Removed hardcoded demo defaults ('trip_demo_1', 'booking_demo_1', 'UID_F').
    // Auto-generated unique IDs are used as temporary placeholders until
    // Firestore booking integration replaces this entire local flow.
    String? tripId,
    String? bookingId,
    String? passengerId,
  }) async {
    final resolvedTripId = tripId ?? 'trip_${DateTime.now().millisecondsSinceEpoch}';
    final resolvedBookingId = bookingId ?? 'booking_${DateTime.now().millisecondsSinceEpoch}';
    final resolvedPassengerId = passengerId ?? '';

    if (!_hasJoinedCompany) {
      _navigationEvent = UserNavigationEvent.navigateToJoinCompany;
      notifyListeners();
      return false;
    }

    _isBookingLoading = true;
    notifyListeners();

    // [Integration Note]
    // TODO: Replace this local booking logic with a real Firestore write.
    // The delay below simulates processing time until the API is connected.
    await Future.delayed(const Duration(milliseconds: 500));

    _activeTrips.add(
      BookedTrip(
        id: resolvedBookingId,
        tripId: resolvedTripId,
        passengerId: resolvedPassengerId,
        title: title,
        university: university,
        time: time,
        departureLatLng: departureLatLng,
        departureAddress: departureAddress,
        arrivalLatLng: arrivalLatLng,
        arrivalAddress: arrivalAddress,
      ),
    );

    _isBookingLoading = false;
    _navigationEvent = UserNavigationEvent.navigateToHome;
    notifyListeners();

    return true;
  }

  Future<void> cancelTrip(BookedTrip trip) async {
    _activeTrips.remove(trip);
    notifyListeners();
  }
}