import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kelime_islem_game/widgets/framed_avatar.dart';

Widget _wrap(Widget child) => MaterialApp(home: Scaffold(body: Center(child: child)));

Image _imageWithPath(WidgetTester tester, String prefix) => tester
    .widgetList<Image>(find.byType(Image))
    .firstWhere((img) => (img.image as AssetImage).assetName.startsWith(prefix));

void main() {
  testWidgets('çerçeve avatarın ÜSTÜNDE çizilir ve kutu boyutu sabit kalır', (tester) async {
    await tester.pumpWidget(_wrap(const FramedAvatar(avatar: 'boy', border: 'border_gold', size: 100)));

    expect(tester.getSize(find.byType(FramedAvatar)), const Size(100, 100));

    final stack = tester.widget<Stack>(find.descendant(of: find.byType(FramedAvatar), matching: find.byType(Stack)).first);
    // Stack'te son eleman en üstte çizilir: çerçeve son sırada olmalı.
    expect(stack.children.last, isA<IgnorePointer>());

    final border = _imageWithPath(tester, 'assets/borders/');
    expect((border.image as AssetImage).assetName, 'assets/borders/border_gold.png');
    expect(border.width, 100);

    // Avatar, çerçevenin iç boşluğuna sığacak oranda küçültülür.
    final avatarBox = tester.getSize(find.byType(ClipOval));
    expect(avatarBox.width, closeTo(100 * FramedAvatar.framedRatio, 0.01));
  });

  testWidgets('çerçeve yoksa avatar büyür, kutu boyutu değişmez', (tester) async {
    await tester.pumpWidget(_wrap(const FramedAvatar(avatar: 'girl', border: 'none', size: 100)));

    expect(tester.getSize(find.byType(FramedAvatar)), const Size(100, 100));
    expect(find.byType(IgnorePointer).evaluate().where((e) {
      final w = e.widget as IgnorePointer;
      return w.child is Image;
    }), isEmpty);
    expect(tester.getSize(find.byType(ClipOval)).width, closeTo(100 * FramedAvatar.plainRatio, 0.01));
  });

  testWidgets('boş avatar kimliği varsayılan avatara düşer', (tester) async {
    await tester.pumpWidget(_wrap(const FramedAvatar(avatar: '', border: 'none', size: 60)));
    final avatar = _imageWithPath(tester, 'assets/avatars/');
    expect((avatar.image as AssetImage).assetName, 'assets/avatars/boy.png');
  });
}
