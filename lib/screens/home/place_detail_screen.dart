import 'dart:io';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:tourism_app/data/models/travel_place.dart';
import 'package:tourism_app/providers/app_state_provider.dart';
import 'package:tourism_app/screens/home/booking_screen.dart';

class PlaceDetailScreen extends StatefulWidget {
  const PlaceDetailScreen({super.key, required this.place});

  final TravelPlace place;

  @override
  State<PlaceDetailScreen> createState() => _PlaceDetailScreenState();
}

class _PlaceDetailScreenState extends State<PlaceDetailScreen> {
  bool _isExpanded = false;
  int _selectedImageIndex = 0;

  static const Color _primaryColor = Color(0xFF1877F2);
  static const Color _orangeColor = Color(0xFFFF7029);

  TravelPlace get place => widget.place;

  List<String> get _placeImages {
    final images = <String>[
      place.imageUrl,
      ...place.galleryImages,
    ].where((url) => url.trim().isNotEmpty).toList();
    return images.toSet().toList();
  }

  String get _selectedImageUrl {
    final images = _placeImages;
    if (images.isEmpty) return '';
    final index = _selectedImageIndex.clamp(0, images.length - 1);
    return images[index];
  }

  String get _aboutText =>
      '${place.description} You will get a complete travel package with comfortable transport, helpful guidance, selected photo spots, and enough free time to enjoy the journey at your own pace.';

