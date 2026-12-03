import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ma_motion_mobile/core/theme/app_colors.dart';
import 'package:ma_motion_mobile/core/theme/app_text_styles.dart';
import 'package:ma_motion_mobile/features/onboarding/presentation/screens/ma_introduction_screen.dart';
import 'package:ma_motion_mobile/features/onboarding/presentation/widgets/ma_onboarding_button.dart';
import 'package:ma_motion_mobile/features/onboarding/presentation/widgets/ma_onboarding_journey_shell.dart';
import 'package:ma_motion_mobile/features/onboarding/presentation/widgets/ma_role_selection_wandering_dots.dart';

void main() {
  testWidgets('intro displays client copy and starts twelve-second Dot Motion',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var continued = false;

    await tester.pumpWidget(MaterialApp(
      home: MaOnboardingJourneyShell(
        location: '/intro',
        child: MaIntroductionScreen(onContinue: () => continued = true),
      ),
    ));

    expect(find.byKey(const Key('ma_introduction_screen')), findsOneWidget);
    final statement = tester.widget<Text>(
      find.byKey(const Key('ma_introduction_statement')),
    );
    expect(statement.textSpan!.toPlainText(),
        startsWith('MA is not a social app.\nMA is a place for art and design'));
    expect(statement.textSpan!.toPlainText(),
        contains('the visual art and design community needs.'));
    expect(statement.style?.fontFamily, AppTextStyles.displayFontFamily);
    expect(statement.style?.height, 1.3);
    expect(statement.style?.fontSize, 34);
    expect(statement.style, AppTextStyles.onboardingHeading);

    final dots = tester.widget<MaRoleSelectionWanderingDots>(
      find.byType(MaRoleSelectionWanderingDots),
    );
    final animation = dots.progress as AnimationController;
    expect(animation.duration, const Duration(seconds: 12));
    await tester.pump(const Duration(milliseconds: 100));
    expect(animation.value, greaterThan(0));

    final continueButton = tester.widget<MaOnboardingButton>(
      find.byKey(const Key('ma_introduction_continue_button')),
    );
    expect(continueButton.height, 53);
    expect(continueButton.filled, isFalse);
    expect(continueButton.subdued, isFalse);
    expect(
      tester.getSize(find.byKey(const Key('ma_introduction_continue_button'))).height,
      53,
    );
    final outline = tester.widget<OutlinedButton>(
      find.descendant(
        of: find.byKey(const Key('ma_introduction_continue_button')),
        matching: find.byType(OutlinedButton),
      ),
    );
    expect(outline.style?.side?.resolve({})?.color, AppColors.primary);

    await tester.tap(find.text('Click to Continue'));
    expect(continued, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('long copy scrolls without hiding the Continue button',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 568));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(MaterialApp(
      home: MaOnboardingJourneyShell(
        location: '/intro',
        child: MaIntroductionScreen(onContinue: () {}),
      ),
    ));

    expect(find.byKey(const Key('ma_introduction_scroll')), findsOneWidget);
    expect(find.byKey(const Key('ma_introduction_continue_button')), findsOneWidget);
    expect(
      tester.getBottomLeft(find.byKey(const Key('ma_introduction_continue_button'))).dy,
      lessThan(568),
    );
    expect(tester.takeException(), isNull);
  });
}
