import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:tourism_app/custom_widgets/custom_bottom_nav_bar.dart';
import 'package:tourism_app/custom_widgets/destination_card.dart';
import 'package:tourism_app/custom_widgets/home_profile_chip.dart';
import 'package:tourism_app/custom_widgets/package_grid_card.dart';
import 'package:tourism_app/custom_widgets/profile_avatar.dart';
import 'package:tourism_app/custom_widgets/responsive_content.dart';
import 'package:tourism_app/custom_widgets/section_header.dart';
import 'package:tourism_app/custom_widgets/settings_option_tile.dart';
import 'package:tourism_app/data/models/booking_message.dart';
import 'package:tourism_app/data/models/travel_place.dart';
import 'package:tourism_app/providers/app_state_provider.dart';
import 'package:tourism_app/screens/auth/sign_in_screen.dart';
import 'package:tourism_app/screens/home/place_detail_screen.dart';
import 'package:tourism_app/screens/home/view_all_screen.dart';
import 'package:tourism_app/screens/messages/booking_messages_panel.dart';
import 'package:tourism_app/services/booking_message_read_service.dart';
import 'package:tourism_app/services/profile_image_service.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final SupabaseClient _supabase = Supabase.instance.client;
  final BookingMessageReadService _readService =
      const BookingMessageReadService();
  int _currentIndex = 0;
  int _messageBadgeCount = 0;
  int _bookingNotificationBadgeCount = 0;

  @override
  void initState() {
    super.initState();
    _loadMessageBadgeCount();
    _loadBookingNotificationBadgeCount();
  }

  @override
  Widget build(BuildContext context) {
    final notificationsEnabled = context
        .watch<AppStateProvider>()
        .notificationsEnabled;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: IndexedStack(
        index: _currentIndex,
        children: [
          _HomeTab(
            onOpenProfile: () => setState(() => _currentIndex = 4),
            onOpenNotifications: _showNotificationsSheet,
            hasUnreadBookingNotifications:
                notificationsEnabled && _bookingNotificationBadgeCount > 0,
            onOpenDestinations: () => _openViewAll(
              'Best Destination',
              context.read<AppStateProvider>().destinationPlaces,
              showGrid: false,
            ),
            onOpenPackages: () => _openViewAll(
              'Travel Packages',
              context.read<AppStateProvider>().packagePlaces,
              showGrid: true,
            ),
          ),
          _BookmarksTab(onOpenDetail: _openDetail),
          _SearchTab(onOpenDetail: _openDetail),
          SafeArea(
            child: BookingMessagesPanel(
              isActive: _currentIndex == 3,
              onUnreadCountChanged: _setMessageBadgeCount,
            ),
          ),
          const _ProfileTab(),
        ],
      ),
      bottomNavigationBar: CustomBottomNavBar(
        currentIndex: _currentIndex,
        messageBadgeCount: notificationsEnabled ? _messageBadgeCount : 0,
        onTap: (index) => setState(() => _currentIndex = index),
      ),
    );
  }

  Future<void> _loadMessageBadgeCount() async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) {
      _setMessageBadgeCount(0);
      return;
    }

    try {
      final rows = List<Map<String, dynamic>>.from(
        await _supabase
            .from('booking_messages')
            .select()
            .eq('user_id', userId)
            .order('created_at', ascending: true),
      );
      final messages = rows
          .map((row) => BookingMessage.fromMap(row))
          .where((message) => message.message.trim().isNotEmpty)
          .toList();
      final readAtByThread = await _readService.load(
        adminMode: false,
        ownerId: userId,
      );
      _setMessageBadgeCount(
        unreadBookingMessagesTotal(
          messages,
          adminMode: false,
          readAtByThread: readAtByThread,
        ),
      );
    } catch (_) {
      _setMessageBadgeCount(0);
    }
  }

  void _setMessageBadgeCount(int count) {
    if (!mounted || _messageBadgeCount == count) return;
    setState(() => _messageBadgeCount = count);
  }

  void _setBookingNotificationBadgeCount(int count) {
    if (!mounted || _bookingNotificationBadgeCount == count) return;
    setState(() => _bookingNotificationBadgeCount = count);
  }

  void _openViewAll(
    String title,
    List<TravelPlace> places, {
    required bool showGrid,
  }) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            ViewAllScreen(title: title, places: places, showGrid: showGrid),
      ),
    );
  }

  void _openDetail(TravelPlace place) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => PlaceDetailScreen(place: place)),
    );
  }

  void _showNotificationsSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) {
        return _BookingNotificationsSheet(
          notificationsEnabled: context
              .read<AppStateProvider>()
              .notificationsEnabled,
          loadNotifications: _loadBookingNotifications,
          onMarkAllRead: _markAllNotificationsRead,
        );
      },
    );
  }

  Future<void> _loadBookingNotificationBadgeCount() async {
    try {
      final notifications = await _loadBookingNotifications();
      _setBookingNotificationBadgeCount(
        notifications.where((notification) => notification.isUnread).length,
      );
    } catch (_) {
      _setBookingNotificationBadgeCount(0);
    }
  }

  Future<List<_BookingNotification>> _loadBookingNotifications() async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) return const [];

    final rows = List<Map<String, dynamic>>.from(
      await _supabase
          .from('bookings')
          .select()
          .eq('user_id', userId)
          .order('created_at', ascending: false),
    );
    final reviewByBookingId = await _loadUserReviewByBookingId(userId);
    final readUntil = await _loadBookingNotificationsReadUntil(userId);

    return rows
        .map(
          (row) => _BookingNotification.fromMap(
            row,
            readUntil: readUntil,
            userReviewRating: reviewByBookingId[row['id']?.toString()],
          ),
        )
        .toList();
  }

  Future<Map<String, int>> _loadUserReviewByBookingId(String userId) async {
    try {
      final rows = List<Map<String, dynamic>>.from(
        await _supabase
            .from('tour_reviews')
            .select('booking_id,rating')
            .eq('user_id', userId),
      );
      return {
        for (final row in rows)
          if (row['booking_id'] != null && row['rating'] != null)
            row['booking_id'].toString():
                int.tryParse(row['rating'].toString()) ?? 0,
      };
    } on PostgrestException {
      return const {};
    }
  }

  Future<void> _markAllNotificationsRead(
    List<_BookingNotification> notifications,
  ) async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null || notifications.isEmpty) return;

    final latestNotificationAt = notifications
        .map((notification) => notification.createdAt)
        .reduce((first, second) => first.isAfter(second) ? first : second);
    await _saveBookingNotificationsReadUntil(userId, latestNotificationAt);
    _setBookingNotificationBadgeCount(0);
  }

  Future<DateTime?> _loadBookingNotificationsReadUntil(String userId) async {
    final preferences = await SharedPreferences.getInstance();
    final raw = preferences.getString(_bookingNotificationsReadKey(userId));
    return DateTime.tryParse(raw ?? '');
  }

  Future<void> _saveBookingNotificationsReadUntil(
    String userId,
    DateTime readUntil,
  ) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(
      _bookingNotificationsReadKey(userId),
      readUntil.toIso8601String(),
    );
  }

  String _bookingNotificationsReadKey(String userId) {
    return 'booking_notifications_read_until_$userId';
  }
}

