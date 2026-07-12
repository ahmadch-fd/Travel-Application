import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:tourism_app/config/admin_config.dart';
import 'package:tourism_app/data/models/booking_message.dart';
import 'package:tourism_app/data/models/travel_place.dart';
import 'package:tourism_app/screens/messages/booking_messages_panel.dart';
import 'package:tourism_app/services/booking_message_read_service.dart';

class AdminPanelScreen extends StatefulWidget {
  const AdminPanelScreen({super.key});

  @override
  State<AdminPanelScreen> createState() => _AdminPanelScreenState();
}

class _AdminPanelScreenState extends State<AdminPanelScreen> {
  final SupabaseClient _supabase = Supabase.instance.client;
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final BookingMessageReadService _readService =
      const BookingMessageReadService();
  RealtimeChannel? _messagesChannel;
  List<TravelPlace> _places = [];
  int _currentSection = 0;
  int _messageBadgeCount = 0;
  bool _isLoading = true;
  bool _isSigningIn = false;
  bool _isAdmin = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadAdminPanel();
  }

  @override
  void dispose() {
    final channel = _messagesChannel;
    if (channel != null) {
      _supabase.removeChannel(channel);
    }
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _loadAdminPanel() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final user = _supabase.auth.currentUser;
      if (user == null) {
        setState(() {
          _isAdmin = false;
          _places = [];
        });
        return;
      }

      final profile = await _supabase
          .from('profiles')
          .select('role')
          .eq('id', user.id)
          .maybeSingle();
      final role = profile?['role']?.toString();
      _isAdmin = role == 'admin' || AdminConfig.isAdminEmail(user.email);

      if (_isAdmin) {
        await _loadPlaces();
        await _loadMessageBadgeCount();
        _subscribeToMessageNotifications();
      }
    } on PostgrestException catch (error) {
      _error = error.message;
    } catch (_) {
      _error = 'Could not load admin panel.';
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _loadPlaces() async {
    final rows = await _supabase
        .from('places')
        .select()
        .order('created_at', ascending: false);
    _places = rows.map<TravelPlace>((row) => TravelPlace.fromMap(row)).toList();
  }

  Future<void> _loadMessageBadgeCount() async {
    final ownerId = _supabase.auth.currentUser?.id;
    if (ownerId == null) {
      _setMessageBadgeCount(0);
      return;
    }

    try {
      final rows = List<Map<String, dynamic>>.from(
        await _supabase
            .from('booking_messages')
            .select()
            .order('created_at', ascending: true),
      );
      final messages = rows
          .map((row) => BookingMessage.fromMap(row))
          .where((message) => message.message.trim().isNotEmpty)
          .toList();
      final readAtByThread = await _readService.load(
        adminMode: true,
        ownerId: ownerId,
      );
      _setMessageBadgeCount(
        unreadBookingMessagesTotal(
          messages,
          adminMode: true,
          readAtByThread: readAtByThread,
        ),
      );
    } catch (_) {
      _setMessageBadgeCount(0);
    }
  }

  void _subscribeToMessageNotifications() {
    if (_messagesChannel != null) return;

    _messagesChannel = _supabase
        .channel('admin-message-notifications-${identityHashCode(this)}')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'booking_messages',
          callback: (_) {
            if (mounted) {
              _loadMessageBadgeCount();
            }
          },
        )
        .subscribe();
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: SafeArea(child: Center(child: CircularProgressIndicator())),
      );
    }

    return _buildContent();
  }

  Widget _buildContent() {
    if (_supabase.auth.currentUser == null) {
      return Scaffold(
        body: SafeArea(
          child: _AdminLogin(
            emailController: _emailController,
            passwordController: _passwordController,
            isLoading: _isSigningIn,
            onSignIn: _signIn,
          ),
        ),
      );
    }

    if (!_isAdmin) {
      return Scaffold(
        body: SafeArea(child: _NotAdminView(onLogout: _logout)),
      );
    }

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1180),
            child: Padding(
              padding: _currentSection == 0
                  ? const EdgeInsets.all(24)
                  : EdgeInsets.zero,
              child: _currentSection == 0
                  ? _buildPlacesSection()
                  : BookingMessagesPanel(
                      adminMode: true,
                      onUnreadCountChanged: _setMessageBadgeCount,
                    ),
            ),
          ),
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentSection,
        onDestinationSelected: (index) {
          setState(() => _currentSection = index);
        },
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.place_outlined),
            selectedIcon: Icon(Icons.place_rounded),
            label: 'Places',
          ),
          NavigationDestination(
            icon: _AdminNavIconWithBadge(
              icon: Icons.chat_bubble_outline_rounded,
              badgeCount: _messageBadgeCount,
            ),
            selectedIcon: _AdminNavIconWithBadge(
              icon: Icons.chat_bubble_rounded,
              badgeCount: _messageBadgeCount,
            ),
            label: 'Messages',
          ),
        ],
      ),
    );
  }

  void _setMessageBadgeCount(int count) {
    if (!mounted || _messageBadgeCount == count) return;
    setState(() => _messageBadgeCount = count);
  }

  Widget _buildPlacesSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _AdminHeader(
          onAdd: () => _showPlaceEditor(),
          onRefresh: _loadAdminPanel,
          onLogout: _logout,
        ),
        if (_error != null) ...[
          const SizedBox(height: 12),
          _StatusBanner(message: _error!, isError: true),
        ],
        const SizedBox(height: 18),
        Expanded(
          child: _places.isEmpty
              ? const _EmptyAdminState()
              : LayoutBuilder(
                  builder: (context, constraints) {
                    if (constraints.maxWidth < 720) {
                      return _PlacesList(
                        places: _places,
                        onEdit: _showPlaceEditor,
                        onDelete: _deletePlace,
                      );
                    }
                    return _PlacesTable(
                      places: _places,
                      onEdit: _showPlaceEditor,
                      onDelete: _deletePlace,
                    );
                  },
                ),
        ),
      ],
    );
  }

  Future<void> _signIn() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text;

    if (email.isEmpty || password.isEmpty) {
      _showMessage('Enter admin email and password.');
      return;
    }

    setState(() => _isSigningIn = true);
    try {
      await _supabase.auth.signInWithPassword(email: email, password: password);
      await _loadAdminPanel();
    } on AuthException catch (error) {
      _showMessage(error.message);
    } finally {
      if (mounted) {
        setState(() => _isSigningIn = false);
      }
    }
  }

  Future<void> _logout() async {
    final channel = _messagesChannel;
    if (channel != null) {
      await _supabase.removeChannel(channel);
      _messagesChannel = null;
    }
    await _supabase.auth.signOut();
    if (!mounted) return;
    setState(() {
      _isAdmin = false;
      _places = [];
      _messageBadgeCount = 0;
    });
  }

  Future<void> _showPlaceEditor([TravelPlace? place]) async {
    final changed = await showDialog<bool>(
      context: context,
      builder: (_) => _PlaceEditorDialog(place: place),
    );
    if (changed == true) {
      await _loadAdminPanel();
    }
  }

  Future<void> _deletePlace(TravelPlace place) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Delete ${place.name}?'),
        content: const Text('This will remove it from the user app.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || place.id == null) return;

    await _supabase.from('places').delete().eq('id', place.id!);
    await _loadAdminPanel();
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }
}

