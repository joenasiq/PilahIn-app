import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: AppColors.backgroundWhite,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _LogoCard(),
            SizedBox(height: 22),
            _PilahInWordmark(),
          ],
        ),
      ),
    );
  }
}

class _LogoCard extends StatelessWidget {
  const _LogoCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        boxShadow: const [
          BoxShadow(
            color: Color(0x14000000),
            blurRadius: 18,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Image.asset(
        'assets/images/logo_pilahin.jpeg',
        width: 128,
        height: 128,
        fit: BoxFit.contain,
      ),
    );
  }
}

class _PilahInWordmark extends StatelessWidget {
  const _PilahInWordmark();

  static const Color _dark = Color(0xFF1E1E1E);
  static const TextStyle _textDark = TextStyle(
    fontSize: 34,
    fontWeight: FontWeight.w800,
    letterSpacing: 0.5,
    height: 1.0,
    color: _dark,
  );
  static const TextStyle _textGreen = TextStyle(
    fontSize: 34,
    fontWeight: FontWeight.w800,
    letterSpacing: 0.5,
    height: 1.0,
    color: AppColors.primaryGreen,
  );

  @override
  Widget build(BuildContext context) {
    return const Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text('Pil', style: _textDark),
        Icon(Icons.recycling, size: 34, color: AppColors.primaryGreen),
        Text('h', style: _textDark),
        Text('In', style: _textGreen),
      ],
    );
  }
}