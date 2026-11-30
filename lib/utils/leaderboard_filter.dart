/// Liderlik tablosunda hangi profillerin listeleneceğine karar verir.
///
/// Misafir bir oyuncu sonradan e-posta hesabına giriş yaptığında eski misafir
/// profili Firestore'da sahipsiz kalır (kurallar başka bir kimliğin onu silmesine
/// izin vermez). Bu profiller tabloda "Oyuncu" adlı hayalet oyuncular olarak
/// görünüyordu. Kural:
///  - Oyuncunun kendisi her zaman listelenir.
///  - E-postaya bağlı hesaplar (`isGuest == false`) listelenir.
///  - Adını değiştirmiş misafirler listelenir (aktif ve kimlikli oyuncu).
///  - Varsayılan adlı ("Oyuncu") misafir ve eski, alanı olmayan profiller gizlenir.
class LeaderboardFilter {
  LeaderboardFilter._();

  static const String defaultUsername = 'Oyuncu';

  static bool isListed(Map<String, dynamic> data, {bool isMe = false}) {
    if (isMe) return true;
    if (data['isGuest'] == false) return true;
    final name = (data['username'] ?? '').toString().trim();
    return name.isNotEmpty && name != defaultUsername;
  }
}
