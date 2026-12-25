import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:shree_krishna_design_system/shree_krishna_design_system.dart';
import 'package:shree_krishna_emb_admin/core/utils/responsive_snackbar.dart';
import 'package:shree_krishna_emb_admin/domain/entities/design.dart';
import 'package:shree_krishna_emb_admin/domain/repositories/design_file_repository.dart';
import 'package:shree_krishna_emb_admin/l10n/app_localization.dart';
import 'package:shree_krishna_emb_admin/screens/design_store/widgets/design_file_library_dialog.dart';
import 'package:shree_krishna_emb_admin/screens/design_store/widgets/form_section.dart';
import 'package:shree_krishna_emb_admin/screens/design_store/widgets/upload_zone_dialog.dart';
import 'package:shree_krishna_emb_admin/theme/app_theme.dart';

/// Opens a chooser to attach design source files to a [format] — by uploading
/// from the device or picking from the Design File Library. Returns the chosen
/// files (or null if cancelled). A file whose extension is another known format
/// is tagged with that format instead.
Future<List<DesignFileRef>?> showDesignFileChooser(
  BuildContext context, {
  required String format,
}) {
  return showDialog<List<DesignFileRef>>(
    context: context,
    builder: (_) => _DesignFileChooser(format: format),
  );
}

class _DesignFileChooser extends StatefulWidget {
  final String format;
  const _DesignFileChooser({required this.format});

  @override
  State<_DesignFileChooser> createState() => _DesignFileChooserState();
}

class _DesignFileChooserState extends State<_DesignFileChooser> {
  bool _uploading = false;
  int _index = 0;
  int _total = 0;
  double _progress = 0;

  Future<void> _upload() async {
    final files = await showFileUploadSheet(context);
    if (files == null || files.isEmpty || !mounted) return;
    setState(() {
      _uploading = true;
      _total = files.length;
    });
    final repo = GetIt.instance<DesignFileRepository>();
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final added = <DesignFileRef>[];
    String? error;
    for (var i = 0; i < files.length; i++) {
      setState(() {
        _index = i;
        _progress = 0;
      });
      final f = files[i];
      final format = designFormatFromName(f.name) ?? widget.format;
      try {
        final res = await repo.uploadOne(
          bytes: await f.readAsBytes(),
          filename: f.name,
          timestamp: timestamp,
          format: format,
          seed: i,
          onProgress: (p) {
            if (mounted) setState(() => _progress = p);
          },
        );
        res.fold(
          (fail) => error ??= '${f.name}: ${fail.message}',
          (a) => added.add(
            DesignFileRef(
              format: format,
              name: a.name,
              url: a.url,
              path: a.path,
              sizeBytes: a.sizeBytes,
            ),
          ),
        );
      } catch (e) {
        error ??= '${f.name}: $e';
      }
      if (!mounted) return;
    }
    setState(() => _uploading = false);
    if (error != null) ResponsiveSnackbar.showError(error!, context);
    // Keep whatever uploaded, even when one file failed.
    if (added.isNotEmpty) Navigator.pop(context, added);
  }

