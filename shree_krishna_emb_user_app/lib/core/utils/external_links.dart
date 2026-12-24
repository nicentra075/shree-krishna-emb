import 'package:shree_krishna_design_system/shree_krishna_design_system.dart';
import 'package:shree_krishna_emb/localisations/app_localization.dart';
import 'package:url_launcher/url_launcher.dart';

/// Opens an external link; a failure surfaces as an error toast (D6).
Future<void> openExternalLink(String url) async {
  var opened = false;
  try {
    opened = await launchUrl(
      Uri.parse(url),
      mode: LaunchMode.externalApplication,
    );
  } catch (_) {
    // Reported below, the same as a refused launch.
  }
  if (!opened) {
    AppSnackbar.showError(AppLocalization.strings.somethingWentWrong);
  }
}
