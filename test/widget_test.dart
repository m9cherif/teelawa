import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:teelawa/core/arabic.dart';
import 'package:teelawa/core/theme.dart';
import 'package:teelawa/ui/more_screen.dart';

void main() {
  test('normalizeArabic removes diacritics and unifies alef', () {
    expect(normalizeArabic('الرَّحْمَٰنِ'), 'الرحمن');
    expect(normalizeArabic('أ إ آ ٱ'), 'ا ا ا ا');
  });

  test('tokenizeArabic drops empty tokens', () {
    final tokens = tokenizeArabic('بِسْمِ  اللَّهِ');
    expect(tokens, ['بسم', 'الله']);
  });

  testWidgets('MoreScreen renders with the material_ui theme', (tester) async {
    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.light, home: const MoreScreen()),
    );
    expect(find.text('المزيد'), findsOneWidget);
    expect(find.text('تلاوة'), findsOneWidget);
    expect(find.text('الإعدادات'), findsOneWidget);
  });
}
