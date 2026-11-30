import 'package:flutter/material.dart';

/// Avatar + çerçeveyi her ekranda aynı oranla çizen ortak bileşen.
///
/// Çerçeve PNG'leri 512x512, içi şeffaf halkalardır; halkanın iç boşluğu
/// görselin yaklaşık %56–%67'si kadardır. Avatar bu boşluğa göre ölçeklenir
/// ve çerçeve HER ZAMAN avatarın üstünde çizilir (süslemeler avatarın önüne
/// taşabilir, avatar çerçeveyi kapatamaz).
class FramedAvatar extends StatelessWidget {
  final String avatar;
  final String border;

  /// Dış kutunun kenarı (çerçeve dahil). Çerçeve olsun olmasın aynı kalır,
  /// böylece çerçeve takıp çıkarınca yerleşim kaymaz.
  final double size;
  final Color backgroundColor;

  /// Çerçeve içi avatar çapı / dış kutu.
  static const double framedRatio = 0.62;

  /// Çerçevesiz avatar çapı / dış kutu.
  static const double plainRatio = 0.84;

  const FramedAvatar({
    super.key,
    required this.avatar,
    required this.border,
    required this.size,
    this.backgroundColor = const Color(0xFF131127),
  });

  bool get _hasBorder => border.isNotEmpty && border != 'none';

  @override
  Widget build(BuildContext context) {
    final double avatarSize = size * (_hasBorder ? framedRatio : plainRatio);
    final String avatarId = avatar.isEmpty ? 'boy' : avatar;

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          Container(
            width: avatarSize,
            height: avatarSize,
            decoration: BoxDecoration(color: backgroundColor, shape: BoxShape.circle),
            child: ClipOval(
              child: Image.asset(
                'assets/avatars/$avatarId.png',
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Image.asset('assets/avatars/boy.png', fit: BoxFit.cover),
              ),
            ),
          ),
          if (_hasBorder)
            IgnorePointer(
              child: Image.asset(
                'assets/borders/$border.png',
                width: size,
                height: size,
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => const SizedBox.shrink(),
              ),
            ),
        ],
      ),
    );
  }
}