class _AdminNavIconWithBadge extends StatelessWidget {
  const _AdminNavIconWithBadge({required this.icon, required this.badgeCount});

  final IconData icon;
  final int badgeCount;

  @override
  Widget build(BuildContext context) {
    final label = badgeCount > 99 ? '99+' : '$badgeCount';

    return SizedBox(
      width: 34,
      height: 28,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          Icon(icon),
          if (badgeCount > 0)
            Positioned(
              right: -1,
              top: -2,
              child: Container(
                constraints: const BoxConstraints(minWidth: 17),
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                decoration: BoxDecoration(
                  color: const Color(0xFF10B981),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: Colors.white, width: 1.5),
                ),
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.poppins(
                    color: Colors.white,
                    fontSize: 8,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _AdminLogin extends StatelessWidget {
  const _AdminLogin({
    required this.emailController,
    required this.passwordController,
    required this.isLoading,
    required this.onSignIn,
  });

  final TextEditingController emailController;
  final TextEditingController passwordController;
  final bool isLoading;
  final VoidCallback onSignIn;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Admin Panel',
                style: GoogleFonts.playfairDisplay(
                  fontSize: 36,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Sign in with an admin account.',
                style: GoogleFonts.poppins(color: const Color(0xFF64748B)),
              ),
              const SizedBox(height: 24),
              TextField(
                controller: emailController,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Email',
                  prefixIcon: Icon(Icons.email_outlined),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: passwordController,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Password',
                  prefixIcon: Icon(Icons.lock_outline_rounded),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: isLoading ? null : onSignIn,
                icon: isLoading
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.login_rounded),
                label: const Text('Sign In'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AdminHeader extends StatelessWidget {
  const _AdminHeader({
    required this.onAdd,
    required this.onRefresh,
    required this.onLogout,
  });

  final VoidCallback onAdd;
  final VoidCallback onRefresh;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        SizedBox(
          width: 520,
          child: Text(
            'Manage Destinations',
            style: GoogleFonts.playfairDisplay(
              fontSize: 34,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        FilledButton.icon(
          onPressed: onAdd,
          icon: const Icon(Icons.add_rounded),
          label: const Text('Add Place'),
        ),
        OutlinedButton.icon(
          onPressed: onRefresh,
          icon: const Icon(Icons.refresh_rounded),
          label: const Text('Refresh'),
        ),
        OutlinedButton.icon(
          onPressed: onLogout,
          icon: const Icon(Icons.logout_rounded),
          label: const Text('Logout'),
        ),
      ],
    );
  }
}

class _PlacesTable extends StatelessWidget {
  const _PlacesTable({
    required this.places,
    required this.onEdit,
    required this.onDelete,
  });

  final List<TravelPlace> places;
  final ValueChanged<TravelPlace> onEdit;
  final ValueChanged<TravelPlace> onDelete;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: PaginatedDataTable(
        rowsPerPage: places.length < 8 ? places.length.clamp(1, 8).toInt() : 8,
        columns: const [
          DataColumn(label: Text('Name')),
          DataColumn(label: Text('Location')),
          DataColumn(label: Text('Type')),
          DataColumn(label: Text('Price')),
          DataColumn(label: Text('User Rating')),
          DataColumn(label: Text('Actions')),
        ],
        source: _PlacesDataSource(
          places: places,
          onEdit: onEdit,
          onDelete: onDelete,
        ),
      ),
    );
  }
}

class _PlacesList extends StatelessWidget {
  const _PlacesList({
    required this.places,
    required this.onEdit,
    required this.onDelete,
  });

  final List<TravelPlace> places;
  final ValueChanged<TravelPlace> onEdit;
  final ValueChanged<TravelPlace> onDelete;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return ListView.separated(
      itemCount: places.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final place = places[index];
        return Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: colors.outline.withValues(alpha: 0.16)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      place.name,
                      style: GoogleFonts.poppins(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${place.location} | ${place.isPackage ? 'Package' : 'Destination'} | \$${place.price}',
                      style: GoogleFonts.poppins(
                        color: colors.onSurface.withValues(alpha: 0.62),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Edit',
                onPressed: () => onEdit(place),
                icon: const Icon(Icons.edit_outlined),
              ),
              IconButton(
                tooltip: 'Delete',
                onPressed: () => onDelete(place),
                icon: const Icon(Icons.delete_outline_rounded),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _PlacesDataSource extends DataTableSource {
  _PlacesDataSource({
    required this.places,
    required this.onEdit,
    required this.onDelete,
  });

  final List<TravelPlace> places;
  final ValueChanged<TravelPlace> onEdit;
  final ValueChanged<TravelPlace> onDelete;

  @override
  DataRow? getRow(int index) {
    if (index >= places.length) return null;
    final place = places[index];
    return DataRow(
      cells: [
        DataCell(Text(place.name)),
        DataCell(Text(place.location)),
        DataCell(Text(place.isPackage ? 'Package' : 'Destination')),
        DataCell(Text('\$${place.price}')),
        DataCell(Text(place.rating.toStringAsFixed(1))),
        DataCell(
          Row(
            children: [
              IconButton(
                tooltip: 'Edit',
                onPressed: () => onEdit(place),
                icon: const Icon(Icons.edit_outlined),
              ),
              IconButton(
                tooltip: 'Delete',
                onPressed: () => onDelete(place),
                icon: const Icon(Icons.delete_outline_rounded),
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  bool get isRowCountApproximate => false;

  @override
  int get rowCount => places.length;

  @override
  int get selectedRowCount => 0;
}

class _PlaceEditorDialog extends StatefulWidget {
  const _PlaceEditorDialog({this.place});

  final TravelPlace? place;

  @override
  State<_PlaceEditorDialog> createState() => _PlaceEditorDialogState();
}

class _PlaceEditorDialogState extends State<_PlaceEditorDialog> {
  final SupabaseClient _supabase = Supabase.instance.client;
  static const int _galleryImageLimit = 4;
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _locationController = TextEditingController();
  final TextEditingController _imageController = TextEditingController();
  late final List<TextEditingController> _galleryImageControllers;
  final TextEditingController _priceController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();
  List<TourServiceOption> _hotelOptions = [];
  List<TourServiceOption> _flightOptions = [];
  List<TourServiceOption> _taxiOptions = [];
  List<TourServiceOption> _tourOptions = [];
  List<TourServiceOption> _extraServices = [];
  bool _isPackage = false;
  bool _isSaving = false;
  final Set<int> _uploadingImageSlots = {};
  String? _editorMessage;

  @override
  void initState() {
    super.initState();
    _galleryImageControllers = List.generate(
      _galleryImageLimit,
      (_) => TextEditingController(),
    );
    final place = widget.place;
    if (place == null) return;
    _nameController.text = place.name;
    _locationController.text = place.location;
    _imageController.text = place.imageUrl;
    _priceController.text = place.price.toString();
    _descriptionController.text = place.description;
    for (var index = 0; index < place.galleryImages.length; index += 1) {
      if (index >= _galleryImageControllers.length) break;
      _galleryImageControllers[index].text = place.galleryImages[index];
    }
    _hotelOptions = List.of(place.hotelOptions);
    _flightOptions = List.of(place.flightOptions);
    _taxiOptions = List.of(place.taxiOptions);
    _tourOptions = List.of(place.tourOptions);
    _extraServices = List.of(place.extraServices);
    _isPackage = place.isPackage;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _locationController.dispose();
    _imageController.dispose();
    for (final controller in _galleryImageControllers) {
      controller.dispose();
    }
    _priceController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.place == null ? 'Add Place' : 'Edit Place'),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _field(_nameController, 'Name'),
              _field(_locationController, 'Location'),
              _ImageField(
                label: 'Main photo URL',
                controller: _imageController,
                isUploading: _uploadingImageSlots.contains(0),
                onUpload: () => _pickAndUploadImage(_imageController, 0),
              ),
              ...List.generate(_galleryImageControllers.length, (index) {
                final slot = index + 1;
                return _ImageField(
                  label: 'Other photo $slot URL',
                  controller: _galleryImageControllers[index],
                  isUploading: _uploadingImageSlots.contains(slot),
                  onUpload: () => _pickAndUploadImage(
                    _galleryImageControllers[index],
                    slot,
                  ),
                );
              }),
              _field(
                _priceController,
                'Price',
                keyboardType: TextInputType.number,
              ),
              _field(_descriptionController, 'Description', maxLines: 4),
              if (_editorMessage != null) ...[
                _InlineNotice(message: _editorMessage!),
                const SizedBox(height: 12),
              ],
              _ServiceOptionsCard(
                title: 'Aeroplane',
                addLabel: 'Add Aeroplane',
                emptyText: 'No aeroplane prices added.',
                options: _flightOptions,
                icon: Icons.flight_takeoff_rounded,
                primaryLabel: 'Airline',
                detailLabel: 'Type',
                onAdd: () => _addServiceOption(
                  title: 'Add Aeroplane',
                  successLabel: 'Aeroplane',
                  primaryLabel: 'Airline',
                  detailLabel: 'Type',
                  options: _flightOptions,
                ),
                onDelete: (option) =>
                    setState(() => _flightOptions.remove(option)),
              ),
              _ServiceOptionsCard(
                title: 'Taxi',
                addLabel: 'Add Taxi',
                emptyText: 'No taxi prices added.',
                options: _taxiOptions,
                icon: Icons.local_taxi_rounded,
                primaryLabel: 'Taxi',
                detailLabel: 'Type',
                onAdd: () => _addServiceOption(
                  title: 'Add Taxi',
                  successLabel: 'Taxi',
                  primaryLabel: 'Taxi',
                  detailLabel: 'Type',
                  options: _taxiOptions,
                ),
                onDelete: (option) =>
                    setState(() => _taxiOptions.remove(option)),
              ),
              _ServiceOptionsCard(
                title: 'Hotel',
                addLabel: 'Add Hotel',
                emptyText: 'No hotel prices added.',
                options: _hotelOptions,
                icon: Icons.hotel_rounded,
                primaryLabel: 'Hotel',
                detailLabel: 'Type',
                onAdd: () => _addServiceOption(
                  title: 'Add Hotel',
                  successLabel: 'Hotel',
                  primaryLabel: 'Hotel',
                  detailLabel: 'Type',
                  options: _hotelOptions,
                ),
                onDelete: (option) =>
                    setState(() => _hotelOptions.remove(option)),
              ),
              _ServiceOptionsCard(
                title: 'Tour',
                addLabel: 'Add Tour',
                emptyText: 'No tour prices added.',
                options: _tourOptions,
                icon: Icons.explore_rounded,
                primaryLabel: 'Tour',
                detailLabel: 'Type',
                onAdd: () => _addServiceOption(
                  title: 'Add Tour',
                  successLabel: 'Tour',
                  primaryLabel: 'Tour',
                  detailLabel: 'Type',
                  options: _tourOptions,
                ),
                onDelete: (option) =>
                    setState(() => _tourOptions.remove(option)),
              ),
              _ServiceOptionsCard(
                title: 'Other Services',
                addLabel: 'Add Service',
                emptyText: 'No checkbox services added.',
                options: _extraServices,
                icon: Icons.check_box_rounded,
                primaryLabel: 'Service name',
                detailLabel: 'Note',
                onAdd: () => _addServiceOption(
                  title: 'Add Service',
                  successLabel: 'Service',
                  primaryLabel: 'Service name',
                  detailLabel: 'Note',
                  options: _extraServices,
                  detailRequired: false,
                ),
                onDelete: (option) =>
                    setState(() => _extraServices.remove(option)),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Travel package'),
                value: _isPackage,
                onChanged: (value) => setState(() => _isPackage = value),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSaving ? null : () => Navigator.pop(context, false),
          child: const Text('Discard'),
        ),
        FilledButton(
          onPressed: _isSaving ? null : _save,
          child: Text(_isSaving ? 'Saving...' : 'Save Place'),
        ),
      ],
    );
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    TextInputType? keyboardType,
    int maxLines = 1,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: controller,
        keyboardType: keyboardType,
        maxLines: maxLines,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
        ),
      ),
    );
  }

  Future<void> _pickAndUploadImage(
    TextEditingController controller,
    int slot,
  ) async {
    FilePickerResult? result;
    try {
      result = await FilePicker.platform.pickFiles(
        type: FileType.image,
        withData: true,
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open image picker.')),
      );
      return;
    }

    final file = result?.files.single;
    final bytes = file?.bytes;
    if (file == null || bytes == null) return;

    setState(() => _uploadingImageSlots.add(slot));
    try {
      final path = _storagePath(file.name);
      await _supabase.storage
          .from('place-images')
          .uploadBinary(
            path,
            Uint8List.fromList(bytes),
            fileOptions: FileOptions(
              contentType: _contentTypeFor(file.extension),
            ),
          );
      controller.text = _supabase.storage
          .from('place-images')
          .getPublicUrl(path);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Image uploaded.')));
      }
    } on StorageException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(_uploadErrorMessage(error))));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Image upload failed. Check the storage bucket setup.'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _uploadingImageSlots.remove(slot));
      }
    }
  }

  String _storagePath(String fileName) {
    final safeName = fileName.trim().toLowerCase().replaceAll(
      RegExp(r'[^a-z0-9._-]+'),
      '-',
    );
    return 'places/${DateTime.now().millisecondsSinceEpoch}-$safeName';
  }

  String _contentTypeFor(String? extension) {
    switch (extension?.toLowerCase()) {
      case 'png':
        return 'image/png';
      case 'webp':
        return 'image/webp';
      case 'gif':
        return 'image/gif';
      default:
        return 'image/jpeg';
    }
  }

  String _uploadErrorMessage(StorageException error) {
    final message = error.message.toLowerCase();
    if (message.contains('bucket not found') || message.contains('not found')) {
      return 'Run supabase/fix_place_services.sql to create the place-images bucket.';
    }
    if (message.contains('row-level security') ||
        message.contains('unauthorized') ||
        error.statusCode == '403') {
      return 'Storage upload is blocked. Make sure your profile role is admin.';
    }
    return error.message;
  }

  Future<void> _addServiceOption({
    required String title,
    required String successLabel,
    required String primaryLabel,
    required String detailLabel,
    required List<TourServiceOption> options,
    bool detailRequired = true,
  }) async {
    final option = await showDialog<TourServiceOption>(
      context: context,
      builder: (_) => _ServiceOptionDialog(
        title: title,
        primaryLabel: primaryLabel,
        detailLabel: detailLabel,
        detailRequired: detailRequired,
      ),
    );
    if (option == null) return;
    setState(() {
      options.add(option);
      _editorMessage = '$successLabel added. Press Save Place to keep it.';
    });
  }

  Future<void> _save() async {
    final price = int.tryParse(_priceController.text.trim());
    if (_nameController.text.trim().isEmpty ||
        _locationController.text.trim().isEmpty ||
        _imageController.text.trim().isEmpty ||
        price == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Fill all required fields correctly.')),
      );
      return;
    }

    setState(() => _isSaving = true);
    final data = {
      'name': _nameController.text.trim(),
      'location': _locationController.text.trim(),
      'image_url': _imageController.text.trim(),
      'price': price,
      'description': _descriptionController.text.trim(),
      'is_package': _isPackage,
      'gallery_images': _galleryImageControllers
          .map((controller) => controller.text.trim())
          .where((url) => url.isNotEmpty)
          .take(_galleryImageLimit)
          .toList(),
      'hotel_options': _hotelOptions.map((option) => option.toMap()).toList(),
      'flight_options': _flightOptions.map((option) => option.toMap()).toList(),
      'taxi_options': _taxiOptions.map((option) => option.toMap()).toList(),
      'tour_options': _tourOptions.map((option) => option.toMap()).toList(),
      'extra_services': _extraServices.map((option) => option.toMap()).toList(),
      'is_active': true,
    };

    try {
      final id = widget.place?.id;
      if (id == null) {
        await _supabase.from('places').insert(data);
      } else {
        await _supabase.from('places').update(data).eq('id', id);
      }
      if (mounted) Navigator.pop(context, true);
    } on PostgrestException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(_saveErrorMessage(error))));
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  String _saveErrorMessage(PostgrestException error) {
    final message = error.message.toLowerCase();
    if (message.contains('schema cache') ||
        message.contains('hotel_options') ||
        message.contains('flight_options') ||
        message.contains('taxi_options') ||
        message.contains('tour_options') ||
        message.contains('extra_services') ||
        message.contains('gallery_images')) {
      return 'Run supabase/fix_place_services.sql in Supabase, then save again.';
    }
    if (message.contains('row-level security') || error.code == '42501') {
      return 'Your database profile is not admin yet. Run the admin role update SQL.';
    }
    return error.message;
  }
}

class _ImageField extends StatelessWidget {
  const _ImageField({
    required this.label,
    required this.controller,
    required this.isUploading,
    required this.onUpload,
  });

  final String label;
  final TextEditingController controller;
  final bool isUploading;
  final VoidCallback onUpload;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: TextField(
              controller: controller,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
              ).copyWith(labelText: label, border: OutlineInputBorder()),
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            height: 56,
            child: OutlinedButton.icon(
              onPressed: isUploading ? null : onUpload,
              icon: isUploading
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.upload_file_rounded),
              label: Text(isUploading ? 'Uploading' : 'Upload'),
            ),
          ),
        ],
      ),
    );
  }
}

