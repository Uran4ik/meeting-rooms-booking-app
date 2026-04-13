import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:intl/date_symbol_data_local.dart';
import '../../core/api_client.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../models/booking.dart';

final myBookingsProvider = FutureProvider<List<Booking>>((ref) async {
  final api = ref.read(apiClientProvider);
  final data = await api.get('/bookings/my');
  
  print('Raw API response: $data');
  
  if (data is List) {
    final bookings = data
        .map((e) => Booking.fromJson(e as Map<String, dynamic>))
        .toList();
    
    print('Parsed bookings count: ${bookings.length}');
    return bookings;
  } else {
    print('Unexpected data format: ${data.runtimeType}');
    return [];
  }
});

class MyBookingsScreen extends ConsumerStatefulWidget {
  const MyBookingsScreen({super.key});

  @override
  ConsumerState<MyBookingsScreen> createState() => _MyBookingsScreenState();
}

class _MyBookingsScreenState extends ConsumerState<MyBookingsScreen> {
  bool _isCancelling = false;
  bool _isInitialized = false;
  String? _currentUserId;

  @override
  void initState() {
    super.initState();
    _initializeDateFormatting();
    _loadCurrentUserId();  // Добавьте вызов

    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.invalidate(myBookingsProvider);
    });
  }

  Future<void> _loadCurrentUserId() async {
    final api = ref.read(apiClientProvider);
    try {
      final userData = await api.get('/auth/me');
      setState(() {
        _currentUserId = userData['id'];
      });
    } catch (e) {
      print('Error loading user id: $e');
    }
  }

  Future<void> _initializeDateFormatting() async {
    try {
      await initializeDateFormatting('ru_RU', null);
    } catch (e) {
      // Уже инициализировано
    }
    if (mounted) {
      setState(() {
        _isInitialized = true;
      });
    }
  }

  Future<void> _cancelBooking(String bookingId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        title: const Text('Отмена бронирования'),
        content: const Text('Вы уверены, что хотите отменить это бронирование?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(
              'Нет',
              style: TextStyle(color: AppTheme.greyText),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.accentRed,
            ),
            child: const Text('Да, отменить'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() => _isCancelling = true);
    try {
      final api = ref.read(apiClientProvider);
      await api.delete('/bookings/$bookingId');
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Бронирование отменено'),
            backgroundColor: AppTheme.accentGreen,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        );
        ref.invalidate(myBookingsProvider);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Ошибка: ${e.toString()}'),
            backgroundColor: AppTheme.accentRed,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isCancelling = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_isInitialized) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    final bookingsAsync = ref.watch(myBookingsProvider);

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            floating: true,
            expandedHeight: 120,
            flexibleSpace: FlexibleSpaceBar(
              title: const Text('Мои бронирования'),
              titlePadding: const EdgeInsets.only(left: 20, bottom: 16),
              background: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [AppTheme.primaryBlue, AppTheme.primaryBlue.withOpacity(0.8)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
              ),
            ),
          ),
          bookingsAsync.when(
            data: (bookings) {
              print('Building UI with ${bookings.length} bookings');
              
              if (bookings.isEmpty) {
                return SliverFillRemaining(
                  child: Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.calendar_today_outlined,
                          size: 80,
                          color: AppTheme.greyText.withOpacity(0.5),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'У вас пока нет бронирований',
                          style: TextStyle(
                            fontSize: 18,
                            color: AppTheme.greyText,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Выберите комнату чтобы забронировать',
                          style: TextStyle(
                            fontSize: 14,
                            color: AppTheme.greyText,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }

              // Сортируем бронирования по дате (новые сначала)
              final sortedBookings = List<Booking>.from(bookings)
                ..sort((a, b) => b.startTime.compareTo(a.startTime));

              // Группируем по дате
              final groupedBookings = <String, List<Booking>>{};
              for (var booking in sortedBookings) {
                final dateKey = DateFormat('yyyy-MM-dd').format(booking.startTime);
                groupedBookings.putIfAbsent(dateKey, () => []).add(booking);
              }

              final sortedDates = groupedBookings.keys.toList()
                ..sort((a, b) => b.compareTo(a));

              return SliverPadding(
                padding: const EdgeInsets.all(16),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final dateKey = sortedDates[index];
                      final dateBookings = groupedBookings[dateKey]!;
                      final date = DateTime.parse(dateKey);
                      
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (index == 0) const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.primaryBlue.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              DateFormat('d MMMM yyyy, EEEE', 'ru').format(date),
                              style: TextStyle(
                                color: AppTheme.primaryBlue,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          ...dateBookings.map((booking) => _BookingCard(
                                booking: booking,
                                onCancel: () => _cancelBooking(booking.id),
                                isCancelling: _isCancelling,
                                currentUserId: _currentUserId, 
                              )),
                          const SizedBox(height: 8),
                        ],
                      );
                    },
                    childCount: sortedDates.length,
                  ),
                ),
              );
            },
            loading: () => SliverFillRemaining(
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    CircularProgressIndicator(
                      color: AppTheme.primaryBlue,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Загрузка бронирований...',
                      style: TextStyle(color: AppTheme.greyText),
                    ),
                  ],
                ),
              ),
            ),
            error: (error, stackTrace) {
              print('Error loading bookings: $error');
              print('StackTrace: $stackTrace');
              
              return SliverFillRemaining(
                child: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.error_outline,
                        size: 60,
                        color: AppTheme.accentRed,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Ошибка загрузки',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.darkGrey,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 32),
                        child: Text(
                          error.toString(),
                          style: TextStyle(color: AppTheme.greyText),
                          textAlign: TextAlign.center,
                        ),
                      ),
                      const SizedBox(height: 16),
                      ElevatedButton(
                        onPressed: () => ref.invalidate(myBookingsProvider),
                        child: const Text('Повторить'),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _BookingCard extends StatelessWidget {
  final Booking booking;
  final VoidCallback onCancel;
  final bool isCancelling;
  final String? currentUserId;  // Добавляем ID текущего пользователя

  const _BookingCard({
    required this.booking,
    required this.onCancel,
    required this.isCancelling,
    this.currentUserId,
  });

  @override
  Widget build(BuildContext context) {
    final isPast = booking.startTime.isBefore(DateTime.now());
    final isCreator = currentUserId != null && booking.userId == currentUserId;
    
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: isPast ? null : LinearGradient(
            colors: [
              AppTheme.primaryBlue.withOpacity(0.05),
              Colors.transparent,
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: isPast 
                          ? AppTheme.greyText.withOpacity(0.1)
                          : AppTheme.primaryBlue.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.meeting_room_rounded,
                      color: isPast ? AppTheme.greyText : AppTheme.primaryBlue,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                booking.room?.name ?? 'Комната',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                  color: isPast ? AppTheme.greyText : AppTheme.darkGrey,
                                ),
                              ),
                            ),
                            // Бейдж роли
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: isCreator 
                                    ? AppTheme.accentGreen.withOpacity(0.15)
                                    : AppTheme.accentOrange.withOpacity(0.15),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                isCreator ? 'Организатор' : 'Участник',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: isCreator ? AppTheme.accentGreen : AppTheme.accentOrange,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          booking.formattedDate,
                          style: TextStyle(
                            fontSize: 14,
                            color: AppTheme.greyText,
                          ),
                        ),
                        // Показываем организатора если текущий пользователь не создатель
                        if (!isCreator && booking.creator != null) ...[
                          const SizedBox(height: 2),
                          Text(
                            'Организатор: ${booking.creator!.name ?? booking.creator!.email}',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppTheme.greyText,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  // Кнопка отмены только для создателя
                  if (!isPast && isCreator)
                    IconButton(
                      onPressed: isCancelling ? null : onCancel,
                      icon: isCancelling
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Icon(
                              Icons.delete_outline_rounded,
                              color: AppTheme.accentRed,
                            ),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.grey.withOpacity(0.05),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.access_time_rounded,
                          size: 18,
                          color: isPast ? AppTheme.greyText : AppTheme.primaryBlue,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          booking.formattedTime,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: isPast ? AppTheme.greyText : AppTheme.darkGrey,
                          ),
                        ),
                      ],
                    ),
                    Container(
                      width: 1,
                      height: 20,
                      color: Colors.grey.withOpacity(0.3),
                    ),
                    Row(
                      children: [
                        Icon(
                          Icons.people_outline_rounded,
                          size: 18,
                          color: isPast ? AppTheme.greyText : AppTheme.primaryBlue,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${booking.participants.length + 1} уч.',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: isPast ? AppTheme.greyText : AppTheme.darkGrey,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              
              // Список участников
              if (booking.participants.isNotEmpty) ...[
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    // Организатор
                    if (booking.creator != null)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: AppTheme.accentGreen.withOpacity(0.08),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: AppTheme.accentGreen.withOpacity(0.3),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.star,
                              size: 14,
                              color: AppTheme.accentGreen,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              booking.creator!.name ?? booking.creator!.email,
                              style: TextStyle(
                                fontSize: 12,
                                color: AppTheme.accentGreen,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    // Участники
                    ...booking.participants.map((participant) {
                      return Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: AppTheme.primaryBlue.withOpacity(0.08),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: AppTheme.primaryBlue.withOpacity(0.2),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 20,
                              height: 20,
                              decoration: BoxDecoration(
                                color: AppTheme.primaryBlue.withOpacity(0.15),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.person_outline,
                                size: 12,
                                color: AppTheme.primaryBlue,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              participant.user.name ?? participant.user.email,
                              style: TextStyle(
                                fontSize: 12,
                                color: AppTheme.primaryBlue,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}