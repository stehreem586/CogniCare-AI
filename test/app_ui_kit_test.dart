import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cognicare_ai/core/widgets/app_ui_kit.dart';
import 'package:cognicare_ai/core/widgets/cognicare_bottom_bar.dart';

void main() {
  testWidgets('module tile shows its text and reacts to taps', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AppModuleTile(
            icon: Icons.favorite_rounded,
            title: 'Memory activities',
            subtitle: 'Who is this?',
            onTap: () => taps++,
          ),
        ),
      ),
    );
    expect(find.text('Memory activities'), findsOneWidget);
    expect(find.text('Who is this?'), findsOneWidget);
    await tester.tap(find.text('Memory activities'));
    expect(taps, 1);
  });

  testWidgets('hero card button calls back', (tester) async {
    var pressed = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: AppHeroCard(
              eyebrow: 'DAILY MEMORY CHECK-UP',
              title: 'Six short tests',
              subtitle: 'About 8 minutes.',
              buttonLabel: 'Start check-up',
              onPressed: () => pressed = true,
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Start check-up'));
    expect(pressed, isTrue);
  });

  testWidgets('bottom bar has Home and Profile and reports taps', (tester) async {
    int? tapped;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          bottomNavigationBar: CogniCareBottomBar(onTap: (i) => tapped = i),
        ),
      ),
    );
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Profile'), findsOneWidget);
    await tester.tap(find.text('Profile'));
    expect(tapped, 1);
  });

  test('avatar-free helpers format greeting, date and first name', () {
    expect(AppFormat.greeting(DateTime(2026, 1, 1, 9)), 'Good morning');
    expect(AppFormat.greeting(DateTime(2026, 1, 1, 14)), 'Good afternoon');
    expect(AppFormat.greeting(DateTime(2026, 1, 1, 20)), 'Good evening');
    expect(AppFormat.longDate(DateTime(2026, 12, 5)), 'Saturday, 5 December');
    expect(AppFormat.firstName('Tehreem Saeed'), 'Tehreem');
    expect(AppFormat.firstName('  '), 'there');
  });
}
