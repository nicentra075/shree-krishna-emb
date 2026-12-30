import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shree_krishna_design_system/shree_krishna_design_system.dart';
import 'package:shree_krishna_emb_admin/bloc/design_store/ai_design_cubit.dart';
import 'package:shree_krishna_emb_admin/bloc/design_store/ai_garments_cubit.dart';
import 'package:shree_krishna_emb_admin/core/di/service_locator.dart';
import 'package:shree_krishna_emb_admin/core/utils/responsive_snackbar.dart';
import 'package:shree_krishna_emb_admin/domain/entities/ai_design.dart';
import 'package:shree_krishna_emb_admin/domain/entities/ai_garment.dart';
import 'package:shree_krishna_emb_admin/domain/entities/design.dart';
import 'package:shree_krishna_emb_admin/l10n/app_localization.dart';
import 'package:shree_krishna_emb_admin/l10n/locales/locale_base.dart';
import 'package:shree_krishna_emb_admin/screens/design_store/dialogs/garments_dialog.dart';
import 'package:shree_krishna_emb_admin/screens/design_store/widgets/design_file_field.dart';
import 'package:shree_krishna_emb_admin/screens/design_store/widgets/design_file_thumb.dart';
import 'package:shree_krishna_emb_admin/screens/design_store/widgets/form_section.dart';
import 'package:shree_krishna_emb_admin/screens/design_store/widgets/image_picker_field.dart';
import 'package:shree_krishna_emb_admin/screens/design_store/widgets/image_viewer.dart';

/// Creates a model photo from a design photo, or a model photo plus the design
/// details from an EMB file. Returns what the person approved, or null.
///
/// [photos] and [files] are the ones already on the design form. Only admins
/// may change the garment types ([canManageGarments]).
Future<AiDesignResult?> showAiGenerateDialog(
  BuildContext context, {
  List<String> photos = const [],
  List<DesignFileRef> files = const [],
  bool canManageGarments = false,
}) {
  return showDialog<AiDesignResult>(
    context: context,
    barrierDismissible: false, // a stray tap would lose the photo
    builder: (_) => MultiBlocProvider(
      providers: [
        BlocProvider(create: (_) => getIt<AiDesignCubit>()),
        BlocProvider(create: (_) => getIt<AiGarmentsCubit>()..load()),
      ],
      child: AiGenerateDialog(
        photos: photos,
        files: files,
        canManageGarments: canManageGarments,
      ),
    ),
  );
}

class AiGenerateDialog extends StatefulWidget {
  final List<String> photos;
  final List<DesignFileRef> files;
  final bool canManageGarments;

  const AiGenerateDialog({
    super.key,
    this.photos = const [],
    this.files = const [],
    this.canManageGarments = false,
  });

  @override
  State<AiGenerateDialog> createState() => _AiGenerateDialogState();
}

class _AiGenerateDialogState extends State<AiGenerateDialog> {
  final _notes = TextEditingController();
  final _name = TextEditingController();
  final _description = TextEditingController();
  final _scroll = ScrollController();

  late final List<String> _photos = widget.photos
      .where(isAiSourcePhoto)
      .toList();
  late final List<DesignFileRef> _files = widget.files
      .where((f) => f.format == 'EMB' && f.path.isNotEmpty)
      .toList();

  bool _fromEmb = false;
  late String? _photo = _photos.firstOrNull;
  late DesignFileRef? _file = _files.firstOrNull;
  String? _garmentId;
  bool _useAsCover = true;

