import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/widgets/qf_app_bar.dart';
import '../../../../core/widgets/qf_button.dart';
import '../../../../core/widgets/qf_pressable.dart';
import '../../../../core/widgets/qf_responsive.dart';
import '../../../../core/widgets/qf_step_indicator.dart';
import '../controllers/booking_flow_controller.dart';

class PickupSchedulingScreen extends ConsumerStatefulWidget {
  const PickupSchedulingScreen({super.key});

  @override
  ConsumerState<PickupSchedulingScreen> createState() =>
      _PickupSchedulingScreenState();
}

class _PickupSchedulingScreenState
    extends ConsumerState<PickupSchedulingScreen> {
  static DateTime get _now =>
      DateTime.now().toUtc().add(const Duration(hours: 5, minutes: 30));
  static DateTime get _today {
    final now = _now;
    return DateTime(now.year, now.month, now.day);
  }

  DateTime _selectedDate = _today;
  bool _available(String id) {
    final now = _now;
    return DateTime.utc(
            _selectedDate.year,
            _selectedDate.month,
            _selectedDate.day,
            const {
              'morning': 9,
              'afternoon': 12,
              'evening': 15,
              'night': 19
            }[id]!)
        .isAfter(now);
  }

  void _refresh() {
    final days = _next7Days;
    if (!days.any((date) => DateUtils.isSameDay(date, _selectedDate)))
      _selectedDate = days.first;
    if (!_available(_selectedSlot))
      _selectedSlot = _timeSlots.firstWhere(
          (slot) => _available(slot['id'] as String))['id'] as String;
  }

  String _selectedSlot = 'morning';

  static const List<Map<String, dynamic>> _timeSlots = [
    {
      'id': 'morning',
      'label': 'Morning Window',
      'time': '9:00 AM – 12:00 PM',
      'icon': Icons.wb_twilight_rounded,
      'badge': null,
    },
    {
      'id': 'afternoon',
      'label': 'Afternoon Window',
      'time': '12:00 PM – 3:00 PM',
      'icon': Icons.wb_sunny_rounded,
      'badge': null,
    },
    {
      'id': 'evening',
      'label': 'Evening Window',
      'time': '3:00 PM – 7:00 PM',
      'icon': Icons.nights_stay_rounded,
      'badge': null,
    },
    {
      'id': 'night',
      'label': 'Night Window',
      'time': '7:00 PM – 9:00 PM',
      'icon': Icons.dark_mode_rounded,
      'badge': null,
    },
  ];

  List<DateTime> get _next7Days => List.generate(
      7,
      (i) => DateTime(_today.year, _today.month,
          _today.day + i + (_now.hour >= 19 ? 1 : 0)));

  @override
  void initState() {
    super.initState();
    final draft = ref.read(bookingFlowProvider);
    if (draft.pickupDate != null) _selectedDate = draft.pickupDate!;
    if (draft.pickupTimeSlot != null) {
      final match = _timeSlots.where(
        (s) =>
            s['label'] == draft.pickupTimeSlot ||
            s['id'] == draft.pickupTimeSlot ||
            s['time'] == draft.pickupTimeSlot,
      );
      if (match.isNotEmpty) {
        _selectedSlot = match.first['id'] as String;
      }
    }
    _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final dateRailHeight =
        (88.0 * textScale.clamp(1.0, 1.45)).clamp(88.0, 128.0);

    return Scaffold(
      backgroundColor: context.qfBg,
      appBar: const QFAppBar(
        title: 'Schedule Pickup Slot',
        subtitle: 'Choose date & time for technician arrival',
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            const QFStepIndicator(
              currentStep: 6,
              totalSteps: 7,
              title: 'Schedule Pickup',
              subtitle: 'Choose Arrival Window',
            ),
            Expanded(
              child: QFResponsiveContainer(
                maxWidth: 760,
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  physics: const BouncingScrollPhysics(),
                  children: [
                    // Free Pickup Guarantee Card
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppColors.primary,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        children: [
                          ExcludeSemantics(
                            child: Container(
                              width: 46,
                              height: 46,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: const Icon(Icons.two_wheeler_rounded,
                                  color: AppColors.accent, size: 24),
                            ),
                          ),
                          const SizedBox(width: 14),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Free Doorstep Handover',
                                  style: TextStyle(
                                    fontFamily: 'Inter',
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white,
                                  ),
                                ),
                                SizedBox(height: 2),
                                Text(
                                  'Executive arrives in verified uniform with ESD toolkit',
                                  style: TextStyle(
                                    fontFamily: 'Inter',
                                    fontSize: 11.5,
                                    color: Colors.white70,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: AppColors.accent,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Text(
                              'FREE',
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 11,
                                fontWeight: FontWeight.w900,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 20),

                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Semantics(
                          header: true,
                          child: Text(
                            'Select Pickup Date',
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: context.qfTextPrimary,
                            ),
                          ),
                        ),
                        Text(
                          DateFormat('MMMM yyyy').format(_selectedDate),
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: context.qfTextSecondary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),

                    SizedBox(
                      height: dateRailHeight,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        physics: const BouncingScrollPhysics(),
                        itemCount: _next7Days.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 10),
                        itemBuilder: (context, index) {
                          final date = _next7Days[index];
                          final isSelected =
                              DateFormat('yyyyMMdd').format(date) ==
                                  DateFormat('yyyyMMdd').format(_selectedDate);
                          final isToday = DateUtils.isSameDay(date, _today);
                          final spokenDate =
                              '${isToday ? 'Today, ' : ''}${DateFormat('EEEE, d MMMM').format(date)}';

                          return Semantics(
                            inMutuallyExclusiveGroup: true,
                            child: QFPressable(
                              onTap: () => setState(() {
                                _selectedDate = date;
                                _refresh();
                              }),
                              selected: isSelected,
                              semanticLabel: spokenDate,
                              excludeChildSemantics: true,
                              pressedScale: 0.94,
                              focusBorderRadius: 16,
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
                                constraints: const BoxConstraints(minWidth: 68),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 8),
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? AppColors.primary
                                      : context.qfCard,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: isSelected
                                        ? AppColors.accent
                                        : context.qfAccessibleBorder
                                            .withValues(alpha: 0.55),
                                    width: isSelected ? 2 : 1,
                                  ),
                                ),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      isToday
                                          ? 'TODAY'
                                          : DateFormat('EEE')
                                              .format(date)
                                              .toUpperCase(),
                                      style: TextStyle(
                                        fontFamily: 'Inter',
                                        fontSize: 10,
                                        fontWeight: FontWeight.w800,
                                        color: isSelected
                                            ? AppColors.accent
                                            : context.qfTextSecondary,
                                        letterSpacing: 0.4,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      DateFormat('d').format(date),
                                      style: TextStyle(
                                        fontFamily: 'Inter',
                                        fontSize: 20,
                                        fontWeight: FontWeight.w900,
                                        color: isSelected
                                            ? Colors.white
                                            : context.qfTextPrimary,
                                      ),
                                    ),
                                    Text(
                                      DateFormat('MMM').format(date),
                                      style: TextStyle(
                                        fontFamily: 'Inter',
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w600,
                                        color: isSelected
                                            ? Colors.white70
                                            : context.qfTextSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),

                    const SizedBox(height: 22),

                    Semantics(
                      header: true,
                      child: Text(
                        'Pickup windows (IST)',
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: context.qfTextPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),

                    ..._timeSlots
                        .where((s) => _available(s["id"] as String))
                        .map((slot) {
                      final isSelected = _selectedSlot == slot['id'];
                      final badge = slot['badge'] as String?;
                      final semanticLabel =
                          '${slot['label']}, ${slot['time']}${badge != null ? ', $badge' : ''}';

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Semantics(
                          inMutuallyExclusiveGroup: true,
                          child: QFPressable(
                            onTap: () => setState(
                                () => _selectedSlot = slot['id'] as String),
                            selected: isSelected,
                            semanticLabel: semanticLabel,
                            excludeChildSemantics: true,
                            pressedScale: 0.985,
                            focusBorderRadius: 18,
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              padding: const EdgeInsets.all(15),
                              decoration: BoxDecoration(
                                color: context.qfCard,
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(
                                  color: isSelected
                                      ? context.qfBrandHighlight
                                      : context.qfAccessibleBorder
                                          .withValues(alpha: 0.55),
                                  width: isSelected ? 2 : 1,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 46,
                                    height: 46,
                                    decoration: BoxDecoration(
                                      color: isSelected
                                          ? AppColors.primary
                                          : context.qfSubtle,
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    child: Center(
                                      child: Icon(
                                        slot['icon'] as IconData,
                                        size: 22,
                                        color: isSelected
                                            ? AppColors.accent
                                            : context.qfBrandHighlight,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Flexible(
                                              child: Text(
                                                slot['label'] as String,
                                                style: TextStyle(
                                                  fontFamily: 'Inter',
                                                  fontSize: 14.5,
                                                  fontWeight: FontWeight.w800,
                                                  color: context.qfTextPrimary,
                                                ),
                                              ),
                                            ),
                                            if (badge != null) ...[
                                              const SizedBox(width: 8),
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                        horizontal: 7,
                                                        vertical: 2),
                                                decoration: BoxDecoration(
                                                  color: AppColors.accent
                                                      .withValues(alpha: 0.2),
                                                  borderRadius:
                                                      BorderRadius.circular(6),
                                                ),
                                                child: Text(
                                                  badge,
                                                  style: TextStyle(
                                                    fontFamily: 'Inter',
                                                    fontSize: 9.5,
                                                    fontWeight: FontWeight.w800,
                                                    color: context.qfAccentText,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          slot['time'] as String,
                                          style: TextStyle(
                                            fontFamily: 'Inter',
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: context.qfTextSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  AnimatedContainer(
                                    duration: const Duration(milliseconds: 200),
                                    width: 24,
                                    height: 24,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: isSelected
                                          ? AppColors.primary
                                          : Colors.transparent,
                                      border: Border.all(
                                        color: isSelected
                                            ? AppColors.primary
                                            : context.qfAccessibleBorder,
                                        width: 2,
                                      ),
                                    ),
                                    child: isSelected
                                        ? const Icon(Icons.check_rounded,
                                            color: AppColors.accent, size: 14)
                                        : null,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    }),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
            QFFlowBottomBar(
              maxWidth: 760,
              child: QFButton(
                label: 'Review Booking Summary',
                variant: QFButtonVariant.accent,
                suffixIcon: Icons.arrow_forward_rounded,
                onPressed: () {
                  if (!_available(_selectedSlot)) {
                    setState(_refresh);
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                        content: Text(
                            'That window has passed. Review the new pickup time.')));
                    return;
                  }
                  final slotLabel = _timeSlots.firstWhere(
                      (s) => s['id'] == _selectedSlot)['time'] as String;
                  ref.read(bookingFlowProvider.notifier).updateSchedule(
                        date: _selectedDate,
                        slot: slotLabel,
                      );
                  context.push('/booking-summary');
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
