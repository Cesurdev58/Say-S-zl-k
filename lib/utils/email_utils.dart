/// Kayıt/giriş ekranındaki e-posta yardımcıları.
class EmailUtils {
  EmailUtils._();

  /// Türkçe klavyeden gelen sorunları temizler:
  /// 'İ'.toLowerCase() Dart'ta 'i̇' (noktalı birleşik karakter) üretir ve e-postayı geçersiz kılar;
  /// 'ı' da e-postada geçersizdir. İkisi de 'i'ye, diğer Türkçe harfler ASCII karşılığına çevrilir, boşluklar atılır.
  static String normalize(String raw) {
    return raw
        .replaceAll(RegExp(r'\s'), '')
        .replaceAll('İ', 'i')
        .replaceAll('I', 'i')
        .replaceAll('ı', 'i')
        .toLowerCase()
        // Neredeyse tüm Türk kullanıcıların adresi ASCII'dir; klavyeden kaçan ç/ğ/ö/ş/ü düzeltilir.
        .replaceAll('ç', 'c').replaceAll('ğ', 'g').replaceAll('ö', 'o')
        .replaceAll('ş', 's').replaceAll('ü', 'u');
  }

  static final RegExp _pattern = RegExp(r'^[^@\s]+@[^@\s]+\.[a-z]{2,}$');
  static bool isValid(String email) => _pattern.hasMatch(email);

  static const Map<String, String> _domainTypos = {
    'gmial.com': 'gmail.com', 'gmal.com': 'gmail.com', 'gamil.com': 'gmail.com', 'gmaill.com': 'gmail.com',
    'gmail.co': 'gmail.com', 'gmail.con': 'gmail.com', 'gmail.cm': 'gmail.com', 'gmail.om': 'gmail.com',
    'gmail.com.tr': 'gmail.com', 'gnail.com': 'gmail.com', 'gmali.com': 'gmail.com',
    'hotmial.com': 'hotmail.com', 'hotmal.com': 'hotmail.com', 'homail.com': 'hotmail.com',
    'hotmail.con': 'hotmail.com', 'hotmail.co': 'hotmail.com', 'hotmai.com': 'hotmail.com',
    'outlok.com': 'outlook.com', 'outlook.con': 'outlook.com', 'outloo.com': 'outlook.com',
    'yahoo.con': 'yahoo.com', 'yaho.com': 'yahoo.com', 'icloud.con': 'icloud.com', 'iclod.com': 'icloud.com',
  };

  /// Yaygın alan adı yazım hatası varsa düzeltilmiş e-postayı döndürür, yoksa null.
  static String? suggest(String email) {
    final at = email.lastIndexOf('@');
    if (at <= 0) return null;
    final fix = _domainTypos[email.substring(at + 1)];
    return fix == null ? null : '${email.substring(0, at)}@$fix';
  }
}
