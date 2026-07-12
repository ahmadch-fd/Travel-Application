import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:tourism_app/config/admin_config.dart';
import 'package:tourism_app/data/models/travel_place.dart';

class AppStateProvider extends ChangeNotifier {
  static const String _nameKey = 'user_name';
  static const String _emailKey = 'user_email';
  static const String _profileImageKey = 'profile_image_path';
  static const String _themeModeKey = 'theme_mode';
  static const String _notificationsEnabledKey = 'notifications_enabled';
  static const String _bookmarksKey = 'bookmarked_place_names';
  static const String _bookedProfilesKey = 'booked_profile_images_by_place';

  String _name = 'Traveler';
  String _email = 'traveler@example.com';
  String _profileImageUrl =
      'https://images.unsplash.com/photo-1500648767791-00dcc994a43e?auto=format&fit=crop&w=200&q=80';
  ThemeMode _themeMode = ThemeMode.light;
  bool _notificationsEnabled = true;
  final Set<String> _bookmarkedPlaceNames = {};
  final Map<String, List<String>> _bookedProfileImagesByPlace = {};
  final Map<String, TravelPlaceRatingSummary> _ratingSummariesByPlaceId = {};
  List<TravelPlace> _places = const [...destinations, ...travelPackages];
  bool _isInitialized = false;
  bool _isSignedIn = false;
  StreamSubscription<AuthState>? _authSubscription;

  String get name => _name;
  String get email => _email;
  String get profileImageUrl => _profileImageUrl;
  String get profileImagePath => _profileImageUrl;
  ThemeMode get themeMode => _themeMode;
  bool get isDarkMode => _themeMode == ThemeMode.dark;
  bool get notificationsEnabled => _notificationsEnabled;
  bool get isInitialized => _isInitialized;
  bool get isSignedIn => _isSignedIn;
  bool get isAdminAccount => AdminConfig.isAdminEmail(_email);
  List<TravelPlace> get places => List.unmodifiable(_places);
  List<TravelPlace> get destinationPlaces =>
      _places.where((place) => !place.isPackage).toList();
  List<TravelPlace> get packagePlaces =>
      _places.where((place) => place.isPackage).toList();

  SupabaseClient get _supabase => Supabase.instance.client;

  Future<void> load() async {
    final preferences = await SharedPreferences.getInstance();
    _name = preferences.getString(_nameKey) ?? _name;
    _email = preferences.getString(_emailKey) ?? _email;
    _profileImageUrl =
        preferences.getString(_profileImageKey) ?? _profileImageUrl;
    _bookmarkedPlaceNames
      ..clear()
      ..addAll(preferences.getStringList(_bookmarksKey) ?? const []);
    _loadBookedProfileImages(preferences);
    _themeMode = (preferences.getString(_themeModeKey) == 'dark')
        ? ThemeMode.dark
        : ThemeMode.light;
    _notificationsEnabled =
        preferences.getBool(_notificationsEnabledKey) ?? _notificationsEnabled;
    _syncFromUser(_supabase.auth.currentUser);
    _isSignedIn = _supabase.auth.currentSession != null;
    _listenForAuthChanges();
    await refreshPlaces();
    _isInitialized = true;
    notifyListeners();
  }

  List<TravelPlace> bookmarksFrom(List<TravelPlace> places) {
    return places
        .where((place) => _bookmarkedPlaceNames.contains(place.name))
        .toList();
  }

  bool isBookmarked(TravelPlace place) {
    return _bookmarkedPlaceNames.contains(place.name);
  }

  List<String> bookedProfileImagesFor(TravelPlace place) {
    return List.unmodifiable(
      _bookedProfileImagesByPlace[place.name] ?? const [],
    );
  }

  TravelPlaceRatingSummary? ratingSummaryFor(TravelPlace place) {
    final placeId = place.id;
    if (placeId == null || placeId.isEmpty) return null;
    final summary = _ratingSummariesByPlaceId[placeId];
    if (summary == null || summary.count == 0) return null;
    return summary;
  }

  Future<void> addBookedProfileFor(TravelPlace place) {
    final imageUrl = _profileImageUrl.trim();
    if (imageUrl.isEmpty) return Future.value();

    final images = _bookedProfileImagesByPlace.putIfAbsent(
      place.name,
      () => <String>[],
    );
    images.remove(imageUrl);
    images.insert(0, imageUrl);
    if (images.length > 4) {
      images.removeRange(4, images.length);
    }
    notifyListeners();
    return _save();
  }

  Future<bool> signUp({
    required String name,
    required String email,
    required String password,
  }) async {
    final response = await _supabase.auth.signUp(
      email: email.trim(),
      password: password,
      data: {'full_name': name.trim()},
    );
    _syncFromUser(response.user, fallbackName: name, fallbackEmail: email);
    _isSignedIn = response.session != null;
    await _save();
    notifyListeners();
    return _isSignedIn;
  }

  Future<bool> signIn({required String email, required String password}) async {
    final response = await _supabase.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
    _syncFromUser(response.user, fallbackEmail: email);

    _isSignedIn = response.session != null;
    await _save();
    notifyListeners();
    return _isSignedIn;
  }

  Future<void> sendPasswordResetEmail(String email) async {
    await _supabase.auth.resetPasswordForEmail(email.trim());
  }

  Future<void> logout() async {
    await _supabase.auth.signOut();
    _isSignedIn = false;
    await _save();
    notifyListeners();
  }

  Future<void> updateProfile({
    required String name,
    required String email,
    String? profileImageUrl,
    bool? signedIn,
  }) {
    _name = name.trim().isEmpty ? 'Traveler' : name.trim();
    _email = email.trim().isEmpty ? 'traveler@example.com' : email.trim();
    if (profileImageUrl != null && profileImageUrl.trim().isNotEmpty) {
      _profileImageUrl = profileImageUrl.trim();
    }
    if (signedIn != null) {
      _isSignedIn = signedIn;
    }
    notifyListeners();
    return _save();
  }

  Future<void> updateProfileImage(String imagePath) {
    if (imagePath.trim().isEmpty) return Future.value();
    _profileImageUrl = imagePath.trim();
    notifyListeners();
    return _save();
  }

  Future<void> toggleBookmark(TravelPlace place) {
    if (_bookmarkedPlaceNames.contains(place.name)) {
      _bookmarkedPlaceNames.remove(place.name);
    } else {
      _bookmarkedPlaceNames.add(place.name);
    }
    notifyListeners();
    return _save();
  }

  Future<void> setThemeMode(ThemeMode mode) {
    _themeMode = mode;
    notifyListeners();
    return _save();
  }

  Future<void> setNotificationsEnabled(bool enabled) {
    _notificationsEnabled = enabled;
    notifyListeners();
    return _save();
  }

  Future<void> refreshPlaces() async {
    try {
      final rows = await _supabase
          .from('places')
          .select()
          .eq('is_active', true)
          .order('created_at', ascending: false);
      final loadedPlaces = rows
          .map<TravelPlace>((row) => TravelPlace.fromMap(row))
          .where((place) => place.name.isNotEmpty)
          .toList();
      if (loadedPlaces.isNotEmpty) {
        _places = loadedPlaces;
      }
    } catch (_) {
      _places = const [...destinations, ...travelPackages];
    }
    await _refreshRatingSummaries();
    notifyListeners();
  }

  Future<void> _refreshRatingSummaries() async {
    final placeIds = _places
        .map((place) => place.id)
        .whereType<String>()
        .where((id) => id.isNotEmpty)
        .toSet()
        .toList();

    _ratingSummariesByPlaceId.clear();
    if (placeIds.isEmpty) return;

    try {
      final rows = await _supabase
          .from('tour_reviews')
          .select('place_id,rating')
          .inFilter('place_id', placeIds);
      final totalsByPlaceId = <String, double>{};
      final countsByPlaceId = <String, int>{};

      for (final row in rows) {
        final placeId = row['place_id']?.toString();
        final rating = (row['rating'] as num?)?.toDouble();
        if (placeId == null || placeId.isEmpty || rating == null) continue;
        totalsByPlaceId[placeId] = (totalsByPlaceId[placeId] ?? 0) + rating;
        countsByPlaceId[placeId] = (countsByPlaceId[placeId] ?? 0) + 1;
      }

      for (final entry in countsByPlaceId.entries) {
        final total = totalsByPlaceId[entry.key] ?? 0;
        _ratingSummariesByPlaceId[entry.key] = TravelPlaceRatingSummary(
          average: total / entry.value,
          count: entry.value,
        );
      }
    } catch (_) {
      _ratingSummariesByPlaceId.clear();
    }
  }

  Future<void> _save() async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(_nameKey, _name);
    await preferences.setString(_emailKey, _email);
    await preferences.remove('user_password');
    await preferences.setString(_profileImageKey, _profileImageUrl);
    await preferences.setString(
      _themeModeKey,
      _themeMode == ThemeMode.dark ? 'dark' : 'light',
    );
    await preferences.setBool(_notificationsEnabledKey, _notificationsEnabled);
    await preferences.setStringList(
      _bookmarksKey,
      _bookmarkedPlaceNames.toList(),
    );
    await preferences.setString(
      _bookedProfilesKey,
      jsonEncode(_bookedProfileImagesByPlace),
    );
  }

  void _loadBookedProfileImages(SharedPreferences preferences) {
    _bookedProfileImagesByPlace.clear();
    final rawJson = preferences.getString(_bookedProfilesKey);
    if (rawJson == null || rawJson.isEmpty) return;

    try {
      final decoded = jsonDecode(rawJson);
      if (decoded is! Map) return;
      decoded.forEach((key, value) {
        if (value is! List) return;
        final images = value
            .map((item) => item?.toString().trim() ?? '')
            .where((item) => item.isNotEmpty)
            .take(4)
            .toList();
        if (images.isNotEmpty) {
          _bookedProfileImagesByPlace[key.toString()] = images;
        }
      });
    } catch (_) {
      _bookedProfileImagesByPlace.clear();
    }
  }

  void _listenForAuthChanges() {
    _authSubscription?.cancel();
    _authSubscription = _supabase.auth.onAuthStateChange.listen((authState) {
      _syncFromUser(authState.session?.user);
      _isSignedIn = authState.session != null;
      unawaited(_save());
      notifyListeners();
    });
  }

  void _syncFromUser(
    User? user, {
    String? fallbackName,
    String? fallbackEmail,
  }) {
    if (user == null) {
      return;
    }

    final metadata = user.userMetadata ?? const <String, dynamic>{};
    final displayName =
        metadata['full_name']?.toString() ??
        metadata['name']?.toString() ??
        fallbackName;
    final displayEmail = user.email ?? fallbackEmail;

    if (displayName != null && displayName.trim().isNotEmpty) {
      _name = displayName.trim();
    }
    if (displayEmail != null && displayEmail.trim().isNotEmpty) {
      _email = displayEmail.trim();
    }
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }
}

class TravelPlaceRatingSummary {
  const TravelPlaceRatingSummary({required this.average, required this.count});

  final double average;
  final int count;
}
