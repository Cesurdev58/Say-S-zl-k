import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../services/audio_service.dart';
import '../services/user_service.dart';
import '../utils/email_utils.dart';
import '../theme/app_colors.dart';
import '../widgets/game_background.dart';

class AuthScreen extends StatefulWidget {
  final VoidCallback onProfileUpdated;

  /// true: ekran doğrudan "e-posta onayı bekleniyor" modunda açılır (açılıştaki zorunlu doğrulama).
  final bool startInVerification;

  const AuthScreen({super.key, required this.onProfileUpdated, this.startInVerification = false});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  bool _isLoading = false;
  bool _isLoginMode = true;
  late bool _isVerificationPending = widget.startInVerification;

  bool _isPasswordVisible = false;

  bool _hasMinLength = false;
  bool _hasUpperLower = false;
  bool _hasNumber = false;
  bool _hasSymbol = false;

  // YENİ: Kullanıcının e-postasını onaylayıp onaylamadığını arka planda otomatik kontrol eden zamanlayıcı
  Timer? _verificationCheckTimer;
  bool _isFinished = false;

  // Mail gönderimlerinde 60 sn bekleme: Firebase'in "too-many-requests" kilidine düşmeyi önler.
  // static: ekran kapatılıp açılsa da sayaç sürer.
  static const Duration _mailCooldown = Duration(seconds: 60);
  static DateTime? _lastVerificationSentAt;
  static DateTime? _lastResetSentAt;
  Timer? _cooldownTicker;
  bool _isSendingReset = false;

  int _secondsLeft(DateTime? sentAt) {
    if (sentAt == null) return 0;
    final left = _mailCooldown - DateTime.now().difference(sentAt);
    return left.isNegative ? 0 : left.inSeconds + 1;
  }

