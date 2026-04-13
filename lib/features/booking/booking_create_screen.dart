import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:table_calendar/table_calendar.dart';
import 'package:intl/intl.dart';
import 'package:intl/date_symbol_data_local.dart';
import '../../core/api_client.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../models/room.dart';
import '../../models/user.dart';
import '../my_bookings/my_bookings_screen.dart';
import '../users/users_provider.dart';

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
  bool _isLoading = false;
  bool _isDateFormatInitialized = false;
  final Set<String> _selectedParticipants = {};

  @override
  void initState() {
    super.initState();
    _initializeDateFormatting();
    _selectedDay = DateTime(
      DateTime.now().year,
      DateTime.now().month,
      DateTime.now().day,
    );
  }

  Future<void> _initializeDateFormatting() async {
    try {
      await initializeDateFormatting('ru_RU', null);
    } catch (e) {
      // Если уже инициализировано, игнорируем ошибку
    }
    if (mounted) {
      setState(() {
        _isDateFormatInitialized = true;
      });
    }
  }

  DateTime? get startDateTime {
    if (_startTime == null) return null;
    return DateTime(
      _selectedDay.year,
      _selectedDay.month,
      _selectedDay.day,
      _startTime!.hour,
      _startTime!.minute,
    );
  }

  DateTime? get endDateTime {
    if (_endTime == null) return null;
    return DateTime(
      _selectedDay.year,
      _selectedDay.month,
      _selectedDay.day,
      _endTime!.hour,
      _endTime!.minute,
    );
  }

  bool get isValidTime {
    if (startDateTime == null || endDateTime == null) return false;
    return endDateTime!.isAfter(startDateTime!);
  }

  int get maxParticipants {
    return widget.room.capacity - 1;
  }

  Future<void> _selectStartTime() async {
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: _startTime ?? const TimeOfDay(hour: 9, minute: 0),
    );
    if (picked != null) {
      setState(() {
        _startTime = picked;
        if (_endTime != null) {
          final start = DateTime(
            _selectedDay.year,
            _selectedDay.month,
            _selectedDay.day,
            _startTime!.hour,
            _startTime!.minute,
          );
          final end = DateTime(
            _selectedDay.year,
            _selectedDay.month,
            _selectedDay.day,
            _endTime!.hour,
            _endTime!.minute,
          );
          if (end.isBefore(start) || end.isAtSameMomentAs(start)) {
            _endTime = null;
          }
        }
      });
    }
  }

  Future<void> _selectEndTime() async {
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: _endTime ?? TimeOfDay.fromDateTime(
        (startDateTime ?? DateTime.now()).add(const Duration(hours: 1))
      ),
    );
    if (picked != null) {
      setState(() => _endTime = picked);
    }
  }

  Future<void> _createBooking() async {
    if (!isValidTime) {
      _showMessage('Выберите корректное время', isError: true);
      return;
    }

    setState(() => _isLoading = true);
    try {
      final api = ref.read(apiClientProvider);
      await api.post('/bookings', {
        "roomId": widget.room.id,
        "startTime": startDateTime!.toIso8601String(),
        "endTime": endDateTime!.toIso8601String(),
        "participants": _selectedParticipants.toList(),
      });

      if (mounted) {
        _showMessage('✅ Бронирование успешно создано!');
        ref.invalidate(myBookingsProvider);
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        String errorMessage = e.toString();
        if (errorMessage.contains('занята')) {
          _showMessage('Комната уже занята в это время', isError: true);
        } else {
          _showMessage(errorMessage.replaceAll('Exception: ', ''), isError: true);
        }
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showMessage(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? AppTheme.accentRed : AppTheme.accentGreen,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  Future<void> _showParticipantsDialog() async {
    final usersAsync = ref.read(usersProvider);
    
    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            title: Row(
              children: [
                const Text('Выберите участников'),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryBlue.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '${_selectedParticipants.length}/$maxParticipants',
                    style: TextStyle(
                      color: AppTheme.primaryBlue,
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                    ),
                  ),
                ),
              ],
            ),
            content: SizedBox(
              width: double.maxFinite,
              height: 400,
              child: usersAsync.when(
                data: (users) {
                  final availableUsers = users.where((u) {
                    return true;
                  }).toList();

                  if (availableUsers.isEmpty) {
                    return const Center(
                      child: Text('Нет доступных пользователей'),
                    );
                  }

                  return ListView.builder(
                    itemCount: availableUsers.length,
                    itemBuilder: (context, index) {
                      final user = availableUsers[index];
                      final isSelected = _selectedParticipants.contains(user.id);
                      final canSelect = isSelected || _selectedParticipants.length < maxParticipants;
                      
                      return CheckboxListTile(
                        value: isSelected,
                        onChanged: canSelect
                            ? (value) {
                                setDialogState(() {
                                  if (value == true) {
                                    _selectedParticipants.add(user.id);
                                  } else {
                                    _selectedParticipants.remove(user.id);
                                  }
                                });
                                setState(() {});
                              }
                            : null,
                        title: Text(user.name.isNotEmpty ? user.name : 'Без имени'),
                        subtitle: Text(user.email),
                        secondary: CircleAvatar(
                          backgroundColor: AppTheme.primaryBlue.withOpacity(0.1),
                          child: Text(
                            user.name.isNotEmpty
                                ? user.name[0].toUpperCase()
                                : '?',
                            style: TextStyle(
                              color: AppTheme.primaryBlue,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      );
                    },
                  );
                },
                loading: () => const Center(
                  child: CircularProgressIndicator(),
                ),
                error: (error, _) => Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.error_outline,
                        color: AppTheme.accentRed,
                        size: 48,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Ошибка загрузки пользователей',
                        style: TextStyle(color: AppTheme.greyText),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        error.toString(),
                        style: TextStyle(fontSize: 12, color: AppTheme.greyText),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(
                  'Отмена',
                  style: TextStyle(color: AppTheme.greyText),
                ),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Готово'),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_isDateFormatInitialized) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          // ✅ ИСПРАВЛЕННЫЙ SliverAppBar
          SliverAppBar(
            pinned: true,
            expandedHeight: 180, // Уменьшил высоту
            collapsedHeight: 70,
            flexibleSpace: FlexibleSpaceBar(
              centerTitle: false,
              titlePadding: const EdgeInsets.only(left: 20, bottom: 16),
              title: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.room.name,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(
                        Icons.people_outline,
                        color: Colors.white70,
                        size: 16,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Вместимость: ${widget.room.capacity} чел.',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              background: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [AppTheme.primaryBlue, AppTheme.primaryBlue.withOpacity(0.7)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
              ),
            ),
          ),
          // Остальной код без изменений...
          SliverPadding(
            padding: const EdgeInsets.all(20),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                // Если есть описание комнаты, показываем его
                if (widget.room.description != null && widget.room.description!.isNotEmpty) ...[
                  Container(
                    padding: const EdgeInsets.all(16),
                    margin: const EdgeInsets.only(bottom: 20),
                    decoration: BoxDecoration(
                      color: AppTheme.primaryBlue.withOpacity(0.05),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: AppTheme.primaryBlue.withOpacity(0.2),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.info_outline,
                          color: AppTheme.primaryBlue,
                          size: 20,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            widget.room.description!,
                            style: TextStyle(
                              color: AppTheme.darkGrey,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.05),
                        blurRadius: 10,
                        offset: const Offset(0, 5),
                      ),
                    ],
                  ),
                  child: TableCalendar(
                    firstDay: DateTime.now(),
                    lastDay: DateTime.now().add(const Duration(days: 60)),
                    focusedDay: _selectedDay,
                    selectedDayPredicate: (day) => isSameDay(_selectedDay, day),
                    onDaySelected: (selectedDay, focusedDay) {
                      setState(() {
                        _selectedDay = selectedDay;
                        _startTime = null;
                        _endTime = null;
                      });
                    },
                    calendarStyle: CalendarStyle(
                      todayDecoration: BoxDecoration(
                        color: AppTheme.primaryBlue.withOpacity(0.3),
                        shape: BoxShape.circle,
                      ),
                      selectedDecoration: BoxDecoration(
                        color: AppTheme.primaryBlue,
                        shape: BoxShape.circle,
                      ),
                      weekendTextStyle: const TextStyle(color: AppTheme.accentRed),
                    ),
                    headerStyle: const HeaderStyle(
                      formatButtonVisible: false,
                      titleCentered: true,
                      titleTextStyle: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.darkGrey,
                      ),
                    ),
                    daysOfWeekStyle: const DaysOfWeekStyle(
                      weekdayStyle: TextStyle(
                        color: AppTheme.greyText,
                        fontWeight: FontWeight.w500,
                      ),
                      weekendStyle: TextStyle(
                        color: AppTheme.accentRed,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryBlue.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.calendar_today_rounded,
                        color: AppTheme.primaryBlue,
                        size: 20,
                      ),
                      const SizedBox(width: 12),
                      Text(
                        DateFormat('d MMMM yyyy', 'ru').format(_selectedDay),
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.darkGrey,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                const Text(
                  'Время бронирования',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.darkGrey,
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: _TimeButton(
                        label: 'Начало',
                        time: _startTime,
                        onPressed: _selectStartTime,
                        icon: Icons.play_circle_outline,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: _TimeButton(
                        label: 'Конец',
                        time: _endTime,
                        onPressed: _selectEndTime,
                        icon: Icons.stop_circle_outlined,
                        enabled: _startTime != null,
                      ),
                    ),
                  ],
                ),
                if (startDateTime != null && endDateTime != null) ...[
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: isValidTime 
                          ? AppTheme.accentGreen.withOpacity(0.1)
                          : AppTheme.accentRed.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: isValidTime 
                            ? AppTheme.accentGreen.withOpacity(0.3)
                            : AppTheme.accentRed.withOpacity(0.3),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          isValidTime ? Icons.check_circle : Icons.warning,
                          color: isValidTime ? AppTheme.accentGreen : AppTheme.accentRed,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            isValidTime
                                ? 'Длительность: ${endDateTime!.difference(startDateTime!).inMinutes} минут'
                                : 'Время окончания должно быть позже начала',
                            style: TextStyle(
                              color: isValidTime ? AppTheme.accentGreen : AppTheme.accentRed,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                
                const SizedBox(height: 24),
                const Text(
                  'Участники',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.darkGrey,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Максимум участников: ${widget.room.capacity} (включая вас)',
                  style: TextStyle(
                    fontSize: 14,
                    color: AppTheme.greyText,
                  ),
                ),
                const SizedBox(height: 16),
                
                OutlinedButton.icon(
                  onPressed: _showParticipantsDialog,
                  icon: const Icon(Icons.person_add_alt_1),
                  label: Text(
                    _selectedParticipants.isEmpty 
                        ? 'Добавить участников'
                        : 'Выбрано участников: ${_selectedParticipants.length}',
                  ),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                ),
                
                if (_selectedParticipants.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppTheme.primaryBlue.withOpacity(0.05),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: _SelectedParticipantsPreview(
                      participantIds: _selectedParticipants.toList(),
                      onRemove: (userId) {
                        setState(() {
                          _selectedParticipants.remove(userId);
                        });
                      },
                    ),
                  ),
                ],

                const SizedBox(height: 32),
                SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: ElevatedButton(
                    onPressed: _isLoading || !isValidTime ? null : _createBooking,
                    child: _isLoading
                        ? const SizedBox(
                            height: 24,
                            width: 24,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2,
                            ),
                          )
                        : const Text(
                            'Забронировать',
                            style: TextStyle(fontSize: 18),
                          ),
                  ),
                ),
                const SizedBox(height: 20),
              ]),
            ),
          ),
        ],
      ),
    );
  }
}