class _InlineNotice extends StatelessWidget {
  const _InlineNotice({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFFEAF2FF),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFBBD2FF)),
      ),
      child: Text(
        message,
        style: GoogleFonts.poppins(
          color: const Color(0xFF365A9A),
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _ServiceOptionsCard extends StatelessWidget {
  const _ServiceOptionsCard({
    required this.title,
    required this.addLabel,
    required this.emptyText,
    required this.options,
    required this.icon,
    required this.primaryLabel,
    required this.detailLabel,
    required this.onAdd,
    required this.onDelete,
  });

  final String title;
  final String addLabel;
  final String emptyText;
  final List<TourServiceOption> options;
  final IconData icon;
  final String primaryLabel;
  final String detailLabel;
  final VoidCallback onAdd;
  final ValueChanged<TourServiceOption> onDelete;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        border: Border.all(color: const Color(0xFFE2E8F0)),
        borderRadius: BorderRadius.circular(8),
      ),
      child: ExpansionTile(
        leading: Icon(icon),
        title: Text(title),
        subtitle: Text(
          '${options.length} item${options.length == 1 ? '' : 's'}',
        ),
        childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        children: [
          if (options.isEmpty)
            Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(
                  emptyText,
                  style: GoogleFonts.poppins(
                    color: const Color(0xFF64748B),
                    fontSize: 12,
                  ),
                ),
              ),
            )
          else
            ...options.map(
              (option) => _ServiceOptionTile(
                option: option,
                primaryLabel: primaryLabel,
                detailLabel: detailLabel,
                onDelete: () => onDelete(option),
              ),
            ),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: onAdd,
              icon: const Icon(Icons.add_rounded),
              label: Text(addLabel),
            ),
          ),
        ],
      ),
    );
  }
}

