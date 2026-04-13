import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/api_client.dart';
import '../../core/providers.dart';
import '../../models/booking.dart';

final myBookingsProvider = FutureProvider<List<Booking>>((ref) async {
  final api = ref.read(apiClientProvider);
  final data = await api.get('/bookings/my');
  return (data as List)
      .map((e) => Booking.fromJson(e as Map<String, dynamic>))
      .toList();
});

class MyBookingsScreen extends ConsumerWidget {
  const MyBookingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bookingsAsync = ref.watch(myBookingsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Мои бронирования')),
      body: bookingsAsync.when(
        data: (bookings) => bookings.isEmpty
            ? const Center(child: Text('Пока нет броней'))
            : ListView.builder(
                itemCount: bookings.length,
                itemBuilder: (context, i) {
                  final b = bookings[i];
                  return ListTile(
                    title: Text(b.room?.name ?? 'Комната'),
                    subtitle: Text(
                      '${b.startTime.toString().substring(0, 16)} — ${b.endTime.toString().substring(0, 16)}',
                    ),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete, color: Colors.red),
                      onPressed: () async {
                        final api = ref.read(apiClientProvider);
                        await api.delete('/bookings/${b.id}');
                        ref.invalidate(myBookingsProvider);
                      },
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