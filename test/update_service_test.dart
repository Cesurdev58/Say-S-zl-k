import 'package:flutter_test/flutter_test.dart';
import 'package:kelime_islem_game/services/update_service.dart';

void main() {
  test('eski yapı numarası güncelleme ister', () {
    expect(UpdateService.isUpdateRequired(currentBuild: 5, minBuild: 6), isTrue);
  });
  test('aynı ya da yeni yapı numarası geçer', () {
    expect(UpdateService.isUpdateRequired(currentBuild: 6, minBuild: 6), isFalse);
    expect(UpdateService.isUpdateRequired(currentBuild: 7, minBuild: 6), isFalse);
  });
  test('ayar yoksa veya bozuksa oyuncu engellenmez', () {
    expect(UpdateService.isUpdateRequired(currentBuild: 5, minBuild: null), isFalse);
    expect(UpdateService.isUpdateRequired(currentBuild: 5, minBuild: 0), isFalse);
    expect(UpdateService.isUpdateRequired(currentBuild: 0, minBuild: 6), isFalse);
  });
}