class _ServiceOptionTile extends StatelessWidget {
  const _ServiceOptionTile({
    required this.option,
    required this.primaryLabel,
    required this.detailLabel,
    required this.onDelete,
  });

  final TourServiceOption option;
  final String primaryLabel;
  final String detailLabel;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final detail = option.subtitle.trim();
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  option.name,
                  style: GoogleFonts.poppins(fontWeight: FontWeight.w700),
                ),
                if (detail.isNotEmpty)
                  Text(
                    '$detailLabel: $detail',
                    style: GoogleFonts.poppins(
                      color: colors.onSurface.withValues(alpha: 0.62),
                      fontSize: 12,
                    ),
                  ),
                Text(
                  '$primaryLabel price: \$${option.price}',
                  style: GoogleFonts.poppins(
                    color: const Color(0xFF1877F2),
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Remove',
            onPressed: onDelete,
            icon: const Icon(Icons.delete_outline_rounded),
          ),
        ],
      ),
    );
  }
}

class _ServiceOptionDialog extends StatefulWidget {
  const _ServiceOptionDialog({
    required this.title,
    required this.primaryLabel,
    required this.detailLabel,
    required this.detailRequired,
  });

  final String title;
  final String primaryLabel;
  final String detailLabel;
  final bool detailRequired;