class _HomeTab extends StatelessWidget {
  const _HomeTab({
    required this.onOpenProfile,
    required this.onOpenNotifications,
    required this.hasUnreadBookingNotifications,
    required this.onOpenDestinations,
    required this.onOpenPackages,
  });

  final VoidCallback onOpenProfile;
  final VoidCallback onOpenNotifications;
  final bool hasUnreadBookingNotifications;
  final VoidCallback onOpenDestinations;
  final VoidCallback onOpenPackages;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final appState = context.watch<AppStateProvider>();
    final destinationPlaces = appState.destinationPlaces;
    final packagePlaces = appState.packagePlaces;

    return SafeArea(
      child: ResponsiveContent(
        maxWidth: 760,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _HomeTopBar(
              onOpenProfile: onOpenProfile,
              onOpenNotifications: onOpenNotifications,
              hasUnreadBookingNotifications: hasUnreadBookingNotifications,
            ),
            const SizedBox(height: 24),
            RichText(
              text: TextSpan(
                style: GoogleFonts.poppins(
                  color: colors.onSurface,
                  fontSize: 27,
                  height: 1.12,
                  fontWeight: FontWeight.w400,
                ),
                children: [
                  const TextSpan(text: 'Explore the\n'),
                  TextSpan(
                    text: 'Beautiful ',
                    style: GoogleFonts.playfairDisplay(
                      fontSize: 31,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  TextSpan(
                    text: 'world!',
                    style: GoogleFonts.playfairDisplay(
                      color: const Color(0xFFFF7029),
                      fontSize: 31,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            SectionHeader(
              title: 'Best Destination',
              onViewAll: onOpenDestinations,
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 238,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final cardWidth = constraints.maxWidth < 360
                      ? constraints.maxWidth * 0.74
                      : 210.0;

                  return ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: destinationPlaces.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 14),
                    itemBuilder: (context, index) {
                      final place = destinationPlaces[index];
                      return DestinationCard(
                        place: place,
                        width: cardWidth,
                        onTap: () => _openDetail(context, place),
                      );
                    },
                  );
                },
              ),
            ),
            const SizedBox(height: 18),
            SectionHeader(title: 'Packages', onViewAll: onOpenPackages),
            const SizedBox(height: 8),
            LayoutBuilder(
              builder: (context, constraints) {
                final crossAxisCount = constraints.maxWidth >= 620 ? 3 : 2;

                return GridView.builder(
                  itemCount: packagePlaces.length,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: crossAxisCount,
                    childAspectRatio: 0.78,
                    crossAxisSpacing: 14,
                    mainAxisSpacing: 14,
                  ),
                  itemBuilder: (context, index) {
                    final place = packagePlaces[index];
                    return PackageGridCard(
                      place: place,
                      onTap: () => _openDetail(context, place),
                    );
                  },
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  void _openDetail(BuildContext context, TravelPlace place) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => PlaceDetailScreen(place: place)),
    );
  }
}

class _HomeTopBar extends StatelessWidget {
  const _HomeTopBar({
    required this.onOpenProfile,
    required this.onOpenNotifications,
    required this.hasUnreadBookingNotifications,
  });

  final VoidCallback onOpenProfile;
  final VoidCallback onOpenNotifications;
  final bool hasUnreadBookingNotifications;

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppStateProvider>();
    final colors = Theme.of(context).colorScheme;
    final notificationsEnabled = appState.notificationsEnabled;

    return Row(
      children: [
        HomeProfileChip(
          name: appState.name,
          email: appState.email,
          imageUrl: appState.profileImageUrl,
          onTap: onOpenProfile,
        ),
        const Spacer(),
        InkWell(
          onTap: onOpenNotifications,
          borderRadius: BorderRadius.circular(18),
          child: Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: colors.surface,
              shape: BoxShape.circle,
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Icon(
                  notificationsEnabled
                      ? Icons.notifications_none_rounded
                      : Icons.notifications_off_outlined,
                  color: notificationsEnabled
                      ? colors.onSurface
                      : colors.onSurface.withValues(alpha: 0.52),
                  size: 21,
                ),
                if (notificationsEnabled && hasUnreadBookingNotifications)
                  Positioned(
                    top: 10,
                    right: 11,
                    child: Container(
                      width: 7,
                      height: 7,
                      decoration: const BoxDecoration(
                        color: Color(0xFFFF7029),
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _BookingNotificationsSheet extends StatefulWidget {
  const _BookingNotificationsSheet({
    required this.notificationsEnabled,
    required this.loadNotifications,
    required this.onMarkAllRead,
  });

  final bool notificationsEnabled;
  final Future<List<_BookingNotification>> Function() loadNotifications;
  final Future<void> Function(List<_BookingNotification> notifications)
  onMarkAllRead;

  @override
  State<_BookingNotificationsSheet> createState() =>
      _BookingNotificationsSheetState();
}

class _BookingNotificationsSheetState
    extends State<_BookingNotificationsSheet> {
  late Future<List<_BookingNotification>> _notificationsFuture;

  @override
  void initState() {
    super.initState();
    _notificationsFuture = widget.loadNotifications();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.78;

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: FutureBuilder<List<_BookingNotification>>(
          future: _notificationsFuture,
          builder: (context, snapshot) {
            final notifications = snapshot.data ?? const [];
            final unreadCount = notifications
                .where((notification) => notification.isUnread)
                .length;

            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Notifications',
                            style: GoogleFonts.poppins(
                              color: colors.onSurface,
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            unreadCount == 0
                                ? 'All booking updates'
                                : '$unreadCount unread booking update${unreadCount == 1 ? '' : 's'}',
                            style: GoogleFonts.poppins(
                              color: colors.onSurface.withValues(alpha: 0.58),
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (unreadCount > 0)
                      TextButton(
                        onPressed: () async {
                          await widget.onMarkAllRead(notifications);
                          setState(() {
                            _notificationsFuture = widget.loadNotifications();
                          });
                        },
                        child: Text(
                          'Mark all read',
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                  ],
                ),
                if (!widget.notificationsEnabled) ...[
                  const SizedBox(height: 12),
                  _NotificationsPausedBanner(colors: colors),
                ],
                const SizedBox(height: 14),
                if (snapshot.connectionState == ConnectionState.waiting)
                  const Expanded(
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (snapshot.hasError)
                  Expanded(
                    child: _NotificationsEmptyState(
                      colors: colors,
                      icon: Icons.wifi_off_rounded,
                      title: 'Could not load notifications',
                      message: 'Check your connection and try again.',
                    ),
                  )
                else if (notifications.isEmpty)
                  Expanded(
                    child: _NotificationsEmptyState(
                      colors: colors,
                      icon: Icons.notifications_none_rounded,
                      title: 'No notifications yet',
                      message: 'Confirmed package bookings will appear here.',
                    ),
                  )
                else
                  Expanded(
                    child: ListView.separated(
                      itemCount: notifications.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        return _NotificationTile(
                          notification: notifications[index],
                          onTap: () => _showNotificationDetail(
                            context,
                            notifications[index],
                            onRatingSubmitted: () {
                              setState(() {
                                _notificationsFuture = widget
                                    .loadNotifications();
                              });
                            },
                          ),
                        );
                      },
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({required this.notification, required this.onTap});

  final _BookingNotification notification;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: notification.isUnread
                ? const Color(0xFF1877F2).withValues(alpha: 0.35)
                : colors.outline.withValues(alpha: 0.08),
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: const Color(0xFF1877F2).withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.card_travel_rounded,
                color: Color(0xFF1877F2),
                size: 19,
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
                          notification.placeName.isEmpty
                              ? 'Booking update'
                              : notification.placeName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.poppins(
                            color: colors.onSurface,
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      if (notification.isUnread) ...[
                        const SizedBox(width: 8),
                        Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            color: Color(0xFFFF7029),
                            shape: BoxShape.circle,
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 5),
                  Text(
                    notification.message,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.poppins(
                      color: colors.onSurface.withValues(alpha: 0.68),
                      fontSize: 12,
                      height: 1.35,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    [
                      if (notification.location.isNotEmpty)
                        notification.location,
                      _formatNotificationTime(notification.createdAt),
                    ].join(' - '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.poppins(
                      color: colors.onSurface.withValues(alpha: 0.45),
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

void _showNotificationDetail(
  BuildContext context,
  _BookingNotification notification, {
  required VoidCallback onRatingSubmitted,
}) {
  showModalBottomSheet(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (context) {
      final colors = Theme.of(context).colorScheme;

      return SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            22,
            4,
            22,
            24 + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: const Color(0xFF1877F2).withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.card_travel_rounded,
                      color: Color(0xFF1877F2),
                      size: 21,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          notification.placeName.isEmpty
                              ? 'Booking update'
                              : notification.placeName,
                          style: GoogleFonts.poppins(
                            color: colors.onSurface,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _formatNotificationTime(notification.createdAt),
                          style: GoogleFonts.poppins(
                            color: colors.onSurface.withValues(alpha: 0.52),
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Text(
                notification.message,
                style: GoogleFonts.poppins(
                  color: colors.onSurface.withValues(alpha: 0.78),
                  fontSize: 14,
                  height: 1.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 18),
              _NotificationDetailRow(
                label: 'Booking ID',
                value: notification.id.isEmpty
                    ? 'Unavailable'
                    : notification.id,
              ),
              _NotificationDetailRow(
                label: 'Location',
                value: notification.location.isEmpty
                    ? 'Unavailable'
                    : notification.location,
              ),
              _NotificationDetailRow(
                label: 'Date',
                value: _formatFullNotificationTime(notification.createdAt),
              ),
              if (notification.canSubmitRating) ...[
                const SizedBox(height: 10),
                _RatingPrompt(
                  notification: notification,
                  onSubmitted: onRatingSubmitted,
                ),
              ] else if (notification.userReviewRating != null) ...[
                const SizedBox(height: 10),
                _SubmittedRatingNotice(rating: notification.userReviewRating!),
              ],
            ],
          ),
        ),
      );
    },
  );
}

class _RatingPrompt extends StatefulWidget {
  const _RatingPrompt({required this.notification, required this.onSubmitted});

  final _BookingNotification notification;
  final VoidCallback onSubmitted;

  @override
  State<_RatingPrompt> createState() => _RatingPromptState();
}

class _RatingPromptState extends State<_RatingPrompt> {
  final TextEditingController _commentController = TextEditingController();
  int _rating = 0;
  bool _isSubmitting = false;

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF7E8),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFFFFB800).withValues(alpha: 0.3),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Rate your tour',
            style: GoogleFonts.poppins(
              color: colors.onSurface,
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Your trip has ended. Share your rating to help other travelers.',
            style: GoogleFonts.poppins(
              color: colors.onSurface.withValues(alpha: 0.65),
              fontSize: 12,
              height: 1.4,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: List.generate(5, (index) {
              final value = index + 1;
              return IconButton(
                tooltip: '$value star${value == 1 ? '' : 's'}',
                visualDensity: VisualDensity.compact,
                onPressed: _isSubmitting
                    ? null
                    : () => setState(() => _rating = value),
                icon: Icon(
                  value <= _rating
                      ? Icons.star_rounded
                      : Icons.star_border_rounded,
                  color: const Color(0xFFFFB800),
                  size: 30,
                ),
              );
            }),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _commentController,
            enabled: !_isSubmitting,
            maxLines: 3,
            style: GoogleFonts.poppins(
              color: colors.onSurface,
              fontSize: 13,
            ),
            decoration: InputDecoration(
              hintText: 'Write a short review',
              hintStyle: GoogleFonts.poppins(
                color: colors.onSurface.withValues(alpha: 0.58),
                fontSize: 12,
              ),
              filled: true,
              fillColor: colors.surface,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _isSubmitting ? null : _submit,
              icon: _isSubmitting
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.send_rounded),
              label: Text(_isSubmitting ? 'Submitting...' : 'Submit rating'),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _submit() async {
    if (_rating == 0) {
      _showMessage('Choose a star rating first.');
      return;
    }

    setState(() => _isSubmitting = true);
    final appState = context.read<AppStateProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    try {
      await Supabase.instance.client.from('tour_reviews').insert({
        'booking_id': widget.notification.id,
        'place_id': widget.notification.placeId,
        'user_id': Supabase.instance.client.auth.currentUser?.id,
        'rating': _rating,
        'comment': _commentController.text.trim(),
      });
      if (!mounted) return;
      await appState.refreshPlaces();
      if (!mounted) return;
      widget.onSubmitted();
      navigator.pop();
      messenger.showSnackBar(
        const SnackBar(content: Text('Thanks for rating your tour.')),
      );
    } on PostgrestException catch (error) {
      if (!mounted) return;
      final message = error.message.toLowerCase().contains('tour_reviews')
          ? 'Run supabase/fix_booking_messages.sql to enable traveler ratings.'
          : error.message;
      _showMessage(message);
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }
}

class _SubmittedRatingNotice extends StatelessWidget {
  const _SubmittedRatingNotice({required this.rating});

  final int rating;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          const Icon(Icons.check_circle_rounded, color: Color(0xFF10B981)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'You rated this tour $rating/5.',
              style: GoogleFonts.poppins(
                color: colors.onSurface,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NotificationDetailRow extends StatelessWidget {
  const _NotificationDetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 92,
            child: Text(
              label,
              style: GoogleFonts.poppins(
                color: colors.onSurface.withValues(alpha: 0.48),
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: GoogleFonts.poppins(
                color: colors.onSurface,
                fontSize: 12,
                height: 1.35,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NotificationsPausedBanner extends StatelessWidget {
  const _NotificationsPausedBanner({required this.colors});

  final ColorScheme colors;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.primary.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(
            Icons.notifications_off_outlined,
            color: colors.primary,
            size: 18,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Notifications are paused. You can still review updates here.',
              style: GoogleFonts.poppins(
                color: colors.onSurface.withValues(alpha: 0.75),
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NotificationsEmptyState extends StatelessWidget {
  const _NotificationsEmptyState({
    required this.colors,
    required this.icon,
    required this.title,
    required this.message,
  });

  final ColorScheme colors;
  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: colors.onSurface.withValues(alpha: 0.42), size: 42),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(
              color: colors.onSurface,
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            message,
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(
              color: colors.onSurface.withValues(alpha: 0.58),
              fontSize: 12,
              height: 1.4,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class _BookingNotification {
  const _BookingNotification({
    required this.id,
    required this.placeId,
    required this.placeName,
    required this.location,
    required this.message,
    required this.createdAt,
    required this.isUnread,
    required this.hasEnded,
    required this.userReviewRating,
  });

  final String id;
  final String? placeId;
  final String placeName;
  final String location;
  final String message;
  final DateTime createdAt;
  final bool isUnread;
  final bool hasEnded;
  final int? userReviewRating;

  bool get canSubmitRating =>
      hasEnded && userReviewRating == null && id.isNotEmpty && placeId != null;

  factory _BookingNotification.fromMap(
    Map<String, dynamic> map, {
    required DateTime? readUntil,
    required int? userReviewRating,
  }) {
    final bookingId = map['id']?.toString() ?? '';
    final placeName = map['place_name']?.toString() ?? 'Package booking';
    final days = int.tryParse(map['days']?.toString() ?? '') ?? 0;
    final total = int.tryParse(map['total']?.toString() ?? '') ?? 0;
    final endDate = DateTime.tryParse(map['end_date']?.toString() ?? '');
    final hasEnded =
        endDate != null &&
        !DateUtils.dateOnly(
          endDate,
        ).isAfter(DateUtils.dateOnly(DateTime.now()));
    final createdAt =
        (hasEnded && userReviewRating == null ? endDate : null) ??
        DateTime.tryParse(map['created_at']?.toString() ?? '') ??
        _dateFromBookingId(bookingId) ??
        DateTime.now();
    final status = map['status']?.toString().trim();
    final bookingStatus = status == null || status.isEmpty
        ? 'confirmed'
        : status;
    final tripLength = days > 0 ? ' for $days day${days == 1 ? '' : 's'}' : '';
    final amount = total > 0 ? ' - Total \$$total' : '';
    final message = hasEnded && userReviewRating == null
        ? 'Your $placeName tour has ended. Please submit your rating.'
        : userReviewRating != null
        ? 'Thanks for rating your $placeName tour $userReviewRating/5.'
        : 'Your $placeName booking is $bookingStatus$tripLength$amount.';

    return _BookingNotification(
      id: bookingId,
      placeId: map['place_id']?.toString(),
      placeName: placeName,
      location: map['location']?.toString() ?? '',
      message: message,
      createdAt: createdAt,
      isUnread: readUntil == null || createdAt.isAfter(readUntil),
      hasEnded: hasEnded,
      userReviewRating: userReviewRating == 0 ? null : userReviewRating,
    );
  }
}

DateTime? _dateFromBookingId(String bookingId) {
  final milliseconds = int.tryParse(bookingId);
  if (milliseconds == null) return null;
  return DateTime.fromMillisecondsSinceEpoch(milliseconds);
}

String _formatNotificationTime(DateTime time) {
  final now = DateTime.now();
  final difference = now.difference(time.toLocal());
  if (difference.inMinutes < 1) return 'Just now';
  if (difference.inHours < 1) return '${difference.inMinutes}m ago';
  if (difference.inDays < 1) return '${difference.inHours}h ago';
  if (difference.inDays < 7) return '${difference.inDays}d ago';

  final month = time.month.toString().padLeft(2, '0');
  final day = time.day.toString().padLeft(2, '0');
  return '$day/$month/${time.year}';
}

String _formatFullNotificationTime(DateTime time) {
  final localTime = time.toLocal();
  final hour = localTime.hour > 12
      ? localTime.hour - 12
      : (localTime.hour == 0 ? 12 : localTime.hour);
  final minute = localTime.minute.toString().padLeft(2, '0');
  final suffix = localTime.hour >= 12 ? 'PM' : 'AM';
  final day = localTime.day.toString().padLeft(2, '0');
  final month = localTime.month.toString().padLeft(2, '0');

  return '$day/$month/${localTime.year} at $hour:$minute $suffix';
}

class _BookmarksTab extends StatelessWidget {
  const _BookmarksTab({required this.onOpenDetail});

  final ValueChanged<TravelPlace> onOpenDetail;

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppStateProvider>();
    final colors = Theme.of(context).colorScheme;
    final bookmarks = appState.bookmarksFrom(appState.places);

    return SafeArea(
      child: ResponsiveContent(
        maxWidth: 720,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Bookmarks',
              style: GoogleFonts.poppins(
                color: colors.onSurface,
                fontSize: 24,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Saved destinations and packages stay here on this device.',
              style: GoogleFonts.poppins(
                color: colors.onSurface.withValues(alpha: 0.62),
                fontSize: 13,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 10),
            if (bookmarks.isEmpty)
              _EmptyBookmarks(colors: colors)
            else
              LayoutBuilder(
                builder: (context, constraints) {
                  final isWide = constraints.maxWidth >= 560;
                  if (isWide) {
                    return GridView.builder(
                      itemCount: bookmarks.length,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            childAspectRatio: 1.15,
                            crossAxisSpacing: 14,
                            mainAxisSpacing: 14,
                          ),
                      itemBuilder: (context, index) {
                        final place = bookmarks[index];
                        return DestinationCard(
                          place: place,
                          width: double.infinity,
                          onTap: () => onOpenDetail(place),
                        );
                      },
                    );
                  }

                  return Column(
                    children: bookmarks.map((place) {
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: DestinationCard(
                          place: place,
                          width: double.infinity,
                          onTap: () => onOpenDetail(place),
                        ),
                      );
                    }).toList(),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}

class _SearchTab extends StatefulWidget {
  const _SearchTab({required this.onOpenDetail});

  final ValueChanged<TravelPlace> onOpenDetail;

  @override
  State<_SearchTab> createState() => _SearchTabState();
}

class _SearchTabState extends State<_SearchTab> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppStateProvider>();
    final colors = Theme.of(context).colorScheme;
    final query = _query.trim().toLowerCase();
    final results =
        query.isEmpty
              ? <TravelPlace>[]
              : appState.places
                    .where(
                      (place) => place.name.toLowerCase().startsWith(query),
                    )
                    .toList()
          ..sort((a, b) => a.name.compareTo(b.name));

    return SafeArea(
      child: ResponsiveContent(
        maxWidth: 720,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Search',
              style: GoogleFonts.poppins(
                color: colors.onSurface,
                fontSize: 24,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Start typing to find more places',
              style: GoogleFonts.poppins(
                color: colors.onSurface.withValues(alpha: 0.62),
                fontSize: 13,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 16),
            Container(
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(18),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: TextField(
                controller: _searchController,
                autofocus: true,
                textInputAction: TextInputAction.search,
                onChanged: (value) => setState(() => _query = value),
                style: GoogleFonts.poppins(
                  color: colors.onSurface,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
                decoration: InputDecoration(
                  hintText: 'Search',
                  hintStyle: GoogleFonts.poppins(
                    color: colors.onSurface.withValues(alpha: 0.42),
                    fontSize: 14,
                  ),
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _query.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Clear',
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _query = '');
                          },
                          icon: const Icon(Icons.close_rounded),
                        ),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 17,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            if (query.isEmpty)
              _SearchHint(colors: colors)
            else if (results.isEmpty)
              _NoSearchResults(query: _query, colors: colors)
            else
              ...List.generate(results.length, (index) {
                final place = results[index];
                return Padding(
                  padding: EdgeInsets.only(
                    bottom: index == results.length - 1 ? 0 : 12,
                  ),
                  child: _SearchResultTile(
                    place: place,
                    onTap: () => widget.onOpenDetail(place),
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }
}

class _SearchResultTile extends StatelessWidget {
  const _SearchResultTile({required this.place, required this.onTap});

  final TravelPlace place;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: colors.outline.withValues(alpha: 0.08)),
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Image.network(
                place.imageUrl,
                width: 68,
                height: 68,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(
                  width: 68,
                  height: 68,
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
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.poppins(
                      color: colors.onSurface,
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    place.location,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.poppins(
                      color: colors.onSurface.withValues(alpha: 0.58),
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 7),
                  Row(
                    children: [
                      Icon(
                        place.isPackage
                            ? Icons.card_travel_rounded
                            : Icons.place_rounded,
                        color: const Color(0xFF1877F2),
                        size: 15,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        place.isPackage ? 'Package' : 'Destination',
                        style: GoogleFonts.poppins(
                          color: const Color(0xFF1877F2),
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(width: 10),
                      const Icon(
                        Icons.star_rounded,
                        color: Color(0xFFFFB800),
                        size: 15,
                      ),
                      Text(
                        place.rating.toStringAsFixed(1),
                        style: GoogleFonts.poppins(
                          color: colors.onSurface,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            const Icon(Icons.chevron_right_rounded, color: Color(0xFF94A3B8)),
          ],
        ),
      ),
    );
  }
}

class _SearchHint extends StatelessWidget {
  const _SearchHint({required this.colors});

  final ColorScheme colors;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 72, horizontal: 18),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Text(
        'Start typing to find more places',
        textAlign: TextAlign.center,
        style: GoogleFonts.poppins(
          color: colors.onSurface.withValues(alpha: 0.55),
          fontSize: 13,
          height: 1.45,
        ),
      ),
    );
  }
}

class _NoSearchResults extends StatelessWidget {
  const _NoSearchResults({required this.query, required this.colors});

  final String query;
  final ColorScheme colors;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 72, horizontal: 18),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Text(
        'No places start with "$query".',
        textAlign: TextAlign.center,
        style: GoogleFonts.poppins(
          color: colors.onSurface.withValues(alpha: 0.55),
          fontSize: 13,
          height: 1.45,
        ),
      ),
    );
  }
}

class _ProfileTab extends StatelessWidget {
  const _ProfileTab();

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppStateProvider>();
    final colors = Theme.of(context).colorScheme;

    return SafeArea(
      child: ResponsiveContent(
        maxWidth: 720,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _ProfileHeader(appState: appState),
            const SizedBox(height: 22),
            Text(
              'Settings',
              style: GoogleFonts.poppins(
                color: colors.onSurface,
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 10),
            SettingsOptionTile(
              icon: Icons.dark_mode_outlined,
              title: 'Dark Mode',
              subtitle: appState.isDarkMode
                  ? 'Dark theme active'
                  : 'Light theme active',
              trailing: Switch(
                value: appState.isDarkMode,
                onChanged: (enabled) {
                  appState.setThemeMode(
                    enabled ? ThemeMode.dark : ThemeMode.light,
                  );
                },
              ),
            ),
            SettingsOptionTile(
              icon: Icons.person_outline_rounded,
              title: 'Profile',
              subtitle: '${appState.name} - ${appState.email}',
              onTap: () => _showProfileSheet(context, appState),
            ),
            SettingsOptionTile(
              icon: Icons.notifications_none_rounded,
              title: 'Notifications',
              subtitle: appState.notificationsEnabled
                  ? 'Booking updates and travel alerts'
                  : 'Alerts are paused',
              trailing: Switch(
                value: appState.notificationsEnabled,
                onChanged: (enabled) async {
                  await appState.setNotificationsEnabled(enabled);
                  if (!context.mounted) return;
                  _showMessage(
                    context,
                    enabled
                        ? 'Notifications are enabled'
                        : 'Notifications are turned off',
                  );
                },
              ),
              onTap: () async {
                final enabled = !appState.notificationsEnabled;
                await appState.setNotificationsEnabled(enabled);
                if (!context.mounted) return;
                _showMessage(
                  context,
                  enabled
                      ? 'Notifications are enabled'
                      : 'Notifications are turned off',
                );
              },
            ),
            SettingsOptionTile(
              icon: Icons.logout_rounded,
              title: 'Logout',
              subtitle: 'Return to sign in screen',
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () async {
                await appState.logout();
                if (!context.mounted) return;
                Navigator.pushAndRemoveUntil(
                  context,
                  MaterialPageRoute(builder: (_) => const SignInScreen()),
                  (route) => false,
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  void _showMessage(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message, style: GoogleFonts.poppins())),
    );
  }

  void _showProfileSheet(BuildContext context, AppStateProvider appState) {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ProfileAvatar(
                imagePath: appState.profileImagePath,
                radius: 42,
                showEditBadge: true,
                onTap: () => _pickAndApplyProfileImage(
                  context,
                  appState,
                  closeOnSuccess: true,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                appState.name,
                style: GoogleFonts.playfairDisplay(
                  fontSize: 26,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(appState.email, style: GoogleFonts.poppins()),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => _pickAndApplyProfileImage(
                    context,
                    appState,
                    closeOnSuccess: true,
                  ),
                  icon: const Icon(Icons.photo_library_outlined),
                  label: Text(
                    'Choose Profile Image',
                    style: GoogleFonts.poppins(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({required this.appState});

  final AppStateProvider appState;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          ProfileAvatar(
            imagePath: appState.profileImagePath,
            radius: 34,
            showEditBadge: true,
            onTap: () => _pickAndApplyProfileImage(context, appState),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  appState.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.playfairDisplay(
                    color: colors.onSurface,
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  appState.email,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    color: colors.onSurface.withValues(alpha: 0.62),
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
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

Future<void> _pickAndApplyProfileImage(
  BuildContext context,
  AppStateProvider appState, {
  bool closeOnSuccess = false,
}) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  final imagePath = await ProfileImageService().pickAndSaveProfileImage();

  if (imagePath == null) {
    messenger?.showSnackBar(
      SnackBar(
        content: Text(
          'Could not choose image. Try selecting from Files.',
          style: GoogleFonts.poppins(),
        ),
      ),
    );
    return;
  }

  await appState.updateProfileImage(imagePath);
  messenger?.showSnackBar(
    SnackBar(
      content: Text('Profile image updated', style: GoogleFonts.poppins()),
    ),
  );

  if (closeOnSuccess && context.mounted) {
    Navigator.pop(context);
  }
}

class _EmptyBookmarks extends StatelessWidget {
  const _EmptyBookmarks({required this.colors});

  final ColorScheme colors;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Text(
        'Tap the bookmark icon on any destination to save it here.',
        style: GoogleFonts.poppins(
          color: colors.onSurface.withValues(alpha: 0.65),
          fontSize: 13,
          height: 1.45,
        ),
      ),
    );
  }
}
