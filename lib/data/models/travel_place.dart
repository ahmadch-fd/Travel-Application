class TravelPlace {
  const TravelPlace({
    this.id,
    required this.name,
    required this.location,
    required this.imageUrl,
    required this.rating,
    required this.price,
    required this.description,
    this.isPackage = false,
    this.galleryImages = const [],
    this.hotelOptions = const [],
    this.flightOptions = const [],
    this.taxiOptions = const [],
    this.tourOptions = const [],
    this.extraServices = const [],
  });

  final String? id;
  final String name;
  final String location;
  final String imageUrl;
  final double rating;
  final int price;
  final String description;
  final bool isPackage;
  final List<String> galleryImages;
  final List<TourServiceOption> hotelOptions;
  final List<TourServiceOption> flightOptions;
  final List<TourServiceOption> taxiOptions;
  final List<TourServiceOption> tourOptions;
  final List<TourServiceOption> extraServices;

  factory TravelPlace.fromMap(Map<String, dynamic> map) {
    return TravelPlace(
      id: map['id']?.toString(),
      name: map['name']?.toString() ?? '',
      location: map['location']?.toString() ?? '',
      imageUrl: map['image_url']?.toString() ?? '',
      rating: (map['rating'] as num?)?.toDouble() ?? 0,
      price: (map['price'] as num?)?.toInt() ?? 0,
      description: map['description']?.toString() ?? '',
      isPackage: map['is_package'] == true,
      galleryImages: _stringListFromJson(map['gallery_images']),
      hotelOptions: TourServiceOption.listFromJson(map['hotel_options']),
      flightOptions: TourServiceOption.listFromJson(map['flight_options']),
      taxiOptions: TourServiceOption.listFromJson(map['taxi_options']),
      tourOptions: TourServiceOption.listFromJson(map['tour_options']),
      extraServices: TourServiceOption.listFromJson(map['extra_services']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'location': location,
      'image_url': imageUrl,
      'rating': rating,
      'price': price,
      'description': description,
      'is_package': isPackage,
      'gallery_images': galleryImages,
      'hotel_options': hotelOptions.map((option) => option.toMap()).toList(),
      'flight_options': flightOptions.map((option) => option.toMap()).toList(),
      'taxi_options': taxiOptions.map((option) => option.toMap()).toList(),
      'tour_options': tourOptions.map((option) => option.toMap()).toList(),
      'extra_services': extraServices.map((option) => option.toMap()).toList(),
    };
  }

  static List<String> _stringListFromJson(dynamic value) {
    if (value is! List) return const [];
    return value
        .map((item) => item?.toString().trim() ?? '')
        .where((item) => item.isNotEmpty)
        .toList();
  }
}

class TourServiceOption {
  const TourServiceOption({
    required this.name,
    required this.price,
    this.subtitle = '',
  });

  final String name;
  final int price;
  final String subtitle;

  factory TourServiceOption.fromMap(Map<String, dynamic> map) {
    return TourServiceOption(
      name: map['name']?.toString() ?? '',
      price: (map['price'] as num?)?.toInt() ?? 0,
      subtitle: map['subtitle']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toMap() {
    return {'name': name, 'price': price, 'subtitle': subtitle};
  }

  static List<TourServiceOption> listFromJson(dynamic value) {
    if (value is! List) return const [];
    return value
        .whereType<Map>()
        .map(
          (item) => TourServiceOption.fromMap(Map<String, dynamic>.from(item)),
        )
        .where((option) => option.name.trim().isNotEmpty)
        .toList();
  }
}

const List<TravelPlace> destinations = [
  TravelPlace(
    name: 'Niladri Reservoir',
    location: 'Tekergat, Sunamgnj',
    imageUrl:
        'https://images.unsplash.com/photo-1500530855697-b586d89ba3ee?auto=format&fit=crop&w=900&q=80',
    rating: 4.7,
    price: 459,
    description:
        'A peaceful waterside escape with green trails, clear air, and scenic sunset views.',
  ),
  TravelPlace(
    name: 'Darma Valley',
    location: 'Darma, Nepal',
    imageUrl:
        'https://images.unsplash.com/photo-1507525428034-b723cf961d3e?auto=format&fit=crop&w=900&q=80',
    rating: 4.6,
    price: 380,
    description:
        'A bright valley route made for slow walks, mountain views, and quiet mornings.',
  ),
  TravelPlace(
    name: 'Rangamati Lake',
    location: 'Chittagong, Bangladesh',
    imageUrl:
        'https://images.unsplash.com/photo-1501785888041-af3ef285b470?auto=format&fit=crop&w=900&q=80',
    rating: 4.8,
    price: 520,
    description:
        'A lake destination with boat rides, hill scenery, and local food stops.',
  ),
];

const List<TravelPlace> travelPackages = [
  TravelPlace(
    name: 'Maldives Escape',
    location: 'Maldives',
    imageUrl:
        'https://images.unsplash.com/photo-1514282401047-d79a71a590e8?auto=format&fit=crop&w=900&q=80',
    rating: 4.9,
    price: 899,
    isPackage: true,
    description:
        'A beach package with resort stay, airport transfer, breakfast, and island hopping.',
  ),
  TravelPlace(
    name: 'Swiss Alps Tour',
    location: 'Switzerland',
    imageUrl:
        'https://images.unsplash.com/photo-1531366936337-7c912a4589a7?auto=format&fit=crop&w=900&q=80',
    rating: 4.8,
    price: 1299,
    isPackage: true,
    description:
        'A mountain package with train rides, guided viewpoints, and cozy hotel stays.',
  ),
  TravelPlace(
    name: 'Bali Adventure',
    location: 'Indonesia',
    imageUrl:
        'https://images.unsplash.com/photo-1537996194471-e657df975ab4?auto=format&fit=crop&w=900&q=80',
    rating: 4.7,
    price: 749,
    isPackage: true,
    description:
        'A tropical package with temple visits, waterfalls, rice terraces, and beach time.',
  ),
  TravelPlace(
    name: 'Dubai Weekend',
    location: 'United Arab Emirates',
    imageUrl:
        'https://images.unsplash.com/photo-1512453979798-5ea266f8880c?auto=format&fit=crop&w=900&q=80',
    rating: 4.6,
    price: 679,
    isPackage: true,
    description:
        'A city break package with hotel stay, desert safari, shopping stops, and skyline views.',
  ),
];