  @override
  void dispose() {
    _notes.dispose();
    _name.dispose();
    _description.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// The chosen garment, or the first one when none is (or it was deleted).
  AiGarment _garment(List<AiGarment> items) => items.firstWhere(
    (g) => g.id == _garmentId,
    orElse: () => items.firstOrNull ?? kBuiltInGarments.first,
  );

  /// Changes an input and drops results that no longer match it.
  void _change(VoidCallback update) {
    setState(update);
    context.read<AiDesignCubit>().clear();
  }

  /// Details already read from the file stay on screen.
  void _selectPhoto(String? url) {
    setState(() => _photo = url);
    context.read<AiDesignCubit>().clearImage();
  }

  Future<void> _addPhoto() async {
    final urls = await showAddImageChooser(context);
    if (urls == null || urls.isEmpty || !mounted) return;
    final url = urls.first;
    if (!isStoredImageUrl(url)) {
      ResponsiveSnackbar.showError(
        AppLocalization.strings.aiStoredPhotosOnly,
        context,
      );
      return;
    }
    if (!_photos.contains(url)) _photos.add(url);
    _selectPhoto(url);
  }

  Future<void> _chooseEmb() async {
    final chosen = await showDesignFileChooser(context, format: 'EMB');
    if (chosen == null || !mounted) return;
    final file = chosen
        .where((f) => f.format == 'EMB' && f.path.isNotEmpty)
        .firstOrNull;
    if (file == null) {
      ResponsiveSnackbar.showError(AppLocalization.strings.aiOnlyEmb, context);
      return;
    }
    _change(() => _file = file);
  }

  void _viewPhoto(Uint8List photo) => showImageViewer(
    context,
    image: MemoryImage(photo),
    title: AppLocalization.strings.aiModelPhoto,
  );

  Future<void> _generate() => context.read<AiDesignCubit>().generate(
    garment: _garment(context.read<AiGarmentsCubit>().state.items),
    photoUrl: _photo,
    filePath: _fromEmb ? _file?.path : null,
    notes: _notes.text.trim(),
  );

  Future<void> _use(AiDesignState state) async {
    final takesPhoto = state.image != null && (!_fromEmb || _useAsCover);
    String? cover;
    if (takesPhoto) {
      cover = await context.read<AiDesignCubit>().saveImage();
      if (cover == null || !mounted) return; // the error is already shown
    }
    Navigator.pop(
      context,
      AiDesignResult(
        coverUrl: cover,
        photoUrl: _photo,
        file: _fromEmb ? _file : null,
        info: state.info,
        name: _fromEmb ? _name.text.trim() : '',
        description: _fromEmb ? _description.text.trim() : '',
      ),
    );
  }

  void _onState(BuildContext context, AiDesignState state) {
    // Progress, results and errors appear below the inputs.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalization.strings;
    final colorScheme = Theme.of(context).colorScheme;
    final screen = MediaQuery.of(context).size;
    final small = screen.width < 600;

    return MultiBlocListener(
      listeners: [
        BlocListener<AiDesignCubit, AiDesignState>(
          listenWhen: (a, b) => a.step != b.step,
          listener: _onState,
        ),
        // New details replace the text; a new photo alone keeps edits.
        BlocListener<AiDesignCubit, AiDesignState>(
          listenWhen: (a, b) => b.info != null && a.info != b.info,
          listener: (_, state) {
            _name.text = state.info!.suggestedName ?? state.info!.title ?? '';
            _description.text = state.info!.suggestedDescription ?? '';
          },
        ),
      ],
      child: BlocBuilder<AiDesignCubit, AiDesignState>(
        builder: (context, state) => PopScope(
          canPop: state.step != AiDesignStep.saving,
          child: Dialog(
            backgroundColor: colorScheme.surface,
            insetPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 24,
            ),
            child: Container(
              width: small ? screen.width - 32 : 560,
              constraints: BoxConstraints(maxHeight: screen.height * 0.9),
              padding: EdgeInsets.all(small ? 16 : 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    strings.generateWithAi,
                    style: AppTextStyles.headlineMedium(
                      color: colorScheme.primary,
                      fontWeight: FontWeight.w700,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 16),
                  Flexible(
                    child: SingleChildScrollView(
                      controller: _scroll,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Inputs can't change while a request is running.
                          AbsorbPointer(
                            absorbing: state.isBusy,
                            child: _inputs(strings, colorScheme),
                          ),
                          ..._results(state, strings, colorScheme),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  _actions(state, strings),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _inputs(LocaleStrings strings, ColorScheme colorScheme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            AppChip(
              label: strings.aiFromPhoto,
              icon: Icons.photo_outlined,
              selected: !_fromEmb,
              onTap: () => _change(() => _fromEmb = false),
            ),
            AppChip(
              label: strings.aiFromEmb,
              icon: Icons.insert_drive_file_outlined,
              selected: _fromEmb,
              onTap: () => _change(() => _fromEmb = true),
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (_fromEmb) ...[
          LabeledField(
            label: strings.aiEmbFile,
            isRequired: true,
            child: Row(
              children: [
                if (_file != null) ...[
                  DesignFileThumb(
                    path: _file!.path,
                    name: _file!.name,
                    size: 72,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      _file!.name,
                      style: AppTextStyles.bodyMedium(
                        color: colorScheme.onSurface,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                Flexible(
                  child: AppButton(
                    label: strings.aiChooseEmb,
                    size: AppButtonSize.small,
                    variant: AppButtonVariant.outlined,
                    onPressed: _chooseEmb,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
        LabeledField(
          label: _fromEmb
              ? strings.aiDesignPhotoOptional
              : strings.aiDesignPhoto,
          isRequired: !_fromEmb,
          child: _photoPicker(strings, colorScheme),
        ),
        const SizedBox(height: 16),
        _garmentPicker(strings, colorScheme),
        const SizedBox(height: 16),
        LabeledField(
          label: strings.aiNotes,
          child: AppTextField(
            controller: _notes,
            hint: strings.aiNotesHint,
            borderColor: fieldBorderColor(context),
          ),
        ),
      ],
    );
  }

  Widget _garmentPicker(LocaleStrings strings, ColorScheme colorScheme) {
    final items = context.watch<AiGarmentsCubit>().state.items;
    final chosen = _garment(items);
    return LabeledField(
      label: strings.aiGarment,
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          for (final g in items)
            AppChip(
              label: garmentLabel(g),
              selected: g.id == chosen.id,
              onTap: () => setState(() => _garmentId = g.id),
            ),
          if (widget.canManageGarments)
            TextButton.icon(
              onPressed: () => showGarmentsDialog(context),
              icon: const Icon(Icons.tune, size: 18),
              label: Text(
                strings.manageGarments,
                style: AppTextStyles.labelMedium(
                  color: colorScheme.primary,
                  fontWeight: FontWeight.w600,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
        ],
      ),
    );
  }

  Widget _photoPicker(LocaleStrings strings, ColorScheme colorScheme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _fromEmb ? strings.aiEmbPhotoHelp : strings.aiPhotoHelp,
          style: AppTextStyles.bodySmall(color: colorScheme.onSurfaceVariant),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final url in _photos)
              _tile(
                colorScheme,
                selected: url == _photo,
                // In EMB mode the photo is optional, so a second tap clears it.
                onTap: () =>
                    _selectPhoto(_fromEmb && url == _photo ? null : url),
                child: AppNetworkImage(imageUrl: url, fit: BoxFit.cover),
              ),
            Tooltip(
              message: strings.addImage,
              child: _tile(
                colorScheme,
                onTap: _addPhoto,
                child: Icon(
                  Icons.add_photo_alternate_outlined,
                  color: colorScheme.primary,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _tile(
    ColorScheme colorScheme, {
    required VoidCallback onTap,
    required Widget child,
    bool selected = false,
  }) {
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          width: 72,
          height: 72,
          clipBehavior: Clip.antiAlias,
          foregroundDecoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: selected
                  ? colorScheme.primary
                  : colorScheme.outline.withValues(alpha: 0.4),
              width: selected ? 3 : 1,
            ),
          ),
          decoration: BoxDecoration(
            color: colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(8),
          ),
          child: child,
        ),
      ),
    );
  }

  List<Widget> _results(
    AiDesignState state,
    LocaleStrings strings,
    ColorScheme colorScheme,
  ) {
    final info = _fromEmb ? state.info : null;
    final busyText = switch (state.step) {
      AiDesignStep.reading => strings.aiReading,
      AiDesignStep.drawing => strings.aiDrawing,
      _ => null,
    };
    return [
      if (info != null) ...[
        const SizedBox(height: 20),
        _details(info, strings, colorScheme),
      ],
      if (busyText != null) ...[
        const SizedBox(height: 20),
        Text(
          busyText,
          style: AppTextStyles.bodyMedium(color: colorScheme.onSurfaceVariant),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            minHeight: 6,
            backgroundColor: colorScheme.surfaceContainerHighest,
            color: colorScheme.primary,
          ),
        ),
      ],
      if (state.image != null) ...[
        const SizedBox(height: 20),
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 420),
            child: InkWell(
              onTap: () => _viewPhoto(state.image!),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.memory(
                  state.image!,
                  fit: BoxFit.contain,
                  gaplessPlayback: true,
                  semanticLabel: strings.coverImage,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Center(
          child: AppButton(
            label: strings.viewLarger,
            leadingIcon: Icons.zoom_in,
            size: AppButtonSize.small,
            variant: AppButtonVariant.outlined,
            onPressed: () => _viewPhoto(state.image!),
          ),
        ),
        const SizedBox(height: 12),
        _note(strings.aiCheckPhoto, colorScheme),
        if (_fromEmb)
          CheckboxListTile(
            value: _useAsCover,
            onChanged: (v) => setState(() => _useAsCover = v ?? true),
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            title: Text(
              strings.aiUseAsCover,
              style: AppTextStyles.bodyMedium(color: colorScheme.onSurface),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ] else if (info != null &&
          !state.isBusy &&
          !info.previewIsClear &&
          _photo == null) ...[
        const SizedBox(height: 16),
        _note(strings.aiNeedsPhoto, colorScheme),
      ],
      // Shown here because a snackbar would be hidden behind this dialog.
      if (state.error != null) ...[
        const SizedBox(height: 16),
        _note(state.error!, colorScheme, isError: true),
      ],
    ];
  }

  Widget _details(
    DesignFileInfo info,
    LocaleStrings strings,
    ColorScheme colorScheme,
  ) {
    final rows = [
      (strings.stitchCount, info.stitchCount > 0 ? '${info.stitchCount}' : ''),
      (
        strings.aiSize,
        info.heightMm > 0 ? '${info.heightMm} × ${info.widthMm} mm' : '',
      ),
      (strings.colorOrNeedleCount, info.colorText),
      (strings.aiThreadColors, info.threadColors.join(', ')),
    ].where((r) => r.$2.isNotEmpty);
    return FormSection(
      icon: Icons.fact_check_outlined,
      title: strings.aiFileDetails,
      children: [
        if (info.preview != null) ...[
          Center(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: InkWell(
                onTap: () => showImageViewer(
                  context,
                  image: MemoryImage(info.preview!),
                  title: _file?.name ?? strings.aiEmbFile,
                ),
                child: Image.memory(
                  info.preview!,
                  height: 140,
                  fit: BoxFit.contain,
                  gaplessPlayback: true,
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],
        for (final (label, value) in rows)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    label,
                    style: AppTextStyles.bodySmall(
                      color: colorScheme.onSurfaceVariant,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    value,
                    style: AppTextStyles.bodyMedium(
                      color: colorScheme.onSurface,
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 8),
        LabeledField(
          label: strings.designName,
          child: AppTextField(
            controller: _name,
            hint: strings.designNameHint,
            borderColor: fieldBorderColor(context),
          ),
        ),
        const SizedBox(height: 12),
        LabeledField(
          label: strings.descriptionLabel,
          child: AppTextField(
            controller: _description,
            hint: strings.descriptionHint,
            maxLines: 4,
            keyboardType: TextInputType.multiline,
            borderColor: fieldBorderColor(context),
          ),
        ),
        if (info.aiNote != null) ...[
          const SizedBox(height: 12),
          _note(info.aiNote!, colorScheme),
        ],
      ],
    );
  }

  Widget _note(String text, ColorScheme colorScheme, {bool isError = false}) =>
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            isError ? Icons.error_outline : Icons.info_outline,
            size: 18,
            color: isError ? colorScheme.error : colorScheme.primary,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: AppTextStyles.bodySmall(
                color: isError ? colorScheme.error : colorScheme.onSurface,
              ),
              maxLines: 5,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      );

  Widget _actions(AiDesignState state, LocaleStrings strings) {
    final hasResult = _fromEmb ? state.info != null : state.image != null;
    final info = state.info;
    // With the text written and no usable picture, only a photo helps.
    final needsPhoto =
        info != null &&
        info.suggestedName != null &&
        !info.previewIsClear &&
        _photo == null;
    final canGenerate =
        !state.isBusy &&
        !needsPhoto &&
        (_fromEmb ? _file != null : _photo != null);
    final cancel = TextButton(
      onPressed: state.step == AiDesignStep.saving
          ? null
          : () => Navigator.pop(context),
      child: Text(strings.cancel, maxLines: 1, overflow: TextOverflow.ellipsis),
    );
    final generate = AppButton(
      label: state.image != null ? strings.aiTryAgain : strings.aiGenerate,
      leadingIcon: state.image != null ? Icons.refresh : Icons.auto_awesome,
      variant: hasResult ? AppButtonVariant.outlined : AppButtonVariant.primary,
      isFullWidth: true,
      onPressed: canGenerate ? _generate : null,
    );
    if (!hasResult) {
      return Row(
        children: [
          cancel,
          const SizedBox(width: 12),
          Expanded(child: generate),
        ],
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AppButton(
          label: strings.aiUseThis,
          leadingIcon: Icons.check,
          isFullWidth: true,
          isLoading: state.step == AiDesignStep.saving,
          onPressed: state.isBusy ? null : () => _use(state),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(child: cancel),
            const SizedBox(width: 12),
            Expanded(child: generate),
          ],
        ),
      ],
    );
  }
}
