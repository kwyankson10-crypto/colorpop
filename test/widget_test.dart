import 'dart:math';

import 'package:colorpop/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('hex round trip', () {
    expect(toHex(const Color(0xFF1A2B3C)), '#1A2B3C');
    expect(fromHex('#1A2B3C'), const Color(0xFF1A2B3C));
  });

  test('every harmony gives 5 colors', () {
    for (final h in Harmony.values) {
      expect(generatePalette(h, Random(2)).length, 5);
    }
  });

  testWidgets('lock keeps a color; favorites persist', (tester) async {
    await tester.pumpWidget(ColorPopApp(skipSplash: true, random: Random(7)));
    await tester.pumpAndSettle();

    String firstHex() => (tester
            .widgetList<Text>(find.textContaining(RegExp(r'^#[0-9A-F]{6}$')))
            .first)
        .data!;
    final before = firstHex();
    await tester.tap(find.byTooltip('Lock color').first);
    await tester.pump();
    await tester.tap(find.text('Generate palette'));
    await tester.pumpAndSettle();
    expect(firstHex(), before);

    await tester.tap(find.byTooltip('Save to favorites'));
    await tester.pumpAndSettle();
    expect((await Store.load()).single.colors.first, before);

    await tester.tap(find.text('Favorites').last);
    await tester.pumpAndSettle();
    expect(find.text(before.substring(1)), findsOneWidget);
  });
}
