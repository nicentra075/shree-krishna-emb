import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shree_krishna_design_system/shree_krishna_design_system.dart';
import 'package:shree_krishna_emb_admin/bloc/design_store/ai_garments_cubit.dart';
import 'package:shree_krishna_emb_admin/core/utils/responsive_snackbar.dart';
import 'package:shree_krishna_emb_admin/domain/entities/ai_garment.dart';
import 'package:shree_krishna_emb_admin/l10n/app_localization.dart';
import 'package:shree_krishna_emb_admin/screens/design_store/widgets/form_section.dart';
import 'package:uuid/uuid.dart';

/// Built-in garments follow the app's language until they are renamed.
String garmentLabel(AiGarment garment) {
  final strings = AppLocalization.strings;
  if (!kBuiltInGarments.any(
    (g) => g.id == garment.id && g.name == garment.name,
  )) {
    return garment.name;
  }
  return switch (garment.id) {
    'saree' => strings.garmentSaree,
    'kurti' => strings.garmentKurti,
    'lehenga' => strings.garmentLehenga,
    'blouse' => strings.garmentBlouse,
    'gown' => strings.garmentGown,
    _ => garment.name,
  };
}

/// Lets an admin add, edit and delete garment types.
Future<void> showGarmentsDialog(BuildContext context) {
  final cubit = context.read<AiGarmentsCubit>();
  return showDialog<void>(
    context: context,
    builder: (_) =>
        BlocProvider.value(value: cubit, child: const _GarmentsDialog()),
  );
}

class _GarmentsDialog extends StatefulWidget {
  const _GarmentsDialog();

  @override
  State<_GarmentsDialog> createState() => _GarmentsDialogState();
}

class _GarmentsDialogState extends State<_GarmentsDialog> {
  String? _error;

