import 'room.dart';
import 'user.dart';

class BookingParticipant {
  final String id;
  final String userId;
  final User user;

  BookingParticipant({
    required this.id,
    required this.userId,
    required this.user,
  });

  factory BookingParticipant.fromJson(Map<String, dynamic> json) => BookingParticipant(
        id: json['id']?.toString() ?? '',
        userId: json['userId']?.toString() ?? '',
        user: User.fromJson(json['user'] as Map<String, dynamic>),
      );
}

class Booking {
  final String id;
  final String roomId;
  final String userId;
  final DateTime startTime;
  final DateTime endTime;
  final Room? room;
  final User? creator;  // Добавляем информацию о создателе
  final List<BookingParticipant> participants;
  final DateTime createdAt;

  Booking({
    required this.id,
    required this.roomId,
    required this.userId,
    required this.startTime,
    required this.endTime,
    this.room,
    this.creator,
    this.participants = const [],
    required this.createdAt,
  });

  factory Booking.fromJson(Map<String, dynamic> json) {
    print('Parsing booking: $json');
    
    return Booking(
      id: json['id']?.toString() ?? '',
      roomId: json['roomId']?.toString() ?? '',
      userId: json['userId']?.toString() ?? '',
      startTime: DateTime.parse(json['startTime'] as String),
      endTime: DateTime.parse(json['endTime'] as String),
      room: json['room'] != null ? Room.fromJson(json['room'] as Map<String, dynamic>) : null,
      creator: json['user'] != null ? User.fromJson(json['user'] as Map<String, dynamic>) : null,
      participants: json['participants'] != null
          ? (json['participants'] as List)
              .map((e) => BookingParticipant.fromJson(e as Map<String, dynamic>))
              .toList()
          : [],
      createdAt: json['createdAt'] != null 
          ? DateTime.parse(json['createdAt'] as String)
          : DateTime.now(),
    );
  }

  String get formattedDate {
    return '${startTime.day}.${startTime.month}.${startTime.year}';
  }

  String get formattedTime {
    return '${_formatTime(startTime)} - ${_formatTime(endTime)}';
  }

  String _formatTime(DateTime time) {
    return '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
  }
  
  // Проверка, является ли текущий пользователь создателем
  bool isCreator(String currentUserId) {
    return userId == currentUserId;
  }
}