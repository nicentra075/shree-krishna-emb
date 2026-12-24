import 'package:flutter/material.dart';
import 'package:shree_krishna_core/shree_krishna_core.dart';
import 'package:shree_krishna_design_system/shree_krishna_design_system.dart';
import 'package:shree_krishna_emb/core/utils/external_links.dart';
import 'package:shree_krishna_emb/localisations/app_localization.dart';

/// Ways to reach support. Each option shows only when the brand configures it.
class ContactUsScreen extends StatelessWidget {
  const ContactUsScreen({super.key});

  static bool get isAvailable =>
      BrandConfig.current.supportWhatsApp.isNotEmpty ||
      BrandConfig.current.supportEmail.isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalization.strings;
    final brand = BrandConfig.current;

    return Scaffold(
      appBar: AppAppBar(
        title: strings.contactUs,
        onBack: () => Navigator.of(context).pop(),
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => ListView(
            padding: EdgeInsets.all(constraints.maxWidth < 400 ? 12 : 20),
            children: [
              Text(
                strings.contactUsMessage,
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.bodyMedium(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 16),
              if (brand.supportWhatsApp.isNotEmpty)
                _option(
                  context,
                  icon: Icons.chat_outlined,
                  title: strings.whatsappSupport,
                  subtitle: '+${brand.supportWhatsApp}',
                  url: 'https://wa.me/${brand.supportWhatsApp}',
                ),
              if (brand.supportEmail.isNotEmpty)
                _option(
                  context,
                  icon: Icons.mail_outlined,
                  title: strings.emailSupport,
                  subtitle: brand.supportEmail,
                  url: 'mailto:${brand.supportEmail}',
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _option(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required String url,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        onTap: () => openExternalLink(url),
        leading: Icon(icon, color: colorScheme.primary),
        title: Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTextStyles.labelMedium(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          subtitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTextStyles.bodySmall(color: colorScheme.onSurfaceVariant),
        ),
        trailing: Icon(
          Icons.chevron_right,
          color: colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}