  Future<void> _fromLibrary() async {
    final chosen = await showDesignFileLibrary(
      context,
      pickMode: true,
      multiSelect: true,
    );
    if (chosen == null || chosen.isEmpty || !mounted) return;
    Navigator.pop(context, [
      for (final a in chosen)
        DesignFileRef(
          format: designFormatFromName(a.name) ?? widget.format,
          name: a.name,
          url: a.url,
          path: a.path,
          sizeBytes: a.sizeBytes,
        ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalization.strings;
    final colorScheme = Theme.of(context).colorScheme;

    // Leaving mid-upload would lose the files, so wait for it to finish.
    return PopScope(
      canPop: !_uploading,
      child: AlertDialog(
        backgroundColor: colorScheme.surface,
        title: Text(
          '${strings.addDesignFiles} · ${widget.format}',
          style: AppTextStyles.headlineMedium(
            color: Theme.of(context).colorScheme.primary,
            fontWeight: FontWeight.w700,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        content: SizedBox(
          width: 360,
          child: _uploading
              ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: 28),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        strings.uploadingBatch(
                          _index + 1,
                          _total,
                          (_progress * 100).round(),
                        ),
                        style: AppTextStyles.bodyMedium(
                          color: colorScheme.onSurfaceVariant,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 12),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: _progress,
                          minHeight: 6,
                          backgroundColor: colorScheme.surfaceContainerHighest,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                    ],
                  ),
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _option(
                      icon: Icons.upload_outlined,
                      label: strings.uploadFromDevice,
                      onTap: _upload,
                      colorScheme: colorScheme,
                    ),
                    _option(
                      icon: Icons.folder_copy_outlined,
                      label: strings.chooseFromLibrary,
                      onTap: _fromLibrary,
                      colorScheme: colorScheme,
                    ),
                  ],
                ),
        ),
        actions: [
          TextButton(
            onPressed: _uploading ? null : () => Navigator.pop(context),
            child: Text(
              strings.cancel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Widget _option({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    required ColorScheme colorScheme,
  }) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon, color: Theme.of(context).colorScheme.primary),
      title: Text(
        label,
        style: AppTextStyles.bodyMedium(color: colorScheme.onSurface),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      onTap: onTap,
    );
  }
}

/// Multi-select of design formats (DST/EMB/DHE), each holding any number of
/// downloadable source files. Deselecting a format also drops its files.
class DesignFilesField extends StatelessWidget {
  final List<String> formats;
  final List<DesignFileRef> files;
  final ValueChanged<List<String>> onFormatsChanged;
  final ValueChanged<List<DesignFileRef>> onFilesChanged;

  const DesignFilesField({
    super.key,
    required this.formats,
    required this.files,
    required this.onFormatsChanged,
    required this.onFilesChanged,
  });

  List<DesignFileRef> _filesFor(String format) =>
      files.where((f) => f.format == format).toList();

  Future<void> _addFiles(BuildContext context, String format) async {
    final added = await showDesignFileChooser(context, format: format);
    if (added == null || !context.mounted) return;
    final keys = files.map((f) => f.key).toSet();
    // Set.add skips a library file that is already attached.
    final next = [...files, ...added.where((f) => keys.add(f.key))];
    onFilesChanged(next);
    final used = next.map((f) => f.format).toSet();
    onFormatsChanged([
      for (final f in kDesignFormats)
        if (formats.contains(f) || used.contains(f)) f,
    ]);
  }

  Future<void> _toggle(BuildContext context, String format, bool on) async {
    if (on) {
      onFormatsChanged([
        for (final f in kDesignFormats)
          if (f == format || formats.contains(f)) f,
      ]);
      return;
    }
    final count = _filesFor(format).length;
    if (count > 0 && !await _confirmRemove(context, format, count)) return;
    onFilesChanged(files.where((f) => f.format != format).toList());
    onFormatsChanged(formats.where((f) => f != format).toList());
  }

  Future<bool> _confirmRemove(
    BuildContext context,
    String format,
    int count,
  ) async {
    final strings = AppLocalization.strings;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        content: Text(
          strings.removeFormatMessage(format, count),
          maxLines: 4,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              strings.cancel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              strings.delete,
              style: TextStyle(color: Theme.of(ctx).colorScheme.error),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
    return ok ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final fmt in kDesignFormats)
              _chip(context, fmt, formats.contains(fmt), colorScheme),
          ],
        ),
        for (final fmt in formats) ...[
          const SizedBox(height: 12),
          _formatBox(context, fmt, colorScheme),
        ],
      ],
    );
  }

  Widget _chip(
    BuildContext context,
    String fmt,
    bool selected,
    ColorScheme colorScheme,
  ) {
    return FilterChip(
      label: Text(
        fmt,
        style: AppTextStyles.labelMedium(
          color: selected ? AppTheme.primaryDark : colorScheme.onSurface,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      selected: selected,
      showCheckmark: true,
      checkmarkColor: AppTheme.primaryDark,
      backgroundColor: colorScheme.surface,
      selectedColor: AppTheme.primaryDark.withValues(alpha: 0.14),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      side: BorderSide(
        color: selected ? AppTheme.primaryDark : fieldBorderColor(context),
        width: selected ? 1.4 : 1,
      ),
      onSelected: (on) => _toggle(context, fmt, on),
    );
  }

  Widget _formatBox(BuildContext context, String fmt, ColorScheme colorScheme) {
    final strings = AppLocalization.strings;
    final items = _filesFor(fmt);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: fieldBorderColor(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '$fmt · ${strings.filesCount(items.length)}',
                  style: AppTextStyles.labelMedium(
                    color: colorScheme.onSurface,
                    fontWeight: FontWeight.w700,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              AppButton(
                label: strings.addDesignFiles,
                leadingIcon: Icons.attach_file,
                size: AppButtonSize.small,
                onPressed: () => _addFiles(context, fmt),
              ),
            ],
          ),
          for (final file in items) _fileRow(context, file, colorScheme),
        ],
      ),
    );
  }

  Widget _fileRow(
    BuildContext context,
    DesignFileRef file,
    ColorScheme colorScheme,
  ) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: [
          Icon(
            Icons.insert_drive_file_outlined,
            size: 18,
            color: Theme.of(context).colorScheme.primary,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              file.name,
              style: AppTextStyles.bodyMedium(color: colorScheme.onSurface),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          IconButton(
            tooltip: AppLocalization.strings.delete,
            visualDensity: VisualDensity.compact,
            icon: Icon(Icons.close, size: 18, color: colorScheme.error),
            onPressed: () =>
                onFilesChanged(files.where((f) => f != file).toList()),
          ),
        ],
      ),
    );
  }
}
