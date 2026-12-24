import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:shree_krishna_core/shree_krishna_core.dart';
import 'package:shree_krishna_design_system/shree_krishna_design_system.dart';
import 'package:shree_krishna_emb/core/utils/external_links.dart';
import 'package:shree_krishna_emb/localisations/app_localization.dart';

/// "By continuing, you agree to our Terms and Privacy Policy", with links.
/// Shown wherever an account can be created: sign up, and login (Google and
/// phone sign-in create an account there).
class LegalConsentText extends StatefulWidget {
  const LegalConsentText({super.key});

  @override
  State<LegalConsentText> createState() => _LegalConsentTextState();
}

class _LegalConsentTextState extends State<LegalConsentText> {
  final _terms = TapGestureRecognizer()
    ..onTap = () => openExternalLink(BrandConfig.current.termsUrl);
  final _privacy = TapGestureRecognizer()
    ..onTap = () => openExternalLink(BrandConfig.current.privacyPolicyUrl);

  @override
  void dispose() {
    _terms.dispose();
    _privacy.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final brand = BrandConfig.current;
    if (brand.termsUrl.isEmpty || brand.privacyPolicyUrl.isEmpty) {
      return const SizedBox.shrink();
    }
    final strings = AppLocalization.strings;
    final colorScheme = Theme.of(context).colorScheme;
    final linkStyle = AppTextStyles.bodySmall(
      color: colorScheme.primary,
      fontWeight: FontWeight.w700,
    );

    return Center(
      child: Text.rich(
        TextSpan(
          style: AppTextStyles.bodySmall(color: colorScheme.onSurfaceVariant),
          children: [
            TextSpan(text: strings.consentPrefix),
            TextSpan(
              text: strings.termsConditions,
              style: linkStyle,
              recognizer: _terms,
            ),
            TextSpan(text: strings.consentAnd),
            TextSpan(
              text: strings.privacyPolicy,
              style: linkStyle,
              recognizer: _privacy,
            ),
            TextSpan(text: strings.consentSuffix),
          ],
        ),
        textAlign: TextAlign.center,
        maxLines: 4,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}
