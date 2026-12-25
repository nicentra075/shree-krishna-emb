import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:shree_krishna_design_system/shree_krishna_design_system.dart';
import 'package:shree_krishna_emb_admin/bloc/admin_auth/admin_auth_bloc.dart';
import 'package:shree_krishna_emb_admin/bloc/platform_config/platform_config_cubit.dart';
import 'package:shree_krishna_emb_admin/core/utils/responsive_snackbar.dart';
import 'package:shree_krishna_emb_admin/l10n/app_localization.dart';

/// Switch that lets buyers zoom designs before purchase; saves immediately.
class DesignZoomSection extends StatelessWidget {
  const DesignZoomSection({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider<PlatformConfigCubit>(
      create: (_) => GetIt.instance<PlatformConfigCubit>()..load(),
      child: BlocBuilder<PlatformConfigCubit, PlatformConfigState>(
        builder: (context, state) {
          final strings = AppLocalization.strings;
          final colorScheme = Theme.of(context).colorScheme;
          final config = state.config;
          if (config == null) {
            return state.status == PlatformConfigStatus.error
                ? AppButton(
                    label: strings.retry,
                    variant: AppButtonVariant.secondary,
                    onPressed: () => context.read<PlatformConfigCubit>().load(),
                  )
                : const Center(child: AppLoader());
          }
          return Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      strings.zoomBeforePurchase,
                      style: AppTextStyles.bodyMedium(
                        color: colorScheme.onSurface,
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      strings.zoomBeforePurchaseHint,
                      style: AppTextStyles.bodySmall(
                        color: colorScheme.onSurfaceVariant,
                      ),
                      maxLines: 5,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Switch(
                value: config.settings.zoomBeforePurchase,
                onChanged: state.status == PlatformConfigStatus.saving
                    ? null
                    : (value) => _save(context, value),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _save(BuildContext context, bool enabled) async {
    final strings = AppLocalization.strings;
    final cubit = context.read<PlatformConfigCubit>();
    final auth = GetIt.instance<AdminAuthBloc>().state;
    final ok = await cubit.setZoomBeforePurchase(
      enabled: enabled,
      updatedBy: auth is AdminAuthAuthenticated ? auth.adminId : 'admin',
    );
    if (!context.mounted) return;
    ok
        ? ResponsiveSnackbar.showSuccess(strings.settingsSaved, context)
        : ResponsiveSnackbar.showError(
            cubit.state.error ?? strings.error,
            context,
          );
  }
}
