// lib/data/models/trip_item.dart

enum TripType { go, back }

class TripItem {
  final TripType type;
  final String title;
  final String destination;
  final String time;       // startTimeLabel — للعرض والحساب معاً
  final DateTime? startAt;
  final int passengers;
  bool isExpanded;
  final String tripId;
  final String tripStatus;

  TripItem({
    required this.type,
    required this.title,
    required this.destination,
    required this.time,
    this.startAt,
    required this.passengers,
    this.isExpanded  = true,
    this.tripId      = '',
    this.tripStatus  = 'PENDING',
  });
}