  Future<void> _edit([AiGarment? garment]) {
    setState(() => _error = null);
    final cubit = context.read<AiGarmentsCubit>();
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => BlocProvider.value(
        value: cubit,
        child: _GarmentEditDialog(garment: garment),
      ),
    );
  }

  Future<void> _delete(AiGarment garment) async {
    final strings = AppLocalization.strings;
    setState(() => _error = null);
    final ok = await AppDialog.showConfirm(
      context,
      title: strings.delete,
      message: strings.deleteGarmentMessage(garmentLabel(garment)),
      confirmLabel: strings.delete,
      cancelLabel: strings.cancel,
      isDestructive: true,
    );
    if (ok != true || !mounted) return;
    final error = await context.read<AiGarmentsCubit>().delete(garment.id);
    if (!mounted) return;
    setState(() => _error = error);
    if (error == null) {
      ResponsiveSnackbar.showSuccess(strings.deleteSuccess, context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalization.strings;
    final colorScheme = Theme.of(context).colorScheme;
    final screen = MediaQuery.of(context).size;
    final small = screen.width < 600;
    final state = context.watch<AiGarmentsCubit>().state;
    // The AI dialog always needs something to choose.
    final canDelete = !state.isSaving && state.items.length > 1;

    return Dialog(
      backgroundColor: colorScheme.surface,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Container(
        width: small ? screen.width - 32 : 480,
        constraints: BoxConstraints(maxHeight: screen.height * 0.8),
        padding: EdgeInsets.all(small ? 16 : 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    strings.garmentTypes,
                    style: AppTextStyles.headlineMedium(
                      color: colorScheme.primary,
                      fontWeight: FontWeight.w700,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                IconButton(
                  tooltip: strings.close,
                  icon: Icon(Icons.close, color: colorScheme.onSurfaceVariant),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: state.items.length,
                separatorBuilder: (_, _) => Divider(
                  height: 1,
                  color: colorScheme.onSurface.withValues(alpha: 0.12),
                ),
                itemBuilder: (_, i) => _row(
                  state.items[i],
                  colorScheme,
                  state.isSaving,
                  canDelete,
                ),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                style: AppTextStyles.bodySmall(color: colorScheme.error),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
            ],
            const SizedBox(height: 16),
            AppButton(
              label: strings.addGarment,
              leadingIcon: Icons.add,
              isFullWidth: true,
              onPressed: state.isSaving ? null : _edit,
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(
    AiGarment garment,
    ColorScheme colorScheme,
    bool isSaving,
    bool canDelete,
  ) {
    final strings = AppLocalization.strings;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  garmentLabel(garment),
                  style: AppTextStyles.bodyMedium(
                    color: colorScheme.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (garment.details.isNotEmpty)
                  Text(
                    garment.details,
                    style: AppTextStyles.bodySmall(
                      color: colorScheme.onSurfaceVariant,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
              ],
            ),
          ),
          IconButton(
            tooltip: strings.edit,
            icon: const Icon(Icons.edit_outlined, size: 20),
            color: colorScheme.primary,
            onPressed: isSaving ? null : () => _edit(garment),
          ),
          IconButton(
            tooltip: strings.delete,
            icon: const Icon(Icons.delete_outline, size: 20),
            color: colorScheme.error,
            onPressed: canDelete ? () => _delete(garment) : null,
          ),
        ],
      ),
    );
  }
}

class _GarmentEditDialog extends StatefulWidget {
  final AiGarment? garment;
  const _GarmentEditDialog({this.garment});

  @override
  State<_GarmentEditDialog> createState() => _GarmentEditDialogState();
}

class _GarmentEditDialogState extends State<_GarmentEditDialog> {
  late final _name = TextEditingController(text: widget.garment?.name);
  late final _details = TextEditingController(text: widget.garment?.details);
  String? _nameError;
  String? _saveError;

  @override
  void dispose() {
    _name.dispose();
    _details.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final strings = AppLocalization.strings;
    final cubit = context.read<AiGarmentsCubit>();
    final name = _name.text.trim();
    final id = widget.garment?.id;
    setState(() {
      _saveError = null;
      _nameError = name.isEmpty
          ? strings.fieldRequired
          : name.length > AiGarment.maxNameLength ||
                _details.text.trim().length > AiGarment.maxDetailsLength
          ? strings.garmentTooLong(
              AiGarment.maxNameLength,
              AiGarment.maxDetailsLength,
            )
          : cubit.isNameTaken(name, exceptId: id)
          ? strings.garmentNameTaken
          : null;
    });
    if (_nameError != null) return;
    final error = await cubit.save(
      AiGarment(
        id: id ?? const Uuid().v4(),
        name: name,
        details: _details.text.trim(),
      ),
    );
    if (!mounted) return;
    if (error != null) {
      setState(() => _saveError = error); // stay open, keep what was typed
      return;
    }
    Navigator.pop(context);
    ResponsiveSnackbar.showSuccess(strings.garmentSaved, context);
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalization.strings;
    final colorScheme = Theme.of(context).colorScheme;
    final isSaving = context.watch<AiGarmentsCubit>().state.isSaving;
    return AlertDialog(
      backgroundColor: colorScheme.surface,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      title: Text(
        widget.garment == null ? strings.addGarment : strings.editGarment,
        style: AppTextStyles.headlineMedium(
          color: colorScheme.primary,
          fontWeight: FontWeight.w700,
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      content: SizedBox(
        width: 400,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              LabeledField(
                label: strings.garmentName,
                isRequired: true,
                error: _nameError,
                child: AppTextField(
                  controller: _name,
                  hint: strings.garmentNameHint,
                  borderColor: fieldBorderColor(context),
                ),
              ),
              const SizedBox(height: 16),
              LabeledField(
                label: strings.garmentDetails,
                error: _saveError,
                child: AppTextField(
                  controller: _details,
                  hint: strings.garmentDetailsHint,
                  maxLines: 3,
                  borderColor: fieldBorderColor(context),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: isSaving ? null : () => Navigator.pop(context),
          child: Text(
            strings.cancel,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        AppButton(
          label: strings.save,
          size: AppButtonSize.small,
          isLoading: isSaving,
          onPressed: isSaving ? null : _save,
        ),
      ],
    );
  }
}
