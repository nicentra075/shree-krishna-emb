import 'package:flutter/material.dart';
import 'package:shree_krishna_core/shree_krishna_core.dart';
import 'package:shree_krishna_design_system/shree_krishna_design_system.dart';
import 'package:shree_krishna_emb/localisations/app_localization.dart';
import 'package:shree_krishna_emb/screens/support/contact_us_screen.dart';

/// Who runs the app. Business details come from [BrandConfig].
class AboutUsScreen extends StatelessWidget {
  const AboutUsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalization.strings;
    final brand = BrandConfig.current;
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppAppBar(
        title: strings.aboutUs,
        onBack: () => Navigator.of(context).pop(),
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => ListView(
            padding: EdgeInsets.all(constraints.maxWidth < 400 ? 12 : 20),
            children: [
              Text(
                strings.appName,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.headlineMedium(
                  color: colorScheme.onSurface,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                strings.aboutUsMessage,
                maxLines: 8,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.bodyMedium(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 16),
              if (brand.businessName.isNotEmpty)
                _detail(
                  context,
                  icon: Icons.storefront_outlined,
                  label: strings.businessNameLabel,
                  value: brand.businessName,
                ),
              if (brand.businessAddress.isNotEmpty)
                _detail(
                  context,
                  icon: Icons.location_on_outlined,
                  label: strings.businessAddressLabel,
                  value: brand.businessAddress,
                ),
              if (ContactUsScreen.isAvailable) ...[
                const SizedBox(height: 12),
                AppButton(
                  label: strings.contactUs,
                  isFullWidth: true,
                  leadingIcon: Icons.support_agent_outlined,
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const ContactUsScreen()),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _detail(
    BuildContext context, {
    required IconData icon,
    required String label,
    required String value,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        leading: Icon(icon, color: colorScheme.primary),
        title: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTextStyles.bodySmall(color: colorScheme.onSurfaceVariant),
        ),
        subtitle: Text(
          value,
          maxLines: 4,
          overflow: TextOverflow.ellipsis,
          style: AppTextStyles.bodyMedium(color: colorScheme.onSurface),
        ),
      ),
    );
  }
}
