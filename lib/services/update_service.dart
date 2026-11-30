import 'dart:io' show Platform;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// Zorunlu güncelleme kontrolü.
///
/// Firestore'daki `config/app_version` belgesini okur:
/// ```
/// minBuildAndroid : int     // bu yapı numarasının ALTINDAKİ Android sürümleri oynayamaz
/// minBuildIOS     : int     // aynı kural iOS için
/// storeUrlAndroid : string  // (isteğe bağlı) varsayılan: Play Store sayfası
/// storeUrlIOS     : string  // App Store bağlantısı
/// message         : string  // (isteğe bağlı) ekranda gösterilecek açıklama
/// ```
/// Yapı numarası pubspec.yaml'daki `version: 1.0.0+5` satırında `+`'dan sonraki sayıdır.
/// Belge yoksa, okunamazsa ya da internet yoksa oyuncu engellenmez (fail-open).
class UpdateService {
  UpdateService._();
  static final UpdateService instance = UpdateService._();

  static const String defaultAndroidStoreUrl =
      'https://play.google.com/store/apps/details?id=com.cesur.sayisozlukapp';

  /// Saf karşılaştırma: [currentBuild] < [minBuild] ise güncelleme zorunludur.
  @visibleForTesting
  static bool isUpdateRequired({required int currentBuild, required int? minBuild}) {
    if (minBuild == null || minBuild <= 0 || currentBuild <= 0) return false;
    return currentBuild < minBuild;
  }

  /// Güncelleme gerekiyorsa bilgiyi döndürür, gerekmiyorsa null.
  Future<UpdateInfo?> checkForRequiredUpdate() async {
    if (kIsWeb) return null;
    try {
      final info = await PackageInfo.fromPlatform();
      final currentBuild = int.tryParse(info.buildNumber) ?? 0;

      final doc = await FirebaseFirestore.instance
          .collection('config')
          .doc('app_version')
          .get(const GetOptions(source: Source.server))
          .timeout(const Duration(seconds: 4));
      final data = doc.data();
      if (data == null) return null;

      final isIOS = Platform.isIOS;
      final minBuild = _asInt(data[isIOS ? 'minBuildIOS' : 'minBuildAndroid']);
      if (!isUpdateRequired(currentBuild: currentBuild, minBuild: minBuild)) return null;

      final url = (data[isIOS ? 'storeUrlIOS' : 'storeUrlAndroid'] as String?)?.trim();
      return UpdateInfo(
        currentVersion: '${info.version} (${info.buildNumber})',
        storeUrl: (url != null && url.isNotEmpty) ? url : (isIOS ? null : defaultAndroidStoreUrl),
        message: (data['message'] as String?)?.trim(),
      );
    } catch (e) {
      debugPrint('Güncelleme kontrolü atlandı: $e');
      return null;
    }
  }

  static int? _asInt(dynamic v) {
    if (v is int) return v;
    if (v is num) return v.toInt();
    if (v is String) return int.tryParse(v);
    return null;
  }
}

class UpdateInfo {
  final String currentVersion;
  final String? storeUrl;
  final String? message;
  const UpdateInfo({required this.currentVersion, this.storeUrl, this.message});
}
