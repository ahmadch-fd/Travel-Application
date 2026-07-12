import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:tourism_app/data/models/booking_receipt.dart';
import 'package:tourism_app/data/models/travel_place.dart';
import 'package:tourism_app/providers/app_state_provider.dart';
import 'package:tourism_app/screens/home/receipt_screen.dart';

class BookingScreen extends StatefulWidget {
  const BookingScreen({super.key, required this.place});

  final TravelPlace place;

  @override
  State<BookingScreen> createState() => _BookingScreenState();
}

class _BookingScreenState extends State<BookingScreen> {
  late DateTimeRange _selectedRange = DateTimeRange(
    start: DateTime.now().add(const Duration(days: 1)),
    end: DateTime.now().add(const Duration(days: 4)),
  );
  bool _isPaying = false;
  bool _isConfirmed = false;
  String? _confirmedBookingId;

  static const List<_BookingOption> _defaultHotels = [
    _BookingOption('Comfort Hotel', 120, Icons.hotel_rounded, 'per night'),
    _BookingOption(
      'Lake View Resort',
      210,
      Icons.apartment_rounded,
      'per night',
    ),
    _BookingOption('Luxury Villa', 360, Icons.villa_rounded, 'per night'),
  ];

  static const List<_BookingOption> _defaultTripPlans = [
    _BookingOption('Standard Guided Trip', 80, Icons.map_rounded, 'per day'),
    _BookingOption('Private Guide Trip', 160, Icons.explore_rounded, 'per day'),
    _BookingOption('Premium Family Trip', 240, Icons.groups_rounded, 'per day'),
  ];

  static const List<_BookingOption> _defaultFlights = [
    _BookingOption('No Plane Needed', 0, Icons.block_rounded, 'optional'),
    _BookingOption(
      'Cheap Airline',
      180,
      Icons.flight_takeoff_rounded,
      'economy',
    ),
    _BookingOption(
      'Premium Airline',
      420,
      Icons.airplane_ticket_rounded,
      'business',
    ),
  ];

  static const List<_BookingOption> _defaultGroundTransport = [
    _BookingOption('No Taxi / Car', 0, Icons.block_rounded, 'optional'),
    _BookingOption('Taxi Pickup', 45, Icons.local_taxi_rounded, 'one way'),
    _BookingOption('Private Car', 95, Icons.directions_car_rounded, 'full day'),
  ];

  static const List<_BookingOption> _defaultActivities = [
    _BookingOption('Boat Ride', 35, Icons.directions_boat_rounded, 'each'),
    _BookingOption('City Tour', 55, Icons.location_city_rounded, 'each'),
    _BookingOption('Photography Walk', 40, Icons.camera_alt_rounded, 'each'),
    _BookingOption('Dinner Package', 65, Icons.restaurant_rounded, 'each'),
  ];

  late final List<_BookingOption> _tripPlans;
  late final List<_BookingOption> _flights;
  late final List<_BookingOption> _groundTransport;
  late final List<_BookingOption> _activities;
  late final List<_BookingOption> _hotels;
  late _BookingOption _selectedHotel;
  late _BookingOption _selectedTrip;
  late _BookingOption _selectedFlight;
  late _BookingOption _selectedGroundTransport;
  final Set<_BookingOption> _selectedActivities = {};

  TravelPlace get place => widget.place;

  @override
  void initState() {
    super.initState();
    _hotels = _optionsFromServices(
      place.hotelOptions,
      Icons.hotel_rounded,
      _defaultHotels,
    );
    _tripPlans = _optionsFromServices(
      place.tourOptions,
      Icons.explore_rounded,
      _defaultTripPlans,
    );
    _flights = _optionsFromServices(
      place.flightOptions,
      Icons.flight_takeoff_rounded,
      _defaultFlights,
      leadingDefault: _defaultFlights.first,
    );
    _groundTransport = _optionsFromServices(
      place.taxiOptions,
      Icons.local_taxi_rounded,
      _defaultGroundTransport,
      leadingDefault: _defaultGroundTransport.first,
    );
    _activities = _optionsFromServices(
      place.extraServices,
      Icons.add_task_rounded,
      _defaultActivities,
    );
    _selectedHotel = _hotels.first;
    _selectedTrip = _tripPlans.first;
    _selectedFlight = _flights.first;
    _selectedGroundTransport = _groundTransport.first;
  }

  int get _tripDays => _selectedRange.duration.inDays + 1;

  int get _total {
    final activitiesTotal = _selectedActivities.fold<int>(
      0,
      (sum, option) => sum + option.price,
    );

    return (place.price * _tripDays) +
        (_selectedHotel.price * _tripDays) +
        (_selectedTrip.price * _tripDays) +
        _selectedFlight.price +
        _selectedGroundTransport.price +
        activitiesTotal;
  }

