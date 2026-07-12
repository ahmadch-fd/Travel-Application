import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:tourism_app/custom_widgets/destination_card.dart';
import 'package:tourism_app/custom_widgets/package_grid_card.dart';
import 'package:tourism_app/data/models/travel_place.dart';
import 'package:tourism_app/screens/home/place_detail_screen.dart';

class ViewAllScreen extends StatelessWidget {
  const ViewAllScreen({
    super.key,
    required this.title,
    required this.places,
    required this.showGrid,
  });

  final String title;
  final List<TravelPlace> places;
  final bool showGrid;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          title,
          style: GoogleFonts.playfairDisplay(
            color: colors.onSurface,
            fontSize: 24,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      body: showGrid ? _buildGrid(context) : _buildList(context),
    );
  }

  Widget _buildGrid(BuildContext context) {
    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
      itemCount: places.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        childAspectRatio: 0.78,
        crossAxisSpacing: 14,
        mainAxisSpacing: 14,
      ),
      itemBuilder: (context, index) {
        final place = places[index];
        return PackageGridCard(
          place: place,
          onTap: () => _openDetail(context, place),
        );
      },
    );
  }

  Widget _buildList(BuildContext context) {
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
      itemCount: places.length,
      separatorBuilder: (_, __) => const SizedBox(height: 16),
      itemBuilder: (context, index) {
        final place = places[index];
        return DestinationCard(
          place: place,
          width: double.infinity,
          onTap: () => _openDetail(context, place),
        );
      },
    );
  }

  void _openDetail(BuildContext context, TravelPlace place) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => PlaceDetailScreen(place: place)),
    );
  }
}
