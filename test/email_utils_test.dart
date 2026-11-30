import 'package:flutter_test/flutter_test.dart';
import 'package:kelime_islem_game/utils/email_utils.dart';

void main() {
  group('EmailUtils.normalize', () {
    test('Türkçe büyük İ ve ı düzgün i olur', () {
      expect(EmailUtils.normalize('İsmail@Gmail.com'), 'ismail@gmail.com');
      expect(EmailUtils.normalize('ALİ.ışık@gmaıl.com'), 'ali.isik@gmail.com');
      expect(EmailUtils.isValid(EmailUtils.normalize('İsmail@Gmail.com')), isTrue);
    });
    test('boşluklar atılır', () {
      expect(EmailUtils.normalize('  can @gmail.com \n'), 'can@gmail.com');
    });
  });

  group('EmailUtils.isValid', () {
    test('geçerli adresler', () {
      for (final e in ['a@b.co', 'can.cesur+oyun@gmail.com', 'x@okul.edu.tr']) {
        expect(EmailUtils.isValid(e), isTrue, reason: e);
      }
    });
    test('geçersiz adresler', () {
      for (final e in ['', 'can', 'can@', '@gmail.com', 'can@gmail', 'can@@gmail.com', 'can@gmail.c']) {
        expect(EmailUtils.isValid(e), isFalse, reason: e);
      }
    });
  });

  group('EmailUtils.suggest', () {
    test('yaygın yazım hatalarını önerir', () {
      expect(EmailUtils.suggest('can@gmial.com'), 'can@gmail.com');
      expect(EmailUtils.suggest('can@hotmail.con'), 'can@hotmail.com');
      expect(EmailUtils.suggest('can@gmail.com.tr'), 'can@gmail.com');
    });
    test('doğru adreste öneri yok', () {
      expect(EmailUtils.suggest('can@gmail.com'), isNull);
      expect(EmailUtils.suggest('can'), isNull);
    });
  });
}