  List<_BookingOption> _optionsFromServices(
    List<TourServiceOption> services,
    IconData icon,
    List<_BookingOption> fallback, {
    _BookingOption? leadingDefault,
  }) {
    if (services.isEmpty) return fallback;
    return [
      if (leadingDefault != null) leadingDefault,
      ...services.map(
        (service) => _BookingOption(
          service.name,
          service.price,
          icon,
          service.subtitle.isEmpty ? 'custom' : service.subtitle,
        ),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Booking',
          style: GoogleFonts.playfairDisplay(
            color: colors.onSurface,
            fontSize: 25,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final contentWidth = constraints.maxWidth > 680
              ? 620.0
              : constraints.maxWidth - 36;

          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 130),
            child: Center(
              child: SizedBox(
                width: contentWidth,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _TripHeader(place: place),
                    const SizedBox(height: 16),
                    _SectionCard(
                      title: 'Choose Trip Dates',
                      child: _DateRangeBox(
                        range: _selectedRange,
                        days: _tripDays,
                        onTap: _pickDateRange,
                      ),
                    ),
                    _OptionSection(
                      title: 'Hotel Options',
                      options: _hotels,
                      selectedOption: _selectedHotel,
                      onChanged: (option) => _updateSingleChoice(
                        option,
                        (value) => _selectedHotel = value,
                      ),
                    ),
                    _OptionSection(
                      title: 'Trip Options',
                      options: _tripPlans,
                      selectedOption: _selectedTrip,
                      onChanged: (option) => _updateSingleChoice(
                        option,
                        (value) => _selectedTrip = value,
                      ),
                    ),
                    _OptionSection(
                      title: 'Plane Ticket',
                      options: _flights,
                      selectedOption: _selectedFlight,
                      onChanged: (option) => _updateSingleChoice(
                        option,
                        (value) => _selectedFlight = value,
                      ),
                    ),
                    _OptionSection(
                      title: 'Taxi & Car',
                      options: _groundTransport,
                      selectedOption: _selectedGroundTransport,
                      onChanged: (option) => _updateSingleChoice(
                        option,
                        (value) => _selectedGroundTransport = value,
                      ),
                    ),
                    _ActivitiesSection(
                      options: _activities,
                      selectedOptions: _selectedActivities,
                      onChanged: _toggleActivity,
                    ),
                    _BillCard(
                      destinationPrice: place.price,
                      days: _tripDays,
                      hotel: _selectedHotel,
                      trip: _selectedTrip,
                      flight: _selectedFlight,
                      groundTransport: _selectedGroundTransport,
                      activities: _selectedActivities.toList(),
                      total: _total,
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
      bottomNavigationBar: _BottomBookingBar(
        total: _total,
        isPaying: _isPaying,
        isConfirmed: _isConfirmed,
        onConfirm: _confirmBooking,
        onGeneratePdf: _openReceipt,
      ),
    );
  }
  ////////////////////

  // Widgets are here ------------------------------
  Future<void> _pickDateRange() async {
    final range = await showDateRangePicker(
      context: context,
      initialDateRange: _selectedRange,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: Color(0xFF1877F2),
              onPrimary: Colors.white,
              surface: Colors.white,
              onSurface: Color(0xFF111827),
            ),
          ),
          child: child!,
        );
      },
    );

    if (range == null) return;
    setState(() {
      _selectedRange = range;
      _isConfirmed = false;
    });
  }

  void _updateSingleChoice(
    _BookingOption option,
    ValueChanged<_BookingOption> update,
  ) {
    setState(() {
      update(option);
      _isConfirmed = false;
    });
  }

  void _toggleActivity(_BookingOption option, bool selected) {
    setState(() {
      if (selected) {
        _selectedActivities.add(option);
      } else {
        _selectedActivities.remove(option);
      }
      _isConfirmed = false;
    });
  }

  Future<void> _confirmBooking() async {
    final appState = context.read<AppStateProvider>();
    final bookingId = DateTime.now().millisecondsSinceEpoch.toString();
    setState(() => _isPaying = true);

    await Future<void>.delayed(const Duration(seconds: 1));

    if (!mounted) return;
    setState(() {
      _isPaying = false;
      _isConfirmed = true;
      _confirmedBookingId = bookingId;
    });
    await appState.addBookedProfileFor(place);
    await _saveBookingRecord(bookingId, appState);

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Booking confirmed. Test payment completed.',
          style: GoogleFonts.poppins(),
        ),
      ),
    );
  }

  void _openReceipt() {
    final receipt = BookingReceipt(
      bookingId:
          _confirmedBookingId ??
          DateTime.now().millisecondsSinceEpoch.toString(),
      destinationName: place.name,
      location: place.location,
      startDate: _selectedRange.start,
      endDate: _selectedRange.end,
      days: _tripDays,
      lines: [
        BookingLine(
          label: 'Base package x $_tripDays days',
          price: place.price * _tripDays,
        ),
        BookingLine(
          label: '${_selectedHotel.name} x $_tripDays nights',
          price: _selectedHotel.price * _tripDays,
        ),
        BookingLine(
          label: '${_selectedTrip.name} x $_tripDays days',
          price: _selectedTrip.price * _tripDays,
        ),
        BookingLine(label: _selectedFlight.name, price: _selectedFlight.price),
        BookingLine(
          label: _selectedGroundTransport.name,
          price: _selectedGroundTransport.price,
        ),
        for (final activity in _selectedActivities)
          BookingLine(label: activity.name, price: activity.price),
      ],
      total: _total,
    );

    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ReceiptScreen(receipt: receipt)),
    );
  }

  Future<void> _saveBookingRecord(
    String bookingId,
    AppStateProvider appState,
  ) async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) return;

    try {
      await Supabase.instance.client.from('bookings').insert({
        'id': bookingId,
        'user_id': user.id,
        'user_email': user.email ?? appState.email,
        'user_name': appState.name,
        'user_profile_image': appState.profileImagePath,
        'place_id': place.id,
        'place_name': place.name,
        'location': place.location,
        'start_date': _selectedRange.start.toIso8601String().split('T').first,
        'end_date': _selectedRange.end.toIso8601String().split('T').first,
        'days': _tripDays,
        'total': _total,
        'status': 'confirmed',
      });
    } on PostgrestException catch (error) {
      if (!mounted) return;
      if (error.message.contains('bookings')) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Run supabase/fix_booking_messages.sql.'),
          ),
        );
      }
    }
  }
}

class _TripHeader extends StatelessWidget {
  const _TripHeader({required this.place});

  final TravelPlace place;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Image.network(
              place.imageUrl,
              width: 78,
              height: 78,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Container(
                width: 78,
                height: 78,
                color: const Color(0xFFEAF2FF),
                child: const Icon(
                  Icons.travel_explore_rounded,
                  color: Color(0xFF1877F2),
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  place.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    color: colors.onSurface,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  place.location,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    color: colors.onSurface.withValues(alpha: 0.62),
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 7),
                Text(
                  'Base package \$${place.price}',
                  style: GoogleFonts.poppins(
                    color: const Color(0xFFFF7029),
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: GoogleFonts.poppins(
              color: colors.onSurface,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}

class _DateRangeBox extends StatelessWidget {
  const _DateRangeBox({
    required this.range,
    required this.days,
    required this.onTap,
  });

  final DateTimeRange range;
  final int days;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E3A5F) : const Color(0xFFEAF2FF),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFF1877F2)),
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isNarrow = constraints.maxWidth < 330;
            final fields = [
              _DateBox(label: 'From', value: _formatDate(range.start)),
              _DateBox(label: 'To', value: _formatDate(range.end)),
            ];

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.date_range_rounded,
                      color: Color(0xFF1877F2),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Tap to choose dates like 2 - 9 Feb',
                        style: GoogleFonts.poppins(
                          color: colors.onSurface,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (isNarrow)
                  Column(
                    children: [
                      fields.first,
                      const SizedBox(height: 10),
                      fields.last,
                    ],
                  )
                else
                  Row(
                    children: [
                      Expanded(child: fields.first),
                      const SizedBox(width: 10),
                      Expanded(child: fields.last),
                    ],
                  ),
                const SizedBox(height: 12),
                Text(
                  '$days trip days selected',
                  style: GoogleFonts.poppins(
                    color: const Color(0xFF1877F2),
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  String _formatDate(DateTime date) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];

    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }
}

class _DateBox extends StatelessWidget {
  const _DateBox({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: GoogleFonts.poppins(
              color: colors.onSurface.withValues(alpha: 0.62),
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: GoogleFonts.poppins(
              color: colors.onSurface,
              fontSize: 14,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _OptionSection extends StatelessWidget {
  const _OptionSection({
    required this.title,
    required this.options,
    required this.selectedOption,
    required this.onChanged,
  });

  final String title;
  final List<_BookingOption> options;
  final _BookingOption selectedOption;
  final ValueChanged<_BookingOption> onChanged;

  @override
  Widget build(BuildContext context) {
    return _SectionCard(
      title: title,
      child: Column(
        children: options.map((option) {
          return _ChoiceTile(
            option: option,
            isSelected: option == selectedOption,
            onTap: () => onChanged(option),
          );
        }).toList(),
      ),
    );
  }
}

class _ActivitiesSection extends StatelessWidget {
  const _ActivitiesSection({
    required this.options,
    required this.selectedOptions,
    required this.onChanged,
  });

  final List<_BookingOption> options;
  final Set<_BookingOption> selectedOptions;
  final void Function(_BookingOption option, bool selected) onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return _SectionCard(
      title: 'Activities',
      child: Column(
        children: options.map((option) {
          final isSelected = selectedOptions.contains(option);
          return CheckboxListTile(
            value: isSelected,
            onChanged: (value) => onChanged(option, value ?? false),
            activeColor: const Color(0xFF1877F2),
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.trailing,
            title: Row(
              children: [
                Icon(option.icon, color: const Color(0xFF1877F2), size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    option.name,
                    style: GoogleFonts.poppins(
                      color: colors.onSurface,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Text(
                  '\$${option.price}',
                  style: GoogleFonts.poppins(
                    color: const Color(0xFFFF7029),
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _ChoiceTile extends StatelessWidget {
  const _ChoiceTile({
    required this.option,
    required this.isSelected,
    required this.onTap,
  });

  final _BookingOption option;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isSelected
              ? (isDark ? const Color(0xFF1E3A5F) : const Color(0xFFEAF2FF))
              : (isDark ? const Color(0xFF1F2937) : const Color(0xFFF8FAFC)),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected
                ? const Color(0xFF1877F2)
                : const Color(0xFFE8EEF6),
          ),
        ),
        child: Row(
          children: [
            Icon(option.icon, color: const Color(0xFF1877F2), size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    option.name,
                    style: GoogleFonts.poppins(
                      color: colors.onSurface,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    option.subtitle,
                    style: GoogleFonts.poppins(
                      color: colors.onSurface.withValues(alpha: 0.62),
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              option.price == 0 ? 'Free' : '\$${option.price}',
              style: GoogleFonts.poppins(
                color: const Color(0xFFFF7029),
                fontSize: 13,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BillCard extends StatelessWidget {
  const _BillCard({
    required this.destinationPrice,
    required this.days,
    required this.hotel,
    required this.trip,
    required this.flight,
    required this.groundTransport,
    required this.activities,
    required this.total,
  });

  final int destinationPrice;
  final int days;
  final _BookingOption hotel;
  final _BookingOption trip;
  final _BookingOption flight;
  final _BookingOption groundTransport;
  final List<_BookingOption> activities;
  final int total;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return _SectionCard(
      title: 'Bill Summary',
      child: Column(
        children: [
          _BillRow(
            label: 'Base package x $days days',
            value: destinationPrice * days,
          ),
          _BillRow(
            label: '${hotel.name} x $days nights',
            value: hotel.price * days,
          ),
          _BillRow(
            label: '${trip.name} x $days days',
            value: trip.price * days,
          ),
          _BillRow(label: flight.name, value: flight.price),
          _BillRow(label: groundTransport.name, value: groundTransport.price),
          for (final activity in activities)
            _BillRow(label: activity.name, value: activity.price),
          const Divider(height: 24),
          Row(
            children: [
              Text(
                'Total Amount',
                style: GoogleFonts.poppins(
                  color: colors.onSurface,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const Spacer(),
              Text(
                '\$$total',
                style: GoogleFonts.poppins(
                  color: const Color(0xFF1877F2),
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _BillRow extends StatelessWidget {
  const _BillRow({required this.label, required this.value});

  final String label;
  final int value;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: GoogleFonts.poppins(
                color: colors.onSurface.withValues(alpha: 0.62),
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Text(
            '\$$value',
            style: GoogleFonts.poppins(
              color: colors.onSurface,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _BottomBookingBar extends StatelessWidget {
  const _BottomBookingBar({
    required this.total,
    required this.isPaying,
    required this.isConfirmed,
    required this.onConfirm,
    required this.onGeneratePdf,
  });

  final int total;
  final bool isPaying;
  final bool isConfirmed;
  final VoidCallback onConfirm;
  final VoidCallback onGeneratePdf;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 14),
        decoration: BoxDecoration(
          color: colors.surface,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.08),
              blurRadius: 18,
              offset: const Offset(0, -8),
            ),
          ],
        ),
        child: Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: isConfirmed ? onGeneratePdf : null,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(54),
                  side: const BorderSide(color: Color(0xFF1877F2)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: Text(
                  'PDF Slip',
                  style: GoogleFonts.poppins(fontWeight: FontWeight.w800),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: ElevatedButton(
                onPressed: isPaying ? null : onConfirm,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF1877F2),
                  minimumSize: const Size.fromHeight(54),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: isPaying
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2,
                        ),
                      )
                    : Text(
                        isConfirmed ? 'Confirmed \$$total' : 'Confirm \$$total',
                        style: GoogleFonts.poppins(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BookingOption {
  const _BookingOption(this.name, this.price, this.icon, this.subtitle);

  final String name;
  final int price;
  final IconData icon;
  final String subtitle;
}