  void _startCooldownTicker() {
    _cooldownTicker?.cancel();
    _cooldownTicker = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() {});
      if (_secondsLeft(_lastVerificationSentAt) == 0 && _secondsLeft(_lastResetSentAt) == 0) t.cancel();
    });
  }

  void _snack(String text, Color color, {int seconds = 4}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text), backgroundColor: color, duration: Duration(seconds: seconds)));
  }

  String _mailErrorMessage(String code) {
    switch (code) {
      case 'too-many-requests':
        return 'Çok fazla istek gönderildi. Birkaç dakika bekleyip tekrar dene.';
      case 'invalid-email':
        return 'E-posta adresi geçersiz. Yazımını kontrol et.';
      case 'user-not-found':
        return 'Bu e-postayla kayıtlı hesap bulunamadı. Adresi kontrol et ya da "YENİ KAYIT" sekmesini kullan.';
      case 'user-disabled':
        return 'Bu hesap devre dışı bırakılmış. Destek ile iletişime geç.';
      case 'network-request-failed':
        return 'İnternet bağlantını kontrol edip tekrar dene.';
      default:
        return 'E-posta gönderilemedi, lütfen tekrar dene. ($code)';
    }
  }

  /// Doğrulama maili gönderir. [silent] true ise yalnız hata/başarı mesajı göstermez
  /// (doğrulama ekranı zaten "mail gönderildi" diyor).
  Future<void> _sendVerificationMail({bool silent = false}) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    final wait = _secondsLeft(_lastVerificationSentAt);
    if (wait > 0) {
      if (!silent) _snack('Mail az önce gönderildi. Yeni mail için $wait sn bekle.', Colors.orange);
      return;
    }
    try {
      await user.sendEmailVerification();
      _lastVerificationSentAt = DateTime.now();
      _startCooldownTicker();
      if (!silent) _snack('Doğrulama e-postası ${user.email ?? ''} adresine gönderildi. Spam klasörüne de bak.', Colors.green);
    } on FirebaseAuthException catch (e) {
      if (e.code == 'too-many-requests') {
        _lastVerificationSentAt = DateTime.now();
        _startCooldownTicker();
      }
      if (!silent) _snack(_mailErrorMessage(e.code), Colors.orange);
    } catch (_) {
      if (!silent) _snack('E-posta gönderilemedi. İnternet bağlantını kontrol et.', Colors.orange);
    }
  }

  void _enterVerificationPending() {
    if (!mounted) return;
    setState(() {
      _isLoading = false;
      _isVerificationPending = true;
    });
    _startAutoVerificationCheck();
    if (_secondsLeft(_lastVerificationSentAt) > 0) _startCooldownTicker();
  }

  /// E-posta doğrulandıysa kimlik jetonunu yeniler (Firestore kuralları email_verified'ı
  /// eski jetondan okumasın) ve oyuna geçer.
  Future<bool> _completeIfVerified(String message) async {
    try {
      await FirebaseAuth.instance.currentUser?.reload();
    } catch (_) {}
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || !user.emailVerified) return false;
    try {
      await user.getIdToken(true);
    } catch (_) {}
    _finishAuth(message);
    return true;
  }

  Future<void> _sendPasswordReset() async {
    final email = _getFormattedEmail();
    if (email.isEmpty) {
      _snack('Şifreni sıfırlamak için önce yukarıya e-posta adresini yaz.', Colors.orange);
      return;
    }
    if (!EmailUtils.isValid(email)) {
      _snack('Geçerli bir e-posta adresi yaz (Örn: isim@gmail.com).', Colors.orange);
      return;
    }
    final wait = _secondsLeft(_lastResetSentAt);
    if (wait > 0) {
      _snack('Sıfırlama bağlantısı az önce gönderildi. Yeni istek için $wait sn bekle.', Colors.orange);
      return;
    }
    setState(() => _isSendingReset = true);
    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
      _lastResetSentAt = DateTime.now();
      _startCooldownTicker();
      _snack(
        '$email adresine kayıtlı bir hesap varsa sıfırlama bağlantısı gönderildi. '
        'Spam klasörüne de bak. Yeni şifreni belirledikten sonra buradan giriş yapabilirsin.',
        Colors.green,
        seconds: 7,
      );
    } on FirebaseAuthException catch (e) {
      _snack(_mailErrorMessage(e.code), Colors.redAccent);
    } catch (_) {
      _snack('Bağlantı gönderilemedi. İnternet bağlantını kontrol et.', Colors.redAccent);
    } finally {
      if (mounted) setState(() => _isSendingReset = false);
    }
  }

  /// Başarılı giriş/kayıt/doğrulama sonrası TEK çıkış noktası.
  /// Uygulamayı açılış ekranından yeniden başlatır; açılış ekranı profili yükleyip ana menüye geçer.
  /// (Önceden kayıt/doğrulama sonrası bu ekran kapanmıyor, ayarlardan gelindiğinde kullanıcı
  /// doğrulama ekranında yükleniyor animasyonunda takılı kalıyordu.)
  void _finishAuth(String message) {
    if (_isFinished || !mounted) return;
    _isFinished = true;
    _verificationCheckTimer?.cancel();
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pushNamedAndRemoveUntil('/', (route) => false);
    messenger.showSnackBar(SnackBar(content: Text(message), backgroundColor: Colors.green));
  }

  @override
  void initState() {
    super.initState();
    _checkInitialState();
  }

  @override
  void dispose() {
    _verificationCheckTimer?.cancel();
    _cooldownTicker?.cancel();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _checkInitialState() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null && !user.isAnonymous && !user.emailVerified) {
      await user.reload().catchError((e) {});
      final updatedUser = FirebaseAuth.instance.currentUser;
      if (updatedUser != null && !updatedUser.emailVerified && mounted) {
        _enterVerificationPending();
      }
    }
  }

  // YENİ: Her 3 saniyede bir e-posta doğrulandı mı diye bakar, doğrulandıysa otomatik oyuna sokar
  void _startAutoVerificationCheck() {
    _verificationCheckTimer?.cancel();
    _verificationCheckTimer = Timer.periodic(const Duration(seconds: 3), (timer) async {
      if (!mounted || !_isVerificationPending) {
        timer.cancel();
        return;
      }
      if (await _completeIfVerified('E-posta doğrulandı! Oyuna yönlendiriliyorsunuz...')) {
        timer.cancel();
      }
    });
  }

  void _checkPasswordStrength(String pass) {
    setState(() {
      _hasMinLength = pass.length >= 6;
      _hasUpperLower = RegExp(r'(?=.*[A-ZÇĞİÖŞÜ])(?=.*[a-zçğıöşü])').hasMatch(pass);
      _hasNumber = RegExp(r'(?=.*[0-9])').hasMatch(pass);
      _hasSymbol = RegExp(r'[^a-zA-Z0-9çğıöşüÇĞİÖŞÜ\s]').hasMatch(pass);
    });
  }

  bool get _isPasswordValid => _hasMinLength && _hasUpperLower && _hasNumber && _hasSymbol;

  String _getFormattedEmail() => EmailUtils.normalize(_emailController.text);

  @override
  Widget build(BuildContext context) {
    // Doğrulama bekleniyorken geri dönüş kapalı: tek çıkış yolu doğrulamak ya da "İptal Et".
    return PopScope(
      canPop: !_isVerificationPending,
      child: GameBackground(child: Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        automaticallyImplyLeading: false,
        leading: _isVerificationPending
            ? null
            : IconButton(
                icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white),
                onPressed: () {
                  AudioService.instance.playClick();
                  Navigator.pop(context);
                },
              ),
        title: const Text('Hesap Güvenliği', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18)),
        centerTitle: true,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          child: _isVerificationPending ? _buildVerificationUI() : _buildAuthUI(),
        ),
      ),
    )),
    );
  }

  Widget _buildVerificationUI() {
    return Column(
      children: [
        const SizedBox(height: 40),
        const Icon(Icons.mark_email_unread_rounded, color: Colors.orangeAccent, size: 80),
        const SizedBox(height: 24),
        const Text('E-posta Onayı Bekleniyor', style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold)),
        const SizedBox(height: 16),
        const Text(
          'Güvenliğin için e-postanı doğrulaman gerekiyor. Doğrulama bağlantısını şu adrese gönderdik:',
          style: TextStyle(color: Colors.white70, fontSize: 15, height: 1.5),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 8),
        Text(
          FirebaseAuth.instance.currentUser?.email ?? '',
          style: const TextStyle(color: Colors.orangeAccent, fontSize: 16, fontWeight: FontWeight.bold),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 12),
        const Text(
          'Gelen kutunu, Spam ve Promosyonlar klasörlerini kontrol edip bağlantıya tıkla. '
          'Tıkladığında bu ekran kendiliğinden geçer.\n\nAdres yanlışsa aşağıdan "İptal Et" ile çıkıp doğru adresle tekrar dene.',
          style: TextStyle(color: Colors.white54, fontSize: 13, height: 1.5),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 40),
        _isLoading
            ? const CircularProgressIndicator(color: Colors.orangeAccent)
            : SizedBox(
                width: double.infinity,
                height: 54,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.orangeAccent,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                  onPressed: () async {
                    setState(() => _isLoading = true);
                    final ok = await _completeIfVerified('E-posta başarıyla doğrulandı! Hesabınız tamamen güvende.');
                    if (!ok && mounted) {
                      setState(() => _isLoading = false);
                      _snack('Henüz onaylanmamış. Maildeki bağlantıya tıkladıktan sonra tekrar dene.', Colors.redAccent);
                    }
                  },
                  child: const Text('Onayladım, Devam Et', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                ),
              ),
        const SizedBox(height: 16),
        Builder(builder: (_) {
          final wait = _secondsLeft(_lastVerificationSentAt);
          return TextButton(
            onPressed: wait > 0 ? null : () => _sendVerificationMail(),
            child: Text(
              wait > 0 ? 'Tekrar göndermek için $wait sn' : 'Mail Gelmedi Mi? Tekrar Gönder',
              style: TextStyle(color: wait > 0 ? Colors.white30 : Colors.white70, fontWeight: FontWeight.bold),
            ),
          );
        }),
        const Divider(color: Colors.white12, height: 40),
        TextButton(
          onPressed: () async {
            _verificationCheckTimer?.cancel();
            setState(() => _isLoading = true);
            await UserService.instance.forceSignOutAndMakeAnon();
            if (mounted) {
              final messenger = ScaffoldMessenger.of(context);
              Navigator.of(context).pushNamedAndRemoveUntil('/', (route) => false);
              messenger.showSnackBar(
                const SnackBar(content: Text('Giriş iptal edildi. İstediğin zaman tekrar giriş yapabilirsin.'), backgroundColor: Colors.orange),
              );
            }
          },
          child: const Text('İptal Et / Başka Hesaba Geç', style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold, fontSize: 15)),
        ),
      ],
    );
  }

  Widget _buildAuthUI() {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white12),
          ),
          child: Row(
            children: [
              Expanded(
                child: GestureDetector(
                  onTap: () {
                    AudioService.instance.playClick();
                    setState(() => _isLoginMode = true);
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    decoration: BoxDecoration(
                      color: _isLoginMode ? AppColors.primary : Colors.transparent,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Center(
                      child: Text(
                        'GİRİŞ YAP',
                        style: TextStyle(color: _isLoginMode ? Colors.white : Colors.white54, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: GestureDetector(
                  onTap: () {
                    AudioService.instance.playClick();
                    setState(() {
                      _isLoginMode = false;
                      _checkPasswordStrength(_passwordController.text);
                    });
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    decoration: BoxDecoration(
                      color: !_isLoginMode ? AppColors.accent : Colors.transparent,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Center(
                      child: Text(
                        'YENİ KAYIT',
                        style: TextStyle(color: !_isLoginMode ? Colors.white : Colors.white54, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 32),
        Icon(
          _isLoginMode ? Icons.login_rounded : Icons.security_rounded,
          color: _isLoginMode ? AppColors.primary : AppColors.accent,
          size: 64,
        ),
        const SizedBox(height: 16),
        Text(
          _isLoginMode ? 'Mevcut Hesaba Giriş' : 'Hesabını Güvenceye Al',
          style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        Text(
          _isLoginMode
              ? 'Daha önceden kaydettiğin e-posta ile kaldığın yerden devam et.'
              : 'Verilerinin kaybolmaması için yeni bir şifre ve e-posta belirle.',
          style: const TextStyle(color: Colors.white54, fontSize: 13),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 40),
        TextField(
          controller: _emailController,
          style: const TextStyle(color: Colors.white),
          keyboardType: TextInputType.emailAddress,
          autocorrect: false,
          enableSuggestions: false,
          textCapitalization: TextCapitalization.none,
          textInputAction: TextInputAction.next,
          autofillHints: const [AutofillHints.email],
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: 'E-posta Adresi',
            hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.3)),
            filled: true,
            fillColor: AppColors.surface,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
            prefixIcon: const Icon(Icons.email_rounded, color: Colors.white54),
          ),
        ),
        Builder(builder: (_) {
          final suggestion = EmailUtils.suggest(_getFormattedEmail());
          if (suggestion == null) return const SizedBox.shrink();
          return Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => setState(() => _emailController.text = suggestion),
              icon: const Icon(Icons.auto_fix_high_rounded, color: Colors.amber, size: 18),
              label: Text('$suggestion mi demek istedin? Düzelt',
                  style: const TextStyle(color: Colors.amber, fontWeight: FontWeight.bold)),
            ),
          );
        }),
        const SizedBox(height: 16),
        TextField(
          controller: _passwordController,
          style: const TextStyle(color: Colors.white),
          obscureText: !_isPasswordVisible,
          autocorrect: false,
          enableSuggestions: false,
          textInputAction: TextInputAction.done,
          autofillHints: [_isLoginMode ? AutofillHints.password : AutofillHints.newPassword],
          onSubmitted: (_) {
            if (!_isLoading) _submitAuth();
          },
          onChanged: (val) {
            if (!_isLoginMode) _checkPasswordStrength(val);
          },
          decoration: InputDecoration(
            hintText: 'Şifre',
            hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.3)),
            filled: true,
            fillColor: AppColors.surface,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
            prefixIcon: const Icon(Icons.lock_rounded, color: Colors.white54),
            suffixIcon: IconButton(
              icon: Icon(
                _isPasswordVisible ? Icons.visibility_rounded : Icons.visibility_off_rounded,
                color: Colors.white54,
              ),
              onPressed: () {
                setState(() {
                  _isPasswordVisible = !_isPasswordVisible;
                });
              },
            ),
          ),
        ),
        if (_isLoginMode)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: _isSendingReset || _secondsLeft(_lastResetSentAt) > 0 ? null : _sendPasswordReset,
              child: Text(
                _isSendingReset
                    ? 'Gönderiliyor...'
                    : (_secondsLeft(_lastResetSentAt) > 0
                        ? 'Bağlantı gönderildi (${_secondsLeft(_lastResetSentAt)} sn)'
                        : 'Şifremi Unuttum?'),
                style: const TextStyle(color: Colors.white54, fontWeight: FontWeight.bold),
              ),
            ),
          ),
        if (!_isLoginMode) ...[
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(child: _buildPasswordBar(_hasMinLength, '6+ Karakter')),
              const SizedBox(width: 8),
              Expanded(child: _buildPasswordBar(_hasUpperLower, 'Büyük/Küçük')),
              const SizedBox(width: 8),
              Expanded(child: _buildPasswordBar(_hasNumber, 'Rakam')),
              const SizedBox(width: 8),
              Expanded(child: _buildPasswordBar(_hasSymbol, 'Sembol')),
            ],
          ),
        ],
        const SizedBox(height: 40),
        _isLoading
            ? CircularProgressIndicator(color: _isLoginMode ? AppColors.primary : AppColors.accent)
            : SizedBox(
                width: double.infinity,
                height: 54,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _isLoginMode
                        ? AppColors.primary
                        : ((!_isLoginMode && !_isPasswordValid) ? Colors.grey : AppColors.accent),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                  onPressed: _submitAuth,
                  child: Text(
                    _isLoginMode ? 'Giriş Yap ve Verileri Yükle' : 'Kaydet ve Güvenceye Al',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                ),
              ),
      ],
    );
  }

  Widget _buildPasswordBar(bool isMet, String label) {
    return Column(
      children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          height: 6,
          decoration: BoxDecoration(
            color: isMet ? Colors.greenAccent : Colors.white.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(3),
            boxShadow: isMet ? [BoxShadow(color: Colors.greenAccent.withValues(alpha: 0.5), blurRadius: 4)] : [],
          ),
        ),
        const SizedBox(height: 6),
        Text(
          label,
          style: TextStyle(
            color: isMet ? Colors.greenAccent : Colors.white54,
            fontSize: 10,
            fontWeight: FontWeight.bold,
          ),
          textAlign: TextAlign.center,
          maxLines: 1,
        ),
      ],
    );
  }

  Future<void> _submitAuth() async {
    final email = _getFormattedEmail();
    final password = _passwordController.text.trim();

    if (!EmailUtils.isValid(email)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Lütfen geçerli bir e-posta adresi girin (Örn: isim@gmail.com).'), backgroundColor: Colors.orange),
      );
      return;
    }

    if (password.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Lütfen şifrenizi girin.'), backgroundColor: Colors.orange),
      );
      return;
    }

    if (!_isLoginMode && !_isPasswordValid) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Şifreniz en az 6 karakter olmalı; büyük/küçük harf, rakam ve sembol içermelidir.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      if (_isLoginMode) {
        await UserService.instance.linkOrLoginAccount(email, password, true);

        final user = FirebaseAuth.instance.currentUser;
        if (user != null && !user.emailVerified) {
          // Eski/doğrulanmamış hesap: doğrulama ekranı açılır. Mail yalnız bekleme süresi dolmuşsa
          // otomatik gider; her girişte yeni mail atmak "too-many-requests" kilidine düşürüyordu.
          await _sendVerificationMail(silent: true);
          _enterVerificationPending();
          return;
        }
        _finishAuth('Giriş başarılı! Profiliniz yükleniyor...');
      } else {
        await UserService.instance.linkOrLoginAccount(email, password, false);

        final user = FirebaseAuth.instance.currentUser;
        if (user != null && !user.emailVerified) {
          await _sendVerificationMail(silent: true);
          _enterVerificationPending();
          return;
        }
        _finishAuth('Hesap başarıyla oluşturuldu ve bağlandı!');
      }
    } on FirebaseAuthException catch (e) {
      if (mounted) setState(() => _isLoading = false);
      String errorMsg = 'Bir sorun oluştu, lütfen tekrar deneyin. (${e.code})';

      if (e.code == 'email-already-in-use' || e.code == 'credential-already-in-use') {
        errorMsg = 'Bu e-posta zaten kayıtlı. Lütfen "GİRİŞ YAP" sekmesinden giriş yapın.';
      } else if (e.code == 'invalid-email') {
        errorMsg = 'Geçersiz e-posta formatı.';
      } else if (e.code == 'weak-password') {
        errorMsg = 'Şifre çok zayıf. Lütfen daha güçlü bir şifre seçin.';
      } else if (e.code == 'user-not-found' || e.code == 'invalid-credential' || e.code == 'wrong-password') {
        errorMsg = 'E-posta veya şifre hatalı. Şifreni hatırlamıyorsan "Şifremi Unuttum?" ile sıfırlayabilirsin.';
      } else if (e.code == 'user-disabled') {
        errorMsg = 'Bu hesap devre dışı bırakılmış. Destek ile iletişime geç.';
      } else if (e.code == 'missing-email') {
        errorMsg = 'E-posta alanı boş bırakılamaz.';
      } else if (e.code == 'too-many-requests') {
        errorMsg = 'Çok fazla deneme yapıldı. Lütfen biraz bekleyip tekrar deneyin.';
      } else if (e.code == 'provider-already-linked') {
        errorMsg = 'Bu cihazdaki profil zaten bir e-postaya bağlı. "GİRİŞ YAP" sekmesini kullanın.';
      } else if (e.code == 'operation-not-allowed') {
        errorMsg = 'E-posta ile kayıt şu anda kapalı. Lütfen daha sonra tekrar deneyin.';
      } else if (e.code == 'network-request-failed') {
        errorMsg = 'İnternet bağlantınızı kontrol edip tekrar deneyin.';
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(errorMsg), backgroundColor: Colors.redAccent));
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Bir hata oluştu: ${e.toString().replaceAll("Exception:", "").trim()}'), backgroundColor: Colors.redAccent),
        );
      }
    }
  }
}