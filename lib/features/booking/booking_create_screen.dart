import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:table_calendar/table_calendar.dart';
import '../../core/api_client.dart';
import '../../core/providers.dart';
import '../../models/room.dart';

class BookingCreateScreen extends ConsumerStatefulWidget {
  final Room room;
  const BookingCreateScreen({super.key, required this.room});

  @override
  ConsumerState<BookingCreateScreen> createState() => _BookingCreateScreenState();
}

class _BookingCreateScreenState extends ConsumerState<BookingCreateScreen> {
  DateTime _selectedDay = DateTime.now();
  TimeOfDay? _startTime;
  TimeOfDay? _endTime;

  Future<void> _pickTime(bool isStart) async {
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: isStart ? const TimeOfDay(hour: 10, minute: 0) : const TimeOfDay(hour: 11, minute: 0),
    );
    if (picked != null) {
      setState(() {
        if (isStart) _startTime = picked;
        else _endTime = picked;
      });
    }
  }

  Future<void> _createBooking() async {
    if (_startTime == null || _endTime == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Выберите время')));
      return;
    }

    final start = DateTime(_selectedDay.year, _selectedDay.month, _selectedDay.day, _startTime!.hour, _startTime!.minute);
    final end = DateTime(_selectedDay.year, _selectedDay.month, _selectedDay.day, _endTime!.hour, _endTime!.minute);

    try {
      final api = ref.read(apiClientProvider);
      await api.post('/bookings', {
        "roomId": widget.room.id,
        "startTime": start.toIso8601String(),
        "endTime": end.toIso8601String(),
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('✅ Бронь успешно создана!')));
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Бронирование ${widget.room.name}')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            TableCalendar(
              firstDay: DateTime.now(),
              lastDay: DateTime.now().add(const Duration(days: 30)),
              focusedDay: _selectedDay,
              selectedDayPredicate: (day) => isSameDay(_selectedDay, day),
              onDaySelected: (selectedDay, focusedDay) {
                setState(() => _selectedDay = selectedDay);
              },
              calendarStyle: const CalendarStyle(
                todayDecoration: BoxDecoration(color: Color(0xFF9FCAF0), shape: BoxShape.circle),
                selectedDecoration: BoxDecoration(color: Color(0xFF232323), shape: BoxShape.circle),
              ),
            ),
            const SizedBox(height: 30),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton(
                    onPressed: () => _pickTime(true),
                    child: Text(_startTime == null ? 'Начало' : 'Начало: ${_startTime!.format(context)}'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () => _pickTime(false),
                    child: Text(_endTime == null ? 'Конец' : 'Конец: ${_endTime!.format(context)}'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 40),
            SizedBox(
              width: double.infinity,
              height: 56,
              child: ElevatedButton(
                onPressed: _createBooking,
                child: const Text('Забронировать', style: TextStyle(fontSize: 18)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}