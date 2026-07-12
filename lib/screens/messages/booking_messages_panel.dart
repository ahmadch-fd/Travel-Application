import 'dart:io';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:tourism_app/data/models/booking_message.dart';
import 'package:tourism_app/data/models/travel_place.dart';
import 'package:tourism_app/providers/app_state_provider.dart';
import 'package:tourism_app/services/booking_message_read_service.dart';

class BookingMessagesPanel extends StatefulWidget {
  const BookingMessagesPanel({
    super.key,
    this.adminMode = false,
    this.initialPlace,
    this.onUnreadCountChanged,
    this.isActive = true,
  });

  final bool adminMode;
  final TravelPlace? initialPlace;
  final ValueChanged<int>? onUnreadCountChanged;
  final bool isActive;

  @override
  State<BookingMessagesPanel> createState() => _BookingMessagesPanelState();
}

class _BookingMessagesPanelState extends State<BookingMessagesPanel> {
  final SupabaseClient _supabase = Supabase.instance.client;
  final TextEditingController _messageController = TextEditingController();
  final BookingMessageReadService _readService =
      const BookingMessageReadService();
  RealtimeChannel? _messagesChannel;
  static const String _generalChatPlaceName = 'General chat';
  static const Color _primaryColor = Color(0xFF1877F2);
  static const Color _mutedColor = Color(0xFF64748B);
  static const Color _softBlue = Color(0xFFEAF2FF);
  static const Color _pageColor = Color(0xFFF3F7FB);
  static const Color _incomingBubble = Color(0xFFF0F4F8);
  List<BookingMessage> _messages = [];
  Map<String, DateTime> _readAtByThread = {};
  String? _selectedThreadKey;
  bool _isLoading = true;
  bool _isSending = false;
  String _errorTitle = 'Messages unavailable';
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadMessages();
    _subscribeToMessages();
  }

  @override
  void didUpdateWidget(covariant BookingMessagesPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.isActive && widget.isActive) {
      _markSelectedThreadRead().then((_) {
        _notifyUnreadCount();
        if (mounted) setState(() {});
      });
    }
  }

  @override
  void dispose() {
    final channel = _messagesChannel;
    if (channel != null) {
      _supabase.removeChannel(channel);
    }
    _messageController.dispose();
    super.dispose();
  }

  void _subscribeToMessages() {
    _messagesChannel = _supabase
        .channel('booking-messages-panel-${identityHashCode(this)}')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'booking_messages',
          callback: (_) {
            if (mounted) {
              _loadMessages(showLoading: false);
            }
          },
        )
        .subscribe();
  }

  Future<void> _loadMessages({
    bool showLoading = true,
    bool retriedExpiredSession = false,
  }) async {
    if (showLoading) {
      setState(() {
        _isLoading = true;
        _errorTitle = 'Messages unavailable';
        _error = null;
      });
    } else {
      _errorTitle = 'Messages unavailable';
      _error = null;
    }

    try {
      await _loadReadMarkers();
      dynamic query = _supabase.from('booking_messages').select();
      if (!widget.adminMode) {
        final userId = _supabase.auth.currentUser?.id;
        if (userId == null) {
          _messages = [];
          widget.onUnreadCountChanged?.call(0);
          return;
        }
        query = query.eq('user_id', userId);
      }

      final rows = List<Map<String, dynamic>>.from(
        await query.order('created_at', ascending: true),
      );
      _messages = rows
          .map((row) => BookingMessage.fromMap(row))
          .where((BookingMessage message) => message.message.trim().isNotEmpty)
          .toList();
      if (!widget.adminMode) {
        _selectedThreadKey ??=
            _initialThreadKey() ?? _conversationGroups.firstOrNull?.key;
      }
      if (widget.isActive) {
        await _markSelectedThreadRead();
      }
      _notifyUnreadCount();
    } on PostgrestException catch (error) {
      final message = error.message.toLowerCase();
      if (_isExpiredSessionMessage(message) && !retriedExpiredSession) {
        final refreshed = await _refreshExpiredSession();
        if (refreshed) {
          await _loadMessages(showLoading: false, retriedExpiredSession: true);
          return;
        }
      }

      if (_isExpiredSessionMessage(message)) {
        _errorTitle = 'Session expired';
        _error = 'Please sign in again to continue using messages.';
      } else if (message.contains('booking_messages') ||
          message.contains('relation') ||
          message.contains('schema cache')) {
        _errorTitle = 'Messages need setup';
        _error = 'Run supabase/fix_booking_messages.sql in Supabase.';
      } else {
        _errorTitle = 'Messages unavailable';
        _error = error.message;
      }
    } catch (error) {
      _errorTitle = 'Messages unavailable';
      _error = 'Could not load messages: $error';
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _loadReadMarkers() async {
    final ownerId = _supabase.auth.currentUser?.id;
    if (ownerId == null) {
      _readAtByThread = {};
      return;
    }

    _readAtByThread = await _readService.load(
      adminMode: widget.adminMode,
      ownerId: ownerId,
    );
  }

  Future<void> _markSelectedThreadRead() async {
    final key = _selectedThreadKey ?? _initialThreadKey();
    if (key == null) return;
    await _markThreadRead(key);
  }

  Future<void> _markThreadRead(String key) async {
    final ownerId = _supabase.auth.currentUser?.id;
    if (ownerId == null) return;

    final threadMessages = _messages
        .where((message) => _groupKey(message) == key)
        .toList();
    final incomingMessages = threadMessages
        .where((message) => message.isIncomingFor(adminMode: widget.adminMode))
        .toList();
    if (incomingMessages.isEmpty) return;

    incomingMessages.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    final latestIncomingAt = incomingMessages.last.createdAt;
    final previousReadAt = _readAtByThread[key];
    if (previousReadAt != null && !latestIncomingAt.isAfter(previousReadAt)) {
      return;
    }

    _readAtByThread = {..._readAtByThread, key: latestIncomingAt};
    await _readService.save(
      adminMode: widget.adminMode,
      ownerId: ownerId,
      markers: _readAtByThread,
    );
  }

  void _notifyUnreadCount() {
    widget.onUnreadCountChanged?.call(
      unreadBookingMessagesTotal(
        _messages,
        adminMode: widget.adminMode,
        readAtByThread: _readAtByThread,
      ),
    );
  }

  List<_MessageThread> get _conversationGroups {
    final grouped = <String, List<BookingMessage>>{};
    for (final message in _messages) {
      grouped.putIfAbsent(_groupKey(message), () => []).add(message);
    }

    final threads = grouped.entries.map((entry) {
      final messages = entry.value;
      messages.sort((a, b) => a.createdAt.compareTo(b.createdAt));
      return _MessageThread(key: entry.key, messages: messages);
    }).toList();
    threads.sort((a, b) => b.latest.createdAt.compareTo(a.latest.createdAt));
    return threads;
  }

  List<BookingMessage> get _selectedMessages {
    final key = _selectedThreadKey ?? _initialThreadKey();
    if (key == null) return const [];
    return _messages.where((message) => _groupKey(message) == key).toList();
  }

  bool get _canStartGeneralChat =>
      !widget.adminMode && widget.initialPlace == null;

  String _groupKey(BookingMessage message) {
    if (widget.adminMode) return message.userId;
    return message.threadKey;
  }

  String? _initialThreadKey() {
    final place = widget.initialPlace;
    final userId = _supabase.auth.currentUser?.id;
    if (place == null || userId == null) return null;
    return '${place.id ?? place.name}|$userId';
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: _primaryColor),
      );
    }

    if (_error != null) {
      return _MessageEmptyState(
        icon: Icons.error_outline_rounded,
        title: _errorTitle,
        subtitle: _error!,
        onRefresh: _loadMessages,
      );
    }

    final selectedMessages = _selectedMessages;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (_conversationGroups.isEmpty &&
        widget.initialPlace == null &&
        widget.adminMode) {
      return _MessageEmptyState(
        icon: Icons.chat_bubble_outline_rounded,
        title: 'No messages yet',
        subtitle: 'Customer booking messages will appear here.',
        onRefresh: _loadMessages,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: isDark
                  ? Theme.of(context).scaffoldBackgroundColor
                  : _pageColor,
              borderRadius: BorderRadius.circular(0),
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final isWide = constraints.maxWidth >= 720;
                final fullBleed = !isWide;

                return Padding(
                  padding: fullBleed
                      ? EdgeInsets.zero
                      : const EdgeInsets.all(8),
                  child: Builder(
                    builder: (context) {
                      if (isWide) {
                        return Row(
                          children: [
                            SizedBox(width: 330, child: _buildThreadList()),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _buildConversation(
                                selectedMessages,
                                showBackButton: false,
                              ),
                            ),
                          ],
                        );
                      }

                      if (widget.adminMode && selectedMessages.isEmpty) {
                        return _buildThreadList();
                      }

                      if (selectedMessages.isEmpty &&
                          widget.initialPlace == null &&
                          widget.adminMode) {
                        return _buildThreadList();
                      }
                      return _buildConversation(
                        selectedMessages,
                        showBackButton: widget.adminMode,
                        fullBleed: fullBleed,
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildThreadList() {
    final colors = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final threads = _conversationGroups;
    if (threads.isEmpty) {
      return _MessageEmptyState(
        icon: Icons.chat_bubble_outline_rounded,
        title: widget.adminMode ? 'No clients yet' : 'Start this thread',
        subtitle: widget.adminMode
            ? 'Client messages will appear here after they send one.'
            : 'Send your first message about this package.',
        onRefresh: _loadMessages,
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(4),
      itemCount: threads.length,
      separatorBuilder: (_, __) => widget.adminMode
          ? Divider(
              height: 1,
              indent: 72,
              color: colors.outline.withValues(alpha: 0.16),
            )
          : const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final thread = threads[index];
        final latest = thread.latest;
        final isSelected = thread.key == _selectedThreadKey;
        final unreadCount = unreadBookingMessagesCount(
          thread.messages,
          adminMode: widget.adminMode,
          readAtByThread: _readAtByThread,
        );
        return InkWell(
          onTap: () async {
            setState(() {
              _selectedThreadKey = thread.key;
              _messageController.clear();
            });
            await _markThreadRead(thread.key);
            _notifyUnreadCount();
            if (mounted) setState(() {});
          },
          borderRadius: BorderRadius.circular(widget.adminMode ? 0 : 20),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: EdgeInsets.symmetric(
              horizontal: widget.adminMode ? 8 : 12,
              vertical: widget.adminMode ? 10 : 12,
            ),
            decoration: BoxDecoration(
              color: widget.adminMode
                  ? colors.surface
                  : (isSelected
                        ? colors.surface
                        : colors.surface.withValues(alpha: isDark ? 0.55 : 0.7)),
              borderRadius: BorderRadius.circular(widget.adminMode ? 0 : 20),
              border: Border.all(
                color: widget.adminMode
                    ? Colors.transparent
                    : (isSelected
                          ? _primaryColor.withValues(alpha: 0.28)
                          : colors.outline.withValues(alpha: 0.08)),
              ),
              boxShadow: isSelected
                  ? [
                      BoxShadow(
                        color: _primaryColor.withValues(alpha: 0.10),
                        blurRadius: 18,
                        offset: const Offset(0, 8),
                      ),
                    ]
                  : null,
            ),
            child: Row(
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    CircleAvatar(
                      radius: widget.adminMode ? 27 : 24,
                      backgroundImage: _profileImageProvider(
                        latest.userProfileImage,
                      ),
                    ),
                    Positioned(
                      right: -1,
                      bottom: -1,
                      child: Container(
                        width: 13,
                        height: 13,
                        decoration: BoxDecoration(
                          color: latest.isAdmin
                              ? const Color(0xFF22C55E)
                              : _primaryColor,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                      ),
                    ),
                  ],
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
                              widget.adminMode
                                  ? _clientTitle(latest)
                                  : latest.placeName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.poppins(
                                color: colors.onSurface,
                                fontSize: widget.adminMode ? 15 : 14,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            _shortDate(latest.createdAt),
                            style: GoogleFonts.poppins(
                              color: unreadCount > 0
                                  ? const Color(0xFF10B981)
                                  : colors.onSurface.withValues(alpha: 0.58),
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Text(
                        widget.adminMode ? latest.userEmail : latest.location,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.poppins(
                          color: widget.adminMode
                              ? colors.onSurface.withValues(alpha: 0.58)
                              : _primaryColor,
                          fontSize: widget.adminMode ? 12 : 10,
                          fontWeight: widget.adminMode
                              ? FontWeight.w500
                              : FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          if (latest.isAdmin) ...[
                            const Icon(
                              Icons.done_all_rounded,
                              color: _primaryColor,
                              size: 14,
                            ),
                            const SizedBox(width: 3),
                          ],
                          Expanded(
                            child: Text(
                              latest.message,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.poppins(
                                color: colors.onSurface.withValues(alpha: 0.58),
                                fontSize: widget.adminMode ? 13 : 12,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                if (unreadCount > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF10B981),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '$unreadCount',
                      style: GoogleFonts.poppins(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildConversation(
    List<BookingMessage> messages, {
    required bool showBackButton,
    bool fullBleed = false,
  }) {
    final colors = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final place = widget.initialPlace;
    final hasThreadContext =
        messages.isNotEmpty || place != null || _canStartGeneralChat;

    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(fullBleed ? 0 : 26),
        border: Border.all(color: colors.outline.withValues(alpha: 0.08)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F172A).withValues(alpha: 0.08),
            blurRadius: 28,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: Column(
        children: [
          if (widget.adminMode && messages.isNotEmpty)
            _buildAdminChatHeader(
              messages.first,
              showBackButton,
              fullBleed: fullBleed,
            ),
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF0F172A) : const Color(0xFFFAFCFF),
                border: Border(
                  bottom: BorderSide(
                    color: colors.outline.withValues(alpha: 0.16),
                  ),
                ),
              ),
              child: messages.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 28),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.chat_bubble_outline_rounded,
                              color: _mutedColor,
                              size: 44,
                            ),
                            const SizedBox(height: 14),
                            Text(
                              hasThreadContext
                                  ? 'No messages yet'
                                  : 'Select a conversation to start chatting.',
                              textAlign: TextAlign.center,
                              style: GoogleFonts.poppins(
                                color: colors.onSurface,
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            if (hasThreadContext) ...[
                              const SizedBox(height: 8),
                              Text(
                                'Write your message below and the admin will reply here.',
                                textAlign: TextAlign.center,
                                style: GoogleFonts.poppins(
                                  color: colors.onSurface.withValues(alpha: 0.62),
                                  fontSize: 14,
                                  height: 1.4,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(14, 16, 14, 16),
                      itemCount: messages.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 14),
                      itemBuilder: (context, index) {
                        final message = messages[index];
                        final alignRight = widget.adminMode
                            ? message.isAdmin
                            : !message.isAdmin;
                        return Align(
                          alignment: alignRight
                              ? Alignment.centerRight
                              : Alignment.centerLeft,
                          child: Column(
                            crossAxisAlignment: alignRight
                                ? CrossAxisAlignment.end
                                : CrossAxisAlignment.start,
                            children: [
                              Container(
                                constraints: const BoxConstraints(
                                  maxWidth: 420,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 12,
                                ),
                                decoration: BoxDecoration(
                                  color: alignRight
                                      ? _primaryColor
                                      : (isDark
                                            ? const Color(0xFF1F2937)
                                            : _incomingBubble),
                                  borderRadius: BorderRadius.only(
                                    topLeft: const Radius.circular(20),
                                    topRight: const Radius.circular(20),
                                    bottomLeft: Radius.circular(
                                      alignRight ? 20 : 6,
                                    ),
                                    bottomRight: Radius.circular(
                                      alignRight ? 6 : 20,
                                    ),
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color:
                                          (alignRight
                                                  ? _primaryColor
                                                  : const Color(0xFF94A3B8))
                                              .withValues(alpha: 0.12),
                                      blurRadius: 14,
                                      offset: const Offset(0, 8),
                                    ),
                                  ],
                                ),
                                child: Text(
                                  message.message,
                                  style: GoogleFonts.poppins(
                                    color: alignRight
                                        ? Colors.white
                                        : colors.onSurface,
                                    fontSize: 14,
                                    height: 1.35,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${message.isAdmin ? 'Admin' : message.userName} • ${_shortTime(message.createdAt)}',
                                style: GoogleFonts.poppins(
                                  color: colors.onSurface.withValues(alpha: 0.58),
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ),
          if (hasThreadContext) _buildComposer(),
        ],
      ),
    );
  }

  Widget _buildComposer() {
    final colors = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.all(12),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: colors.outline.withValues(alpha: 0.16)),
          boxShadow: [
            BoxShadow(
              color: _primaryColor.withValues(alpha: 0.08),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Row(
          children: [
            Icon(
              Icons.edit_note_rounded,
              color: colors.onSurface.withValues(alpha: 0.58),
              size: 22,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: _messageController,
                minLines: 1,
                maxLines: 3,
                style: GoogleFonts.poppins(color: colors.onSurface),
                decoration: InputDecoration(
                  hintText: 'Type a message',
                  hintStyle: GoogleFonts.poppins(
                    color: colors.onSurface.withValues(alpha: 0.58),
                    fontSize: 14,
                  ),
                  border: InputBorder.none,
                ),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 52,
              height: 52,
              child: IconButton.filled(
                style: IconButton.styleFrom(
                  backgroundColor: _primaryColor,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: const Color(0xFFCBD5E1),
                ),
                onPressed: _isSending ? null : _sendMessage,
                icon: _isSending
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.send_rounded),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAdminChatHeader(
    BookingMessage message,
    bool showBackButton, {
    required bool fullBleed,
  }) {
    final colors = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.fromLTRB(8, 10, 12, 10),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(fullBleed ? 0 : 26),
        ),
        border: Border(
          bottom: BorderSide(color: colors.outline.withValues(alpha: 0.16)),
        ),
      ),
      child: Row(
        children: [
          if (showBackButton)
            IconButton(
              tooltip: 'Back to clients',
              onPressed: () {
                setState(() {
                  _selectedThreadKey = null;
                  _messageController.clear();
                });
              },
              icon: const Icon(Icons.arrow_back_rounded),
            ),
          CircleAvatar(
            radius: 24,
            backgroundImage: _profileImageProvider(message.userProfileImage),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _clientTitle(message),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    color: colors.onSurface,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  message.userEmail,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    color: _mutedColor,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          IconButton(
            tooltip: 'Refresh',
            onPressed: _loadMessages,
            style: IconButton.styleFrom(
              backgroundColor: _softBlue,
              foregroundColor: _primaryColor,
            ),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
    );
  }

  Future<void> _sendMessage({bool retriedExpiredSession = false}) async {
    final text = _messageController.text.trim();
    if (text.isEmpty) return;

    final user = _supabase.auth.currentUser;
    if (user == null) return;

    final appState = context.read<AppStateProvider>();
    final selectedMessages = _selectedMessages;
    final seedMessage = selectedMessages.firstOrNull;
    final place = widget.initialPlace;
    if (seedMessage == null && place == null && !_canStartGeneralChat) return;

    if (!retriedExpiredSession) {
      setState(() => _isSending = true);
    }
    try {
      await _supabase.from('booking_messages').insert({
        'place_id': seedMessage?.placeId ?? place?.id,
        'place_name':
            seedMessage?.placeName ?? place?.name ?? _generalChatPlaceName,
        'location': seedMessage?.location ?? place?.location ?? '',
        'user_id': widget.adminMode ? seedMessage?.userId : user.id,
        'user_email': widget.adminMode
            ? seedMessage?.userEmail
            : (user.email ?? appState.email),
        'user_name': widget.adminMode ? seedMessage?.userName : appState.name,
        'user_profile_image': widget.adminMode
            ? seedMessage?.userProfileImage
            : appState.profileImagePath,
        'sender': widget.adminMode ? 'admin' : 'user',
        'message': text,
      });
      _messageController.clear();
      _selectedThreadKey ??=
          _initialThreadKey() ?? '$_generalChatPlaceName|${user.id}';
      await _loadMessages();
    } on PostgrestException catch (error) {
      if (_isExpiredSessionMessage(error.message) && !retriedExpiredSession) {
        final refreshed = await _refreshExpiredSession();
        if (refreshed) {
          await _sendMessage(retriedExpiredSession: true);
          return;
        }
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _isExpiredSessionMessage(error.message)
                ? 'Session expired. Please sign in again.'
                : error.message,
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isSending = false);
      }
    }
  }

  bool _isExpiredSessionMessage(String message) {
    final lowerMessage = message.toLowerCase();
    return lowerMessage.contains('jwt expired') ||
        lowerMessage.contains('invalid jwt') ||
        lowerMessage.contains('invalid token') ||
        lowerMessage.contains('refresh token');
  }

  Future<bool> _refreshExpiredSession() async {
    try {
      final response = await _supabase.auth.refreshSession();
      return response.session != null;
    } on AuthException {
      return false;
    } catch (_) {
      return false;
    }
  }

  ImageProvider _profileImageProvider(String imagePath) {
    final path = imagePath.trim();
    if (path.startsWith('http://') || path.startsWith('https://')) {
      return NetworkImage(path);
    }
    final uri = Uri.tryParse(path);
    final file = uri?.scheme == 'file' ? File.fromUri(uri!) : File(path);
    if (file.existsSync()) return FileImage(file);
    return const NetworkImage(
      'https://images.unsplash.com/photo-1500648767791-00dcc994a43e?auto=format&fit=crop&w=200&q=80',
    );
  }

  String _clientTitle(BookingMessage message) {
    final name = message.userName.trim();
    if (name.isNotEmpty && name.toLowerCase() != 'traveler') return name;
    return message.userEmail;
  }

  String _shortDate(DateTime date) {
    final now = DateTime.now();
    if (date.year == now.year &&
        date.month == now.month &&
        date.day == now.day) {
      return _shortTime(date);
    }
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}';
  }

  String _shortTime(DateTime date) {
    final hour = date.hour > 12
        ? date.hour - 12
        : (date.hour == 0 ? 12 : date.hour);
    final minute = date.minute.toString().padLeft(2, '0');
    final suffix = date.hour >= 12 ? 'PM' : 'AM';
    return '$hour:$minute $suffix';
  }
}

class _MessageThread {
  const _MessageThread({required this.key, required this.messages});

  final String key;
  final List<BookingMessage> messages;

  BookingMessage get latest => messages.last;
}

class _MessageEmptyState extends StatelessWidget {
  const _MessageEmptyState({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onRefresh,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 46, color: const Color(0xFF64748B)),
            const SizedBox(height: 12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                color: const Color(0xFF64748B),
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: onRefresh,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Refresh'),
            ),
          ],
        ),
      ),
    );
  }
}
