import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/ma_dotted_background.dart';
import '../widgets/ma_onboarding_button.dart';
import '../widgets/ma_onboarding_journey_shell.dart';

/// Appears once in the signed-out entry flow, after the existing Splash
/// animation and before Login. Dot Motion is owned by the journey shell.
class MaIntroductionScreen extends StatelessWidget {
  const MaIntroductionScreen({super.key, required this.onContinue});

  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    final embedded = MaOnboardingJourneyScope.isActive(context);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
        systemNavigationBarColor: AppColors.splashBackground,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
      child: Scaffold(
        key: const Key('ma_introduction_screen'),
        backgroundColor:
            embedded ? Colors.transparent : AppColors.splashBackground,
        body: Stack(
          fit: StackFit.expand,
          children: [
            if (!embedded) const MaDottedBackground(),
            SafeArea(
              bottom: false,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final bottomInset = MediaQuery.paddingOf(context).bottom;
                  final footerHorizontal = (constraints.maxWidth * 0.116)
                      .clamp(24.0, 50.0)
                      .toDouble();

                  return Column(
                    children: [
                      Expanded(
                        child: LayoutBuilder(
                          builder: (context, viewport) {
                            return SingleChildScrollView(
                              key: const Key('ma_introduction_scroll'),
                              child: ConstrainedBox(
                                constraints: BoxConstraints(
                                  minHeight: viewport.maxHeight,
                                ),
                                child: Center(
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 28,
                                      vertical: 32,
                                    ),
                                    child: Text.rich(
                                      const TextSpan(
                                        children: [
                                          TextSpan(
                                            text: 'MA is not a social app.\n',
                                            style: TextStyle(
                                              color: AppColors.white,
                                            ),
                                          ),
                                          TextSpan(
                                            text:
                                                'MA is a place for art and design to live. '
                                                'Free from ads, politics, followers and '
                                                'likes, social influencers, advertorials, '
                                                'comments, and rants, MA is a platform for '
                                                'discovery, events, commissions, and '
                                                'inspiration. It is the digital space the '
                                                'visual art and design community needs.',
                                            style: TextStyle(
                                              color: AppColors.primary,
                                            ),
                                          ),
                                        ],
                                      ),
                                      key: const Key('ma_introduction_statement'),
                                      textAlign: TextAlign.left,
                                      style: AppTextStyles.onboardingHeading
                                          .copyWith(fontSize: 26, height: 1.3),
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                      Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: footerHorizontal,
                        ),
                        child: MaOnboardingButton(
                          key: const Key('ma_introduction_continue_button'),
                          label: 'Click to Continue',
                          onPressed: onContinue,
                          filled: false,
                          height: 53,
                        ),
                      ),
                      SizedBox(height: math.max(50.0, bottomInset + 20.0)),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