  @override
  State<_ServiceOptionDialog> createState() => _ServiceOptionDialogState();
}

class _ServiceOptionDialogState extends State<_ServiceOptionDialog> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _detailController = TextEditingController();
  final TextEditingController _priceController = TextEditingController();
  String? _errorMessage;

  @override
  void dispose() {
    _nameController.dispose();
    _detailController.dispose();
    _priceController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _dialogField(_nameController, widget.primaryLabel),
            _dialogField(_detailController, widget.detailLabel),
            _dialogField(
              _priceController,
              'Price',
              keyboardType: TextInputType.number,
            ),
            if (_errorMessage != null)
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  _errorMessage!,
                  style: GoogleFonts.poppins(
                    color: const Color(0xFFE11D48),
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _save, child: const Text('Add')),
      ],
    );
  }

  Widget _dialogField(
    TextEditingController controller,
    String label, {
    TextInputType? keyboardType,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: controller,
        keyboardType: keyboardType,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
        ),
      ),
    );
  }

  void _save() {
    final name = _nameController.text.trim();
    final detail = _detailController.text.trim();
    final price = int.tryParse(_priceController.text.trim());
    if (name.isEmpty ||
        price == null ||
        price < 0 ||
        (widget.detailRequired && detail.isEmpty)) {
      setState(() {
        _errorMessage =
            'Fill ${widget.primaryLabel}, ${widget.detailLabel}, and price correctly.';
      });
      return;
    }
    Navigator.of(
      context,
      rootNavigator: true,
    ).pop(TourServiceOption(name: name, price: price, subtitle: detail));
  }
}

class _NotAdminView extends StatelessWidget {
  const _NotAdminView({required this.onLogout});

  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.admin_panel_settings_outlined, size: 54),
            const SizedBox(height: 12),
            Text(
              'This account is not an admin.',
              style: GoogleFonts.poppins(
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: onLogout,
              icon: const Icon(Icons.logout_rounded),
              label: const Text('Logout'),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyAdminState extends StatelessWidget {
  const _EmptyAdminState();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text(
        'No places yet. Add your first destination or package.',
        style: GoogleFonts.poppins(color: const Color(0xFF64748B)),
      ),
    );
  }
}

class _StatusBanner extends StatelessWidget {
  const _StatusBanner({required this.message, required this.isError});

  final String message;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isError ? const Color(0xFFFFE4E6) : const Color(0xFFDCFCE7),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(message),
    );
  }
}
