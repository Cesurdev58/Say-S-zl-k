import 'package:flutter_test/flutter_test.dart';
import 'package:kelime_islem_game/utils/leaderboard_filter.dart';

void main() {
  test('e-postaya bağlı hesap listelenir', () {
    expect(LeaderboardFilter.isListed({'isGuest': false, 'username': 'Oyuncu'}), isTrue);
  });
  test('varsayılan adlı misafir gizlenir', () {
    expect(LeaderboardFilter.isListed({'isGuest': true, 'username': 'Oyuncu'}), isFalse);
  });
  test('alanı olmayan eski varsayılan adlı profil gizlenir', () {
    expect(LeaderboardFilter.isListed({'username': 'Oyuncu', 'totalScore': 300}), isFalse);
    expect(LeaderboardFilter.isListed({}), isFalse);
  });
  test('adını değiştirmiş misafir ve eski profil listelenir', () {
    expect(LeaderboardFilter.isListed({'isGuest': true, 'username': 'Cesur'}), isTrue);
    expect(LeaderboardFilter.isListed({'username': 'Kelimeci'}), isTrue);
  });
  test('oyuncunun kendisi her zaman görünür', () {
    expect(LeaderboardFilter.isListed({'isGuest': true, 'username': 'Oyuncu'}, isMe: true), isTrue);
  });
}
