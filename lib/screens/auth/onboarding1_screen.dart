import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:tourism_app/data/models/on_boarding_model.dart';
import 'package:tourism_app/providers/onboarding_provider.dart';
import 'package:tourism_app/screens/auth/sign_up_screen.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _pageController = PageController();

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<OnboardingProvider>();
    final colors = Theme.of(context).colorScheme;
    final bool isLastPage = state.currentIndex == state.items.length - 1;

    return Scaffold(
      body: Column(
        children: [
          Expanded(
            flex: 5,
            child: Stack(
              children: [
                PageView.builder(
                  controller: _pageController,
                  onPageChanged: state.updateIndex,
                  itemCount: state.items.length,
                  itemBuilder: (context, index) {
                    return ClipRRect(
                      borderRadius: const BorderRadius.vertical(
                        bottom: Radius.circular(30),
                      ),
                      child: Image.asset(
                        state.items[index].imagePath,
                        fit: BoxFit.cover,
                        width: double.infinity,
                        errorBuilder: (context, error, stackTrace) {
                          return Container(
                            width: double.infinity,
                            color: Colors.blueAccent.withValues(alpha: 0.12),
                            child: const Icon(
                              Icons.travel_explore,
                              size: 96,
                              color: Colors.blueAccent,
                            ),
                          );
                        },
                      ),
                    );
                  },
                ),
                Positioned(
                  top: 50,
                  right: 20,
                  child: TextButton(
                    onPressed: () => _navigateToSignUp(context),
                    child: const Text(
                      'Skip',
                      style: TextStyle(color: Colors.white70, fontSize: 16),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            flex: 4,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 30),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _buildRichTitle(context, state.items[state.currentIndex]),
                  const SizedBox(height: 20),
                  Text(
                    state.items[state.currentIndex].description,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: colors.onSurface.withValues(alpha: 0.62),
                      fontSize: 16,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 30),
                  _buildPageIndicator(state),
                  const Spacer(),
                  _buildActionButton(context, state, isLastPage),
                  const SizedBox(height: 40),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRichTitle(BuildContext context, OnboardingItem item) {
    final colors = Theme.of(context).colorScheme;

    return RichText(
      textAlign: TextAlign.center,
      text: TextSpan(
        style: TextStyle(
          fontSize: 28,
          fontWeight: FontWeight.bold,
          color: colors.onSurface,
        ),
        children: [
          TextSpan(text: '${item.title} '),
          TextSpan(
            text: item.highlightedText,
            style: const TextStyle(color: Colors.orangeAccent),
          ),
        ],
      ),
    );
  }

  Widget _buildPageIndicator(OnboardingProvider state) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(state.items.length, (index) {
        final bool isActive = state.currentIndex == index;

        return AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          margin: const EdgeInsets.symmetric(horizontal: 4),
          height: 6,
          width: isActive ? 24 : 10,
          decoration: BoxDecoration(
            color: isActive ? Colors.blue : Colors.blue.withValues(alpha: 0.2),
            borderRadius: BorderRadius.circular(10),
          ),
        );
      }),
    );
  }

  Widget _buildActionButton(
    BuildContext context,
    OnboardingProvider state,
    bool isLastPage,
  ) {
    return SizedBox(
      width: double.infinity,
      height: 56,
      child: ElevatedButton(
        onPressed: () {
          if (isLastPage) {
            _navigateToSignUp(context);
            return;
          }

          _pageController.nextPage(
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeInOut,
          );
        },
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF1877F2),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        child: Text(
          isLastPage ? 'Get Started' : 'Next',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }

  void _navigateToSignUp(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const SignUpScreen()),
    );
  }
}
