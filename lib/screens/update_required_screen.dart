import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/update_service.dart';

/// Eski sürümdeki oyuncuyu durduran, geçilemez güncelleme ekranı.
class UpdateRequiredScreen extends StatelessWidget {
  final UpdateInfo info;
  const UpdateRequiredScreen({super.key, required this.info});

  Future<void> _openStore(BuildContext context) async {
    final url = info.storeUrl;
    bool opened = false;
    if (url != null) {
      try {
        opened = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
      } catch (_) {}
    }
    if (!opened && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Mağaza açılamadı. Lütfen uygulama mağazasından SayıSözlük\'ü güncelle.'),
          backgroundColor: Colors.orange,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: const Color(0xFF131127),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: const Color(0xFF7C5CFC).withValues(alpha: 0.15),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.system_update_rounded, color: Color(0xFFA78BFA), size: 72),
                ),
                const SizedBox(height: 28),
                const Text(
                  'Yeni Sürüm Mevcut!',
                  style: TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.bold),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 14),
                Text(
                  (info.message != null && info.message!.isNotEmpty)
                      ? info.message!
                      : 'Oynamaya devam etmek için oyunun yeni sürümünü yüklemen gerekiyor. '
                          'İlerlemen hesabında güvende, güncelledikten sonra kaldığın yerden devam edersin.',
                  style: const TextStyle(color: Colors.white70, fontSize: 15, height: 1.5),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 36),
                SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF00CEC9),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                    onPressed: () => _openStore(context),
                    icon: const Icon(Icons.download_rounded, color: Colors.white),
                    label: const Text(
                      'Şimdi Güncelle',
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 17),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  'Yüklü sürüm: ${info.currentVersion}',
                  style: const TextStyle(color: Colors.white30, fontSize: 12),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
