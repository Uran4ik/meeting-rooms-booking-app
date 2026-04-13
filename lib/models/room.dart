class Room {
  final String id;
  final String name;
  final int capacity;
  final String? description;

  Room({required this.id, required this.name, required this.capacity, this.description});

  factory Room.fromJson(Map<String, dynamic> json) => Room(
        id: json['id'],
        name: json['name'],
        capacity: json['capacity'],
        description: json['description'],
      );
}