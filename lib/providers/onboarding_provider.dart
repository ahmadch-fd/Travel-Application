import 'package:flutter/material.dart';
import 'package:tourism_app/data/models/on_boarding_model.dart';

class OnboardingProvider extends ChangeNotifier {
  int _currentIndex = 0;
  int get currentIndex => _currentIndex;

  final List<OnboardingItem> items = const [
    OnboardingItem(
      title: "Life is short and the world is",
      highlightedText: "wide",
      description:
          "At Friends tours and travel, we customize reliable and trustworthy educational tours...",
      imagePath: "assets/images/beach.png",
    ),
    OnboardingItem(
      title: "It's a big world out there go",
      highlightedText: "explore",
      description:
          "To get the best of your adventure you just need to leave and go where you like...",
      imagePath: "assets/images/mountain.jpg",
    ),
    OnboardingItem(
      title: "People don't take trips, trips take",
      highlightedText: "people",
      description:
          "To get the best of your adventure you just need to leave and go where you like...",
      imagePath: "assets/images/pirimids.jpg",
    ),
  ];

  void updateIndex(int index) {
    _currentIndex = index;
    notifyListeners();
  }
}
