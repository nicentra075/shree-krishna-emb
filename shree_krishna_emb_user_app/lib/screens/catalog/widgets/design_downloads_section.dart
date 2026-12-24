import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shree_krishna_design_system/shree_krishna_design_system.dart';
import 'package:shree_krishna_emb/bloc/design_download/design_download_cubit.dart';
import 'package:shree_krishna_emb/data/datasources/firebase_catalog_query_datasource.dart';
import 'package:shree_krishna_emb/domain/entities/design_download.dart';
import 'package:shree_krishna_emb/localisations/app_localization.dart';
import 'package:shree_krishna_emb/theme/app_theme.dart';

/// Files of an owned design: one button for the whole package, plus a download
/// for each file. Only show this to someone who owns the design.
class DesignDownloadsSection extends StatefulWidget {
  final DesignDetail design;
  final DesignDownloadCubit cubit;

  const DesignDownloadsSection({
    super.key,
    required this.design,
    required this.cubit,
  });

  @override
  State<DesignDownloadsSection> createState() => _DesignDownloadsSectionState();
}

class _DesignDownloadsSectionState extends State<DesignDownloadsSection> {
  DesignDetail get design => widget.design;
  DesignDownloadCubit get cubit => widget.cubit;

  /// Android hands the download to the system; iOS stops it with the app.
  bool get _continuesWhenClosed =>
      Theme.of(context).platform == TargetPlatform.android;

  @override
  void initState() {
    super.initState();
    // It may have been started before the app was closed.
    cubit.reconnect();
  }

  void _start({DesignFileDownload? only}) {
    if (cubit.state.isRunning) {
      AppSnackbar.showInfo(AppLocalization.strings.downloadAlreadyRunning);
      return;
    }
    cubit.download(design, only: only);
  }

  Future<void> _open(String folder) async {
    if (!await cubit.openFolder(folder)) {
      AppSnackbar.showInfo(AppLocalization.strings.downloadSavedTo(folder));
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalization.strings;
    final colorScheme = Theme.of(context).colorScheme;
    return BlocConsumer<DesignDownloadCubit, DesignDownload>(
      bloc: cubit,
      listenWhen: (prev, curr) =>
          prev.isRunning != curr.isRunning && curr.designId == design.id,
      listener: (context, state) {
        switch (state.status) {
          case DesignDownloadStatus.done:
            AppSnackbar.showSuccess(strings.downloadComplete);
          case DesignDownloadStatus.notOwned:
            AppSnackbar.showError(strings.downloadNotOwned);
          case DesignDownloadStatus.networkError:
            AppSnackbar.showError(strings.downloadFailed);
          case DesignDownloadStatus.saveError:
            AppSnackbar.showError(strings.downloadSaveFailed);
          case DesignDownloadStatus.running:
            if (!_continuesWhenClosed) {
              AppSnackbar.showInfo(strings.downloadKeepAppOpen);
            }
          case DesignDownloadStatus.idle:
            break;
        }
      },
      builder: (context, state) {
        final mine = state.designId == design.id;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              strings.designFiles,
              style: AppTextStyles.bodyLarge(fontWeight: FontWeight.bold),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 10),
            if (mine && state.isRunning)
              _progress(state, colorScheme)
            else
              AppButton(
                label: strings.downloadAllFiles(design.designFiles.length),
                leadingIcon: Icons.folder_zip_outlined,
                isFullWidth: true,
                onPressed: _start,
              ),
            if (mine && state.folder != null) ...[
              const SizedBox(height: 10),
              Text(
                strings.downloadSavedTo(state.folder!),
                style: AppTextStyles.bodySmall(
                  color: colorScheme.onSurfaceVariant,
                ),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 8),
              AppButton(
                label: strings.openFolder,
                leadingIcon: Icons.folder_open_outlined,
                variant: AppButtonVariant.outlined,
                isFullWidth: true,
                onPressed: () => _open(state.folder!),
              ),
            ],
            const SizedBox(height: 12),
            for (final file in design.designFiles) _fileRow(file, colorScheme),
          ],
        );
      },
    );
  }

  Widget _progress(DesignDownload state, ColorScheme colorScheme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AppLocalization.strings.downloadingFile(
            state.current,
            state.total,
            (state.fraction * 100).round(),
          ),
          style: AppTextStyles.bodyMedium(color: colorScheme.onSurface),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: state.fraction,
            minHeight: 8,
            color: AppTheme.primaryLight,
            backgroundColor: colorScheme.surfaceContainerHighest,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          _continuesWhenClosed
              ? AppLocalization.strings.downloadContinuesHint
              : AppLocalization.strings.downloadKeepAppOpen,
          style: AppTextStyles.bodySmall(color: colorScheme.onSurfaceVariant),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }

  Widget _fileRow(DesignFileDownload file, ColorScheme colorScheme) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.only(left: 12, top: 4, bottom: 4),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: colorScheme.outline.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          if (file.format.isNotEmpty) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: AppTheme.primaryLight.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                file.format,
                style: AppTextStyles.labelSmall(
                  color: AppTheme.primaryLight,
                  fontWeight: FontWeight.w700,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: Text(
              file.name.isEmpty ? file.format : file.name,
              style: AppTextStyles.bodyMedium(color: colorScheme.onSurface),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          IconButton(
            tooltip: AppLocalization.strings.download,
            icon: Icon(Icons.download_outlined, color: AppTheme.primaryLight),
            onPressed: () => _start(only: file),
          ),
        ],
      ),
    );
  }
}