  ImageProvider _profileImageProvider(String imagePath) {
    final path = imagePath.trim();
    if (path.startsWith('http://') || path.startsWith('https://')) {
      return NetworkImage(path);
    }

    final uri = Uri.tryParse(path);
    final file = uri?.scheme == 'file' ? File.fromUri(uri!) : File(path);
    if (file.existsSync()) {
      return FileImage(file);
    }

    return const NetworkImage(
      'https://images.unsplash.com/photo-1500648767791-00dcc994a43e?auto=format&fit=crop&w=200&q=80',
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return SafeArea(
      child: Scaffold(
        body: Stack(
          children: [
            SingleChildScrollView(
              padding: const EdgeInsets.only(bottom: 118),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildHero(context),
                  Transform.translate(
                    offset: const Offset(0, -28),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.fromLTRB(20, 22, 20, 24),
                      decoration: BoxDecoration(
                        color: colors.surface,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(28),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildTitleRow(),
                          const SizedBox(height: 10),
                          _buildInfoRow(),
                          const SizedBox(height: 18),
                          _buildGuestsAndPreviews(),
                          const SizedBox(height: 24),
                          _buildAbout(),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            _buildBottomButton(),
          ],
        ),
      ),
    );
  }

  Widget _buildHero(BuildContext context) {
    final isBookmarked = context.watch<AppStateProvider>().isBookmarked(place);

    return SizedBox(
      height: 360,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.network(
            _selectedImageUrl,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => Container(
              color: const Color(0xFFEAF2FF),
              child: const Icon(
                Icons.travel_explore_rounded,
                color: _primaryColor,
                size: 80,
              ),
            ),
          ),
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.black.withValues(alpha: 0.22),
                  Colors.transparent,
                  Colors.black.withValues(alpha: 0.08),
                ],
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 280, left: 20, right: 20),
              child: Row(
                children: [
                  _RoundIconButton(
                    icon: Icons.arrow_back_ios_new_rounded,
                    onTap: () => Navigator.maybePop(context),
                  ),
                  const Spacer(),
                  Text(
                    'Details',
                    style: GoogleFonts.poppins(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const Spacer(),
                  _RoundIconButton(
                    icon: isBookmarked
                        ? Icons.bookmark_rounded
                        : Icons.bookmark_border_rounded,
                    onTap: _toggleBookmark,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTitleRow() {
    final colors = Theme.of(context).colorScheme;
    final ratingSummary = context.watch<AppStateProvider>().ratingSummaryFor(
      place,
    );

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                place.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.playfairDisplay(
                  color: colors.onSurface,
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  height: 1.15,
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
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
        if (ratingSummary != null) ...[
          const SizedBox(width: 14),
          Container(
            height: 46,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF7E6),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.star_rounded,
                  color: Color(0xFFFFB800),
                  size: 20,
                ),
                const SizedBox(width: 4),
                Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      ratingSummary.average.toStringAsFixed(1),
                      style: GoogleFonts.poppins(
                        color: const Color(0xFF111827),
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        height: 1.1,
                      ),
                    ),
                    Text(
                      '${ratingSummary.count} '
                      '${ratingSummary.count == 1 ? 'rating' : 'ratings'}',
                      style: GoogleFonts.poppins(
                        color: const Color(0xFF6B7280),
                        fontSize: 9,
                        fontWeight: FontWeight.w600,
                        height: 1.2,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildInfoRow() {
    final colors = Theme.of(context).colorScheme;

    return Row(
      children: [
        _InfoPill(
          icon: Icons.location_on_outlined,
          label: place.location.split(',').first,
        ),
        const SizedBox(width: 12),
        const Spacer(),
        Text(
          '\$${place.price}',
          style: GoogleFonts.poppins(
            color: _primaryColor,
            fontSize: 13,
            fontWeight: FontWeight.w800,
          ),
        ),
        Text(
          '/Person',
          style: GoogleFonts.poppins(
            color: colors.onSurface.withValues(alpha: 0.62),
            fontSize: 11,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _buildGuestsAndPreviews() {
    final images = _placeImages;
    final previewCount = images.length.clamp(0, 5);
    final bookedProfileImages = context
        .watch<AppStateProvider>()
        .bookedProfileImagesFor(place);
    return Row(
      children: [
        if (bookedProfileImages.isNotEmpty)
          SizedBox(
            width: 86,
            height: 34,
            child: Stack(
              children: List.generate(bookedProfileImages.length, (index) {
                return Positioned(
                  left: index * 18,
                  child: CircleAvatar(
                    radius: 17,
                    backgroundColor: Colors.white,
                    child: CircleAvatar(
                      radius: 15,
                      backgroundImage: _profileImageProvider(
                        bookedProfileImages[index],
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
        if (bookedProfileImages.isNotEmpty) const SizedBox(width: 12),
        Expanded(
          child: SizedBox(
            height: 46,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              reverse: true,
              itemCount: previewCount,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, reversedIndex) {
                final index = previewCount - reversedIndex - 1;
                final isSelected = index == _selectedImageIndex;
                return InkWell(
                  onTap: () => setState(() => _selectedImageIndex = index),
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: EdgeInsets.all(isSelected ? 2 : 0),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      border: isSelected
                          ? Border.all(color: _primaryColor, width: 2)
                          : null,
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Image.network(
                        images[index],
                        width: 42,
                        height: 42,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Container(
                          width: 42,
                          height: 42,
                          color: const Color(0xFFEAF2FF),
                          child: const Icon(
                            Icons.image_outlined,
                            color: _primaryColor,
                            size: 18,
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildAbout() {
    final colors = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'About Destination',
          style: GoogleFonts.poppins(
            color: colors.onSurface,
            fontSize: 15,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 10),
        RichText(
          text: TextSpan(
            style: GoogleFonts.poppins(
              color: colors.onSurface.withValues(alpha: 0.68),
              fontSize: 12.5,
              height: 1.55,
              fontWeight: FontWeight.w500,
            ),
            children: [
              TextSpan(
                text: _isExpanded
                    ? _aboutText
                    : '${_aboutText.substring(0, 150)}...',
              ),
              WidgetSpan(
                alignment: PlaceholderAlignment.baseline,
                baseline: TextBaseline.alphabetic,
                child: GestureDetector(
                  onTap: () => setState(() => _isExpanded = !_isExpanded),
                  child: Text(
                    _isExpanded ? ' Read Less' : ' Read More',
                    style: GoogleFonts.poppins(
                      color: _orangeColor,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildBottomButton() {
    final colors = Theme.of(context).colorScheme;

    return Positioned(
      left: 20,
      right: 20,
      bottom: 22,
      child: SafeArea(
        top: false,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(18),
          ),
          child: SizedBox(
            height: 58,
            child: ElevatedButton(
              onPressed: _bookNow,
              style: ElevatedButton.styleFrom(
                backgroundColor: _primaryColor,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: Text(
                'Book Now',
                style: GoogleFonts.poppins(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _toggleBookmark() {
    final appState = context.read<AppStateProvider>();
    appState.toggleBookmark(place);
    final isBookmarked = appState.isBookmarked(place);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          isBookmarked ? 'Saved to bookmarks' : 'Removed from bookmarks',
          style: GoogleFonts.poppins(),
        ),
      ),
    );
  }

  void _bookNow() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => BookingScreen(place: place)),
    );
  }
}

class _RoundIconButton extends StatelessWidget {
  const _RoundIconButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.24),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, color: Colors.white, size: 19),
      ),
    );
  }
}

class _InfoPill extends StatelessWidget {
  const _InfoPill({
    required this.icon,
    required this.label,
  });

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final content = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: colors.onSurface.withValues(alpha: 0.58), size: 15),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.poppins(
              color: colors.onSurface.withValues(alpha: 0.62),
              fontSize: 11,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );

    return Flexible(child: content);
  }
}
