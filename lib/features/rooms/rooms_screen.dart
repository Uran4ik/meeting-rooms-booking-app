import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:meeting_rooms_app/features/booking/booking_create_screen.dart';
import '../../core/providers.dart';
import '../../core/api_client.dart';
// import '../../booking/booking_create_screen.dart';
import '../../models/room.dart';

final roomsProvider = FutureProvider<List<Room>>((ref) async {
  final api = ref.read(apiClientProvider);
  final data = await api.get('/rooms');           // data может быть List
  return (data as List)
      .map((e) => Room.fromJson(e as Map<String, dynamic>))
      .toList();
});

class RoomsScreen extends ConsumerWidget {
  const RoomsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final roomsAsync = ref.watch(roomsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Переговорные комнаты')),
      body: roomsAsync.when(
        data: (rooms) => ListView.builder(
          itemCount: rooms.length,
          itemBuilder: (context, i) {
            final room = rooms[i];
            return ListTile(
              title: Text(room.name),
              subtitle: Text('${room.capacity} человек • ${room.description ?? ''}'),
              trailing: const Icon(Icons.arrow_forward_ios),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => BookingCreateScreen(room: room)),
              ),
            );
          },
        ),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Ошибка: $e')),
      ),
    );
  }
}