import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:shree_krishna_design_system/shree_krishna_design_system.dart';
import 'package:shree_krishna_emb_admin/bloc/media/media_manager_cubit.dart';
import 'package:shree_krishna_emb_admin/core/utils/app_breakpoints.dart';
import 'package:shree_krishna_emb_admin/core/utils/file_saver.dart';
import 'package:shree_krishna_emb_admin/core/utils/responsive_snackbar.dart';
import 'package:shree_krishna_emb_admin/domain/entities/media_item.dart';
import 'package:shree_krishna_emb_admin/l10n/app_localization.dart';
import 'package:shree_krishna_emb_admin/screens/design_store/widgets/catalog_scaffold.dart';
import 'package:shree_krishna_emb_admin/utils/app_formatters.dart';

/// Every image and design file in the store, with the designs using it.
/// Content only (no Scaffold), shown next to the dashboard sidebar.
class MediaContentView extends StatelessWidget {
  const MediaContentView({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => GetIt.instance<MediaManagerCubit>()..load(),
      child: const _MediaBody(),
    );
  }
}

class _MediaBody extends StatefulWidget {
  const _MediaBody();

  @override
  State<_MediaBody> createState() => _MediaBodyState();
}

class _MediaBodyState extends State<_MediaBody> {
  // Keeps the typed text when the layout changes, e.g. on rotation.
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalization.strings;
    final colorScheme = Theme.of(context).colorScheme;

    return BlocBuilder<MediaManagerCubit, MediaManagerState>(
      builder: (context, state) {
        final cubit = context.read<MediaManagerCubit>();
        final all = state.visible;
        final totalPages = all.isEmpty
            ? 1
            : (all.length / state.pageSize).ceil();
        final page = state.page.clamp(1, totalPages);
        final items = all
            .skip((page - 1) * state.pageSize)
            .take(state.pageSize)
            .toList();
        final kinds = SegmentedButton<MediaKind>(
          showSelectedIcon: false,
          style: SegmentedButton.styleFrom(
            selectedBackgroundColor: colorScheme.secondary,
            selectedForegroundColor: colorScheme.onSecondary,
          ),
          segments: [
            ButtonSegment(
              value: MediaKind.image,
              label: Text(
                strings.images,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            ButtonSegment(
              value: MediaKind.designFile,
              label: Text(
                strings.designFiles,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
          selected: {state.kind},
          onSelectionChanged: (s) => cubit.setKind(s.first),
        );
        final unusedOnly = FilterChip(
          label: Text(
            strings.notUsed,
            style: AppTextStyles.labelMedium(
              color: state.unusedOnly
                  ? colorScheme.onSecondary
                  : colorScheme.onSurface,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          selected: state.unusedOnly,
          checkmarkColor: colorScheme.onSecondary,
          onSelected: cubit.setUnusedOnly,
        );
        final search = AppTextField(
          controller: _searchController,
          hint: strings.searchMediaHint,
          prefixIcon: const Icon(Icons.search, size: 18),
          onChanged: cubit.setSearch,
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!AppBreakpoints.isMobile(context))
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
                child: Text(
                  strings.media,
                  style: AppTextStyles.headlineMedium(
                    color: colorScheme.primary,
                    fontWeight: FontWeight.w900,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            Expanded(
              child: CatalogScaffold(
                status: state.status,
                isEmpty: all.isEmpty,
                emptyText: strings.noMediaFound,
                onRetry: cubit.load,
                itemCount: items.length,
                isGrid: true,
                currentPage: page,
                totalPages: totalPages,
                onPageChanged: cubit.setPage,
                pageSize: state.pageSize,
                onPageSizeChanged: cubit.setPageSize,
                headerLeading: [
                  kinds,
                  SizedBox(width: 240, child: search),
                  unusedOnly,
                ],
                compactHeader: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    kinds,
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(child: search),
                        const SizedBox(width: 8),
                        unusedOnly,
                      ],
                    ),
                  ],
                ),
                itemBuilder: (context, index) => _card(context, items[index]),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _card(BuildContext context, MediaItem item) {
    final isFile = item.kind == MediaKind.designFile;
    return CatalogGridCard(
      imageUrl: item.previewUrl,
      placeholderIcon: isFile
          ? Icons.insert_drive_file_outlined
          : Icons.image_outlined,
      title: _useLabel(item),
      subtitle: item.name,
      badge: isFile ? CatalogBadge(label: item.format) : null,
      onTap: () => _openPreview(context, item),
      actions: _MediaActions(item: item),
    );
  }

  void _openPreview(BuildContext context, MediaItem item) {
    final cubit = context.read<MediaManagerCubit>();
    showDialog<void>(
      context: context,
      builder: (_) => BlocProvider.value(
        value: cubit,
        child: _MediaPreviewDialog(item: item),
      ),
    );
  }
}

String _placeLabel(MediaUse use) {
  final strings = AppLocalization.strings;
  final place = switch (use.place) {
    MediaPlace.collection => strings.collections,
    MediaPlace.category => strings.categories,
    MediaPlace.homeLayout => strings.homeLayout,
  };
  return use.name.isEmpty ? place : '$place: ${use.name}';
}

/// The codes of the designs using [item], or wherever else it is used.
String _useLabel(MediaItem item) => item.isUsed
    ? [...item.designCodes, ...item.otherUses.map(_placeLabel)].join(', ')
    : AppLocalization.strings.notUsed;

/// Download and delete. [onDeleted] runs once the file is gone.
class _MediaActions extends StatelessWidget {
  final MediaItem item;
  final VoidCallback? onDeleted;
  const _MediaActions({required this.item, this.onDeleted});

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalization.strings;
    final colorScheme = Theme.of(context).colorScheme;
    final busy = context.select<MediaManagerCubit, bool>(
      (c) => c.state.busy.contains(item.key),
    );
    if (busy) {
      return const SizedBox(
        width: 40,
        height: 40,
        child: Padding(
          padding: EdgeInsets.all(10),
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: strings.download,
          icon: Icon(
            Icons.download_outlined,
            size: 20,
            color: colorScheme.primary,
          ),
          onPressed: () => _download(context),
        ),
        IconButton(
          tooltip: strings.delete,
          icon: Icon(Icons.delete_outline, size: 20, color: colorScheme.error),
          onPressed: () => _delete(context),
        ),
      ],
    );
  }

  Future<void> _download(BuildContext context) async {
    final strings = AppLocalization.strings;
    final bytes = await context.read<MediaManagerCubit>().download(item);
    var saved = false;
    var failed = bytes == null;
    if (bytes != null) {
      try {
        saved = await saveBytes(bytes, item.downloadName);
      } catch (_) {
        failed = true;
      }
    }
    if (!context.mounted) return;
    if (failed) {
      ResponsiveSnackbar.showError(strings.downloadFailed, context);
    } else if (saved) {
      ResponsiveSnackbar.showSuccess(strings.downloadSaved, context);
    }
  }

  Future<void> _delete(BuildContext context) async {
    final strings = AppLocalization.strings;
    final cubit = context.read<MediaManagerCubit>();
    if (item.otherUses.isNotEmpty) {
      await AppDialog.showInfo(
        context,
        title: strings.cannotDeleteMedia,
        message: strings.mediaUsedElsewhere(
          item.otherUses.map(_placeLabel).join('\n'),
        ),
        dismissLabel: strings.ok,
      );
      return;
    }
    final codes = item.designCodes;
    final shown = codes.take(5).join(', ');
    final list = codes.length > 5 ? '$shown +${codes.length - 5}' : shown;
    final confirmed = await AppDialog.showConfirm(
      context,
      title: strings.delete,
      message: [
        item.name,
        if (codes.isNotEmpty)
          item.kind == MediaKind.image
              ? strings.deleteUsedImageMessage(list)
              : strings.deleteUsedFileMessage(list),
        strings.deletePermanentMessage,
      ].join('\n\n'),
      confirmLabel: strings.delete,
      cancelLabel: strings.cancel,
      isDestructive: true,
    );
    if (confirmed != true) return;
    final result = await cubit.remove(item);
    if (!context.mounted) return;
    switch (result) {
      case MediaDeleteResult.deleted:
        ResponsiveSnackbar.showSuccess(strings.deleteSuccess, context);
        onDeleted?.call();
      case MediaDeleteResult.failed:
        ResponsiveSnackbar.showError(strings.deleteError, context);
      case MediaDeleteResult.usesChanged:
        ResponsiveSnackbar.showError(strings.mediaUsesChanged, context);
    }
  }
}

class _MediaPreviewDialog extends StatelessWidget {
  final MediaItem item;
  const _MediaPreviewDialog({required this.item});

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalization.strings;
    final colorScheme = Theme.of(context).colorScheme;
    final details = [
      if (item.format.isNotEmpty) item.format,
      if (item.sizeBytes > 0) AppFormatters.fileSize(item.sizeBytes),
    ].join('  •  ');
    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 800, maxHeight: 760),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      item.name,
                      style: AppTextStyles.labelMedium(
                        color: colorScheme.onSurface,
                        fontWeight: FontWeight.w700,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    tooltip: strings.close,
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Expanded(
                child: ClipRect(
                  child: InteractiveViewer(
                    maxScale: 6,
                    child: AppNetworkImage(
                      imageUrl: item.previewUrl,
                      fit: BoxFit.contain,
                      width: double.infinity,
                      height: double.infinity,
                      placeholderIcon: Icons.insert_drive_file_outlined,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.isUsed
                              ? '${strings.usedIn}: ${_useLabel(item)}'
                              : strings.notUsed,
                          style: AppTextStyles.bodyMedium(
                            color: colorScheme.onSurface,
                          ),
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (details.isNotEmpty)
                          Text(
                            details,
                            style: AppTextStyles.bodySmall(
                              color: colorScheme.onSurfaceVariant,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                      ],
                    ),
                  ),
                  _MediaActions(
                    item: item,
                    onDeleted: () => Navigator.pop(context),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
