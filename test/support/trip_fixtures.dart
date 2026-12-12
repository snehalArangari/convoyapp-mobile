import 'package:convoyapp/domain/entities/trip.dart';

Map<String, Object?> memberJson({String userId = 'u-1', String role = 'OWNER', String name = 'Aarav'}) => {
      'userId': userId,
      'name': name,
      'vehicleType': 'BIKE',
      'vehicleLabel': 'Himalayan',
      'avatarColor': '#1E88E5',
      'role': role,
      'joinedAt': '2026-12-05T08:00:00Z',
      'leftAt': null,
    };

Map<String, Object?> tripJson({
  String id = 't-1',
  String status = 'ACTIVE',
  String ownerId = 'u-1',
  List<Map<String, Object?>>? members,
  bool withDestination = true,
}) =>
    {
      'id': id,
      'name': 'Sunday ride',
      'code': 'K7MX2Q',
      'status': status,
      'ownerId': ownerId,
      'destinationName': withDestination ? 'Lonavala' : null,
      'destinationLat': withDestination ? 18.7546 : null,
      'destinationLng': withDestination ? 73.4062 : null,
      'createdAt': '2026-12-05T08:00:00Z',
      'endedAt': status == 'ENDED' ? '2026-12-05T11:30:00Z' : null,
      'memberCount': (members ?? [memberJson()]).length,
      'members': members ?? [memberJson()],
    };

Map<String, Object?> summaryJson(int i) => {
      'id': 'h-$i',
      'name': 'Ride $i',
      'status': 'ENDED',
      'ownerId': 'u-1',
      'destinationName': null,
      'createdAt': '2026-11-0${(i % 9) + 1}T08:00:00Z',
      'endedAt': '2026-11-0${(i % 9) + 1}T10:00:00Z',
    };

Trip trip({String id = 't-1', String ownerId = 'u-1'}) => Trip.fromJson(tripJson(id: id, ownerId: ownerId));
