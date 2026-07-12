class BookingMessage {
  const BookingMessage({
    required this.id,
    required this.placeName,
    required this.location,
    required this.userId,
    required this.userEmail,
    required this.userName,
    required this.userProfileImage,
    required this.sender,
    required this.message,
    required this.createdAt,
    this.placeId,
  });

  final String id;
  final String? placeId;
  final String placeName;
  final String location;
  final String userId;
  final String userEmail;
  final String userName;
  final String userProfileImage;
  final String sender;
  final String message;
  final DateTime createdAt;

  bool get isAdmin => sender == 'admin';

  String get threadKey => '${placeId ?? placeName}|$userId';

  String notificationThreadKey({required bool adminMode}) {
    return adminMode ? userId : threadKey;
  }

  bool isIncomingFor({required bool adminMode}) {
    return adminMode ? !isAdmin : isAdmin;
  }

  factory BookingMessage.fromMap(Map<String, dynamic> map) {
    return BookingMessage(
      id: map['id']?.toString() ?? '',
      placeId: map['place_id']?.toString(),
      placeName: map['place_name']?.toString() ?? '',
      location: map['location']?.toString() ?? '',
      userId: map['user_id']?.toString() ?? '',
      userEmail: map['user_email']?.toString() ?? '',
      userName: map['user_name']?.toString() ?? 'Traveler',
      userProfileImage: map['user_profile_image']?.toString() ?? '',
      sender: map['sender']?.toString() ?? 'user',
      message: map['message']?.toString() ?? '',
      createdAt:
          DateTime.tryParse(map['created_at']?.toString() ?? '') ??
          DateTime.now(),
    );
  }
}

int unreadBookingMessagesCount(
  Iterable<BookingMessage> messages, {
  required bool adminMode,
  Map<String, DateTime> readAtByThread = const {},
}) {
  final sortedMessages = messages.toList()
    ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
  if (sortedMessages.isEmpty) return 0;

  final lastOwnMessageIndex = sortedMessages.lastIndexWhere(
    (message) => !message.isIncomingFor(adminMode: adminMode),
  );
  final threadKey = sortedMessages.first.notificationThreadKey(
    adminMode: adminMode,
  );
  final readAt = readAtByThread[threadKey];
  final lastOwnMessageAt = lastOwnMessageIndex == -1
      ? null
      : sortedMessages[lastOwnMessageIndex].createdAt;
  final readBoundary = _latestDate(lastOwnMessageAt, readAt);

  return sortedMessages
      .where((message) => message.isIncomingFor(adminMode: adminMode))
      .where((message) {
        if (readBoundary == null) return true;
        return message.createdAt.isAfter(readBoundary);
      })
      .length;
}

int unreadBookingMessagesTotal(
  Iterable<BookingMessage> messages, {
  required bool adminMode,
  Map<String, DateTime> readAtByThread = const {},
}) {
  final grouped = <String, List<BookingMessage>>{};
  for (final message in messages) {
    grouped
        .putIfAbsent(
          message.notificationThreadKey(adminMode: adminMode),
          () => [],
        )
        .add(message);
  }

  return grouped.values.fold<int>(
    0,
    (total, threadMessages) =>
        total +
        unreadBookingMessagesCount(
          threadMessages,
          adminMode: adminMode,
          readAtByThread: readAtByThread,
        ),
  );
}

DateTime? _latestDate(DateTime? first, DateTime? second) {
  if (first == null) return second;
  if (second == null) return first;
  return first.isAfter(second) ? first : second;
}