class _SelectedParticipantsPreview extends ConsumerWidget {
  final List<String> participantIds;
  final Function(String) onRemove;

  const _SelectedParticipantsPreview({
    required this.participantIds,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final usersAsync = ref.watch(usersProvider);

    return usersAsync.when(
      data: (users) {
        final selectedUsers = users.where((u) => participantIds.contains(u.id)).toList();
        
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: selectedUsers.map((user) {
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: AppTheme.primaryBlue.withOpacity(0.1),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircleAvatar(
                    radius: 12,
                    backgroundColor: AppTheme.primaryBlue,
                    child: Text(
                      user.name.isNotEmpty
                          ? user.name[0].toUpperCase()
                          : '?',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    user.name.isNotEmpty ? user.name : user.email,
                    style: TextStyle(
                      color: AppTheme.primaryBlue,
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(width: 4),
                  InkWell(
                    onTap: () => onRemove(user.id),
                    borderRadius: BorderRadius.circular(12),
                    child: Icon(
                      Icons.close,
                      size: 16,
                      color: AppTheme.accentRed,
                    ),
                  ),
                ],
              ),
            );
          }).toList(),
        );
      },
      loading: () => const Center(
        child: CircularProgressIndicator(),
      ),
      error: (error, _) => Text(
        'Ошибка загрузки',
        style: TextStyle(color: AppTheme.accentRed),
      ),
    );
  }
}

class _TimeButton extends StatelessWidget {
  final String label;
  final TimeOfDay? time;
  final VoidCallback onPressed;
  final IconData icon;
  final bool enabled;

  const _TimeButton({
    required this.label,
    required this.time,
    required this.onPressed,
    required this.icon,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: enabled ? onPressed : null,
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(vertical: 16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
      ),
      child: Column(
        children: [
          Icon(
            icon,
            color: time != null && enabled 
                ? AppTheme.primaryBlue 
                : AppTheme.greyText,
          ),
          const SizedBox(height: 8),
          Text(
            label,
            style: const TextStyle(
              fontSize: 14,
              color: AppTheme.greyText,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            time != null && enabled
                ? '${time!.hour.toString().padLeft(2, '0')}:${time!.minute.toString().padLeft(2, '0')}'
                : 'Выбрать',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: time != null && enabled 
                  ? AppTheme.darkGrey 
                  : AppTheme.greyText,
            ),
          ),
        ],
      ),
    );
  }
}