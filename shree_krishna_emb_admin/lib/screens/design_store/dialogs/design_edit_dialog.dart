import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shree_krishna_design_system/shree_krishna_design_system.dart';
import 'package:shree_krishna_emb_admin/bloc/design_store/categories_cubit.dart';
import 'package:shree_krishna_emb_admin/bloc/design_store/collections_cubit.dart';
import 'package:shree_krishna_emb_admin/bloc/admin_auth/admin_auth_bloc.dart';
import 'package:shree_krishna_emb_admin/bloc/design_store/designs_cubit.dart';
import 'package:shree_krishna_emb_admin/core/di/service_locator.dart';
import 'package:shree_krishna_emb_admin/core/utils/responsive_snackbar.dart';
import 'package:shree_krishna_emb_admin/data/models/category_model.dart';
import 'package:shree_krishna_emb_admin/data/models/collection_model.dart';
import 'package:shree_krishna_emb_admin/data/models/design_model.dart';
import 'package:shree_krishna_emb_admin/domain/entities/design.dart';
import 'package:shree_krishna_emb_admin/domain/repositories/user_list_repository.dart';
import 'package:shree_krishna_emb_admin/l10n/app_localization.dart';
import 'package:shree_krishna_emb_admin/l10n/locales/locale_base.dart';
import 'package:shree_krishna_emb_admin/screens/design_store/dialogs/ai_generate_dialog.dart';
import 'package:shree_krishna_emb_admin/screens/design_store/widgets/collection_picker.dart';
import 'package:shree_krishna_emb_admin/screens/design_store/widgets/design_file_field.dart';
import 'package:shree_krishna_emb_admin/screens/design_store/widgets/form_section.dart';
import 'package:shree_krishna_emb_admin/screens/design_store/widgets/image_picker_field.dart';
import 'package:shree_krishna_emb_admin/screens/design_store/widgets/searchable_select.dart';
import 'package:shree_krishna_emb_admin/theme/app_theme.dart';

class DesignEditDialog extends StatefulWidget {
  final DesignModel? design;
  const DesignEditDialog({super.key, this.design});

  @override
  State<DesignEditDialog> createState() => _DesignEditDialogState();
}

class _DesignEditDialogState extends State<DesignEditDialog> {
  late final TextEditingController _name;
  late final TextEditingController _author;
  late final TextEditingController _description;
  late final TextEditingController _price;
  late final TextEditingController _discount;
  late final TextEditingController _color;
  late final TextEditingController _stitch;
  late final TextEditingController _height;
  late final TextEditingController _width;

  final _formKey = GlobalKey<FormState>();
  bool _submitted = false; // show errors only after the first save attempt
  bool _saving = false;

  late List<String> _images;
  late List<String> _designFormats;
  late List<DesignFileRef> _designFiles;
  String? _collectionId;
  String? _categoryId;
  late bool _isFree;
  late String _status;

  // Author = a designer or admin (uid). Defaults to the current admin.
  String? _authorId;
  List<({String uid, String name, String role})> _authors = const [];

  static const _statuses = ['active', 'inactive'];

  @override
  void initState() {
    super.initState();
    final d = widget.design;
    _name = TextEditingController(text: d?.name ?? '');
    _author = TextEditingController(text: d?.authorName ?? '');
    _description = TextEditingController(text: d?.description ?? '');
    _price = TextEditingController(text: _numText(d?.price));
    _discount = TextEditingController(text: _numText(d?.discountAmount));
    _color = TextEditingController(text: d?.colorOrNeedleCount ?? '');
    _stitch = TextEditingController(text: _numText(d?.stitchCount));
    _height = TextEditingController(text: _numText(d?.height));
    _width = TextEditingController(text: _numText(d?.width));
    _images = List<String>.from(d?.images ?? const []);
    _designFormats = List<String>.from(d?.designFormats ?? const []);
    _designFiles = List<DesignFileRef>.from(d?.designFiles ?? const []);
    _collectionId = d?.collectionId;
    _categoryId = d?.categoryId;
    _isFree = d?.isFree ?? false;
    // Coerce any legacy/unknown status (e.g. 'pending') to 'active' so the
    // dropdown — which now only offers active/inactive — has a valid value.
    _status = _statuses.contains(d?.status) ? d!.status : 'active';
    _price.addListener(_refresh);
    _discount.addListener(_refresh);

    // Default author = current admin (for new designs) or the design's author.
    final auth = getIt<AdminAuthBloc>().state;
    if (d != null) {
      _authorId = d.authorId;
      if ((d.authorName ?? '').isEmpty && auth is AdminAuthAuthenticated) {
        _author.text = auth.name;
      }
    } else if (auth is AdminAuthAuthenticated) {
      _authorId = auth.adminId;
      _author.text = auth.name;
    }
    // Designers can only ever author as themselves (D2) — the rules reject
    // anything else, so the picker is locked and the author list isn't
    // loaded (the users collection is admin-read-only anyway).
    if (auth is AdminAuthAuthenticated && auth.role == 'designer') {
      _lockedAuthor = true;
      _authorId = auth.adminId;
      if (_author.text.isEmpty) _author.text = auth.name;
    } else {
      _loadAuthors();
    }
  }

  /// True for designer sessions: author is fixed to the signed-in designer.
  bool _lockedAuthor = false;

  /// Loads designers + admins to choose the author from.
  Future<void> _loadAuthors() async {
    final result = await getIt<UserListRepository>().getUsers(
      page: 1,
      pageSize: 500,
    );
    final list = result.fold(
      (_) => <({String uid, String name, String role})>[],
      (users) => users
          .where((u) => u.role == 'designer' || u.role == 'admin')
          .map((u) => (uid: u.id, name: u.name, role: u.role))
          .toList(),
    );
    // Make sure the current selection is always present (e.g. 'platform',
    // or the current admin even before the list resolves).
    if (_authorId != null && !list.any((a) => a.uid == _authorId)) {
      list.insert(0, (
        uid: _authorId!,
        name: _author.text.isEmpty ? 'Current user' : _author.text,
        role: _authorId == 'platform' ? 'platform' : 'admin',
      ));
    }
    if (mounted) setState(() => _authors = list);
  }

  void _refresh() => setState(() {});

  Future<void> _generateWithAi() async {
    final result = await showAiGenerateDialog(
      context,
      photos: _images,
      files: _designFiles,
      canManageGarments: !_lockedAuthor, // designers only choose
    );
    if (result == null || !mounted) return;
    void fill(TextEditingController field, String value) {
      if (value.isNotEmpty) field.text = value;
    }

    final cover = result.coverUrl;
    final photo = result.photoUrl;
    final file = result.file;
    setState(() {
      _images = [
        ?cover, // the first image is the cover
        ..._images,
        // Buyers should also see the real design.
        if (photo != null && !_images.contains(photo)) photo,
      ];
      if (file != null) {
        if (!_designFiles.any((f) => f.key == file.key)) {
          _designFiles = [..._designFiles, file];
        }
        _designFormats = [
          for (final f in kDesignFormats)
            if (f == file.format || _designFormats.contains(f)) f,
        ];
      }
    });
    fill(_name, result.name);
    fill(_description, result.description);
    final info = result.info;
    if (info != null) {
      fill(_color, info.colorText);
      fill(_stitch, _numText(info.stitchCount));
      fill(_height, _numText(info.heightMm));
      fill(_width, _numText(info.widthMm));
    }
    ResponsiveSnackbar.showSuccess(
      AppLocalization.strings.aiFilledForm,
      context,
    );
  }

  /// Zero reads as "not filled in", so the field shows its hint instead.
  static String _numText(int? value) =>
      (value ?? 0) == 0 ? '' : value.toString();

  String? _wholeNumber(String? value) {
    final text = (value ?? '').trim();
    if (text.isEmpty) return null;
    final n = int.tryParse(text);
    return n == null || n < 0 ? AppLocalization.strings.wholeNumberOnly : null;
  }

  String? _validatePrice(String? value) {
    final error = _wholeNumber(value);
    if (error != null) return error;
    return (int.tryParse((value ?? '').trim()) ?? 0) == 0
        ? AppLocalization.strings.priceRequired
        : null;
  }

  String? _validateDiscount(String? value) {
    final error = _wholeNumber(value);
    if (error != null) return error;
    final discount = int.tryParse((value ?? '').trim()) ?? 0;
    final price = int.tryParse(_price.text.trim()) ?? 0;
    return discount > 0 && discount >= price
        ? AppLocalization.strings.discountTooHigh
        : null;
  }

  /// Buyers download these files, so a design needs at least one, and every
  /// format it offers needs its own.
  String? _validateFiles() {
    final strings = AppLocalization.strings;
    if (_designFiles.isEmpty) return strings.designFileRequired;
    final empty = _designFormats.where(
      (format) => !_designFiles.any((f) => f.format == format),
    );
    return empty.isEmpty ? null : strings.formatNeedsFile(empty.join(', '));
  }

  Widget _authorPicker(LocaleStrings strings) {
    if (_lockedAuthor) {
      return AppTextField(controller: _author, enabled: false);
    }
    final options = _authors
        .map(
          (a) => SelectOption(
            a.uid,
            a.role == 'designer' ? '${a.name} (designer)' : '${a.name} (admin)',
          ),
        )
        .toList();
    return SearchableSelect(
      hint: strings.authorName,
      value: _authorId,
      options: options,
      onSelected: (uid) {
        if (uid == null) return;
        final match = _authors.where((a) => a.uid == uid);
        setState(() {
          _authorId = uid;
          if (match.isNotEmpty) _author.text = match.first.name;
        });
      },
    );
  }

  @override
  void dispose() {
    for (final c in [
      _name,
      _author,
      _description,
      _price,
      _discount,
      _color,
      _stitch,
      _height,
      _width,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  int get _finalPrice => DesignEntity.computeFinalPrice(
    isFree: _isFree,
    price: int.tryParse(_price.text.trim()) ?? 0,
    discountAmount: int.tryParse(_discount.text.trim()) ?? 0,
  );

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalization.strings;
    final colorScheme = Theme.of(context).colorScheme;
    final isCreate = widget.design == null;
    final collections = context.watch<CollectionsCubit>().state.collections;
    final allCategories = context.watch<CategoriesCubit>().state.categories;
    final categories = allCategories
        .where((c) => c.collectionId == _collectionId)
        .toList();

    final screenSize = MediaQuery.of(context).size;
    // Widen on desktop; clamp to the available screen width with margins.
    final dialogWidth = screenSize.width < 740
        ? screenSize.width - 32
        : (screenSize.width - 80).clamp(560.0, 960.0).toDouble();
    final maxHeight = screenSize.height * 0.9;

    return Dialog(
      backgroundColor: colorScheme.surface,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Container(
        width: dialogWidth,
        constraints: BoxConstraints(maxHeight: maxHeight),
        padding: EdgeInsets.all(screenSize.width < 600 ? 16 : 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isCreate ? strings.addDesign : strings.editDesign,
              style: AppTextStyles.headlineMedium(
                color: Theme.of(context).colorScheme.primary,
                fontWeight: FontWeight.w700,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 20),
            Flexible(
              child: SingleChildScrollView(
                child: Form(
                  key: _formKey,
                  autovalidateMode: _submitted
                      ? AutovalidateMode.onUserInteraction
                      : AutovalidateMode.disabled,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final basic = _basicSection(strings, colorScheme);
                      final organize = _organizeSection(
                        strings,
                        colorScheme,
                        collections,
                        categories,
                      );
                      final pricing = _pricingSection(strings, colorScheme);
                      return Column(
                        children: [
                          if (constraints.maxWidth >= 700)
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(child: basic),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Column(
                                    children: [
                                      organize,
                                      const SizedBox(height: 16),
                                      pricing,
                                    ],
                                  ),
                                ),
                              ],
                            )
                          else ...[
                            basic,
                            const SizedBox(height: 16),
                            organize,
                            const SizedBox(height: 16),
                            pricing,
                          ],
                          const SizedBox(height: 16),
                          _filesSection(strings),
                          const SizedBox(height: 16),
                          _specsSection(strings, constraints.maxWidth >= 600),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: TextButton(
                    onPressed: _saving ? null : () => Navigator.pop(context),
                    child: Text(
                      strings.cancel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: AppButton(
                    label: isCreate ? strings.create : strings.save,
                    isLoading: _saving,
                    onPressed: _saving ? null : () => _save(context, isCreate),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _textField(
    TextEditingController controller,
    String hint, {
    int maxLines = 1,
    bool number = false,
    String? Function(String?)? validator,
  }) => AppTextField(
    controller: controller,
    hint: hint,
    maxLines: maxLines,
    keyboardType: number
        ? TextInputType.number
        : maxLines > 1
        ? TextInputType.multiline
        : TextInputType.text,
    borderColor: fieldBorderColor(context),
    validator: validator ?? (number ? _wholeNumber : null),
  );

  Widget _basicSection(LocaleStrings strings, ColorScheme colorScheme) {
    return FormSection(
      icon: Icons.info_outline,
      title: strings.basicDetails,
      children: [
        Text(
          strings.generateWithAiHint,
          style: AppTextStyles.bodySmall(color: colorScheme.onSurfaceVariant),
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 8),
        AppButton(
          label: strings.generateWithAi,
          leadingIcon: Icons.auto_awesome,
          variant: AppButtonVariant.outlined,
          isFullWidth: true,
          onPressed: _saving ? null : _generateWithAi,
        ),
        const SizedBox(height: 16),
        AppMultiImagePicker(
          label: strings.designImages,
          values: _images,
          folder: 'designs',
          onChanged: (v) => setState(() => _images = v),
        ),
        const SizedBox(height: 16),
        LabeledField(
          label: strings.designName,
          isRequired: true,
          child: _textField(
            _name,
            strings.designNameHint,
            validator: (v) =>
                (v ?? '').trim().isEmpty ? strings.fieldRequired : null,
          ),
        ),
        const SizedBox(height: 16),
        _codeRow(strings, colorScheme),
        const SizedBox(height: 16),
        LabeledField(label: strings.authorName, child: _authorPicker(strings)),
        const SizedBox(height: 16),
        LabeledField(
          label: strings.descriptionLabel,
          child: _textField(_description, strings.descriptionHint, maxLines: 4),
        ),
      ],
    );
  }

  /// The code is generated on save and can never be edited, so it is plain
  /// text with a lock rather than a field.
  Widget _codeRow(LocaleStrings strings, ColorScheme colorScheme) {
    final code = widget.design?.code ?? '';
    return LabeledField(
      label: strings.code,
      child: Row(
        children: [
          Icon(
            Icons.lock_outline,
            size: 16,
            color: colorScheme.onSurfaceVariant,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              code.isEmpty ? strings.designCodeAuto : code,
              style: AppTextStyles.bodyMedium(
                color: colorScheme.onSurface,
                fontWeight: code.isEmpty ? FontWeight.w400 : FontWeight.w700,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Widget _organizeSection(
    LocaleStrings strings,
    ColorScheme colorScheme,
    List<CollectionModel> collections,
    List<CategoryModel> categories,
  ) {
    return FormSection(
      icon: Icons.folder_outlined,
      title: strings.collectionAndStatus,
      children: [
        LabeledField(
          label: strings.selectCollection,
          isRequired: true,
          error: _submitted && _collectionId == null
              ? strings.fieldRequired
              : null,
          child: CollectionPicker(
            collections: collections,
            value: _collectionId,
            onChanged: (id) => setState(() {
              _collectionId = id;
              _categoryId = null; // reset dependent category
            }),
          ),
        ),
        const SizedBox(height: 16),
        LabeledField(
          label: strings.selectCategory,
          child: CategoryPicker(
            categories: categories,
            value: _categoryId,
            onChanged: (id) => setState(() => _categoryId = id),
          ),
        ),
        const SizedBox(height: 16),
        LabeledField(
          label: strings.statusLabel,
          child: _statusDropdown(colorScheme, strings),
        ),
      ],
    );
  }

  Widget _pricingSection(LocaleStrings strings, ColorScheme colorScheme) {
    return FormSection(
      icon: Icons.currency_rupee,
      title: strings.pricingSection,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                strings.isFree,
                style: AppTextStyles.labelMedium(
                  color: colorScheme.onSurface,
                  fontWeight: FontWeight.w600,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Switch(
              value: _isFree,
              activeThumbColor: AppTheme.primaryDark,
              onChanged: (v) => setState(() => _isFree = v),
            ),
          ],
        ),
        if (!_isFree) ...[
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: LabeledField(
                  label: '${strings.price} (₹)',
                  isRequired: true,
                  child: _textField(
                    _price,
                    '0',
                    number: true,
                    validator: _validatePrice,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: LabeledField(
                  label: '${strings.discountAmount} (₹)',
                  child: _textField(
                    _discount,
                    '0',
                    number: true,
                    validator: _validateDiscount,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            '${strings.finalPrice}: ₹$_finalPrice',
            style: AppTextStyles.bodyLarge(
              color: Theme.of(context).colorScheme.primary,
              fontWeight: FontWeight.w700,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ],
    );
  }

  Widget _filesSection(LocaleStrings strings) {
    return FormSection(
      icon: Icons.layers_outlined,
      title: strings.designFiles,
      subtitle: strings.designFilesHelp,
      isRequired: true,
      error: _submitted ? _validateFiles() : null,
      children: [
        DesignFilesField(
          formats: _designFormats,
          files: _designFiles,
          onFormatsChanged: (v) => setState(() => _designFormats = v),
          onFilesChanged: (v) => setState(() => _designFiles = v),
        ),
      ],
    );
  }

  Widget _specsSection(LocaleStrings strings, bool wide) {
    final needle = LabeledField(
      label: strings.colorOrNeedleCount,
      child: _textField(_color, strings.needleCountHint),
    );
    final stitch = LabeledField(
      label: strings.stitchCount,
      child: _textField(_stitch, '0', number: true),
    );
    final height = LabeledField(
      label: strings.heightLabel,
      child: _textField(_height, '0', number: true),
    );
    final width = LabeledField(
      label: strings.widthLabel,
      child: _textField(_width, '0', number: true),
    );
    Widget row(List<Widget> fields) => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < fields.length; i++) ...[
          if (i > 0) const SizedBox(width: 12),
          Expanded(child: fields[i]),
        ],
      ],
    );
    return FormSection(
      icon: Icons.straighten,
      title: strings.designSpecifications,
      children: wide
          ? [
              row([needle, stitch, height, width]),
            ]
          : [
              needle,
              const SizedBox(height: 16),
              stitch,
              const SizedBox(height: 16),
              row([height, width]),
            ],
    );
  }

  Widget _statusDropdown(ColorScheme colorScheme, LocaleStrings strings) {
    return Container(
      height: 48,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: fieldBorderColor(context)),
      ),
      alignment: Alignment.center,
      child: DropdownButton<String>(
        isExpanded: true,
        underline: const SizedBox(),
        value: _status,
        dropdownColor: colorScheme.surface,
        items: [
          for (final s in _statuses)
            DropdownMenuItem(
              value: s,
              child: Text(
                s == 'active' ? strings.active : strings.inactive,
                style: AppTextStyles.bodyMedium(color: colorScheme.onSurface),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
        ],
        onChanged: (s) => setState(() => _status = s ?? 'active'),
      ),
    );
  }

  Future<void> _save(BuildContext context, bool isCreate) async {
    final strings = AppLocalization.strings;
    setState(() => _submitted = true);
    final fieldsValid = _formKey.currentState!.validate();
    if (!fieldsValid || _collectionId == null) {
      ResponsiveSnackbar.showError(strings.checkHighlightedFields, context);
      return;
    }
    // The files section can be scrolled out of view, so say what is missing.
    final filesError = _validateFiles();
    if (filesError != null) {
      ResponsiveSnackbar.showError(filesError, context);
      return;
    }
    final cubit = context.read<DesignsCubit>();
    final existing = widget.design;
    final model = DesignModel(
      id: existing?.id ?? 'new',
      name: _name.text.trim(),
      code: existing?.code, // generated and locked by the datasource
      images: _images,
      authorId: _authorId ?? existing?.authorId ?? 'platform',
      authorName: _author.text.trim().isEmpty ? null : _author.text.trim(),
      description: _description.text.trim().isEmpty
          ? null
          : _description.text.trim(),
      price: _isFree ? 0 : (int.tryParse(_price.text.trim()) ?? 0),
      discountAmount: _isFree ? 0 : (int.tryParse(_discount.text.trim()) ?? 0),
      isFree: _isFree,
      finalPrice: _finalPrice,
      colorOrNeedleCount: _color.text.trim().isEmpty
          ? null
          : _color.text.trim(),
      designFormat: _designFormats.isEmpty ? null : _designFormats.join(', '),
      designFormats: _designFormats,
      designFiles: _designFiles,
      stitchCount: int.tryParse(_stitch.text.trim()) ?? 0,
      height: int.tryParse(_height.text.trim()) ?? 0,
      width: int.tryParse(_width.text.trim()) ?? 0,
      collectionId: _collectionId,
      categoryId: _categoryId,
      status: _status,
      popularity: existing?.popularity ?? 0,
      createdAt: existing?.createdAt ?? DateTime.now(),
    );
    setState(() => _saving = true);
    final err = isCreate
        ? await cubit.create(model)
        : await cubit.update(model);
    if (!context.mounted) return;
    if (err != null) {
      // Stay open so nothing the admin typed is lost.
      setState(() => _saving = false);
      ResponsiveSnackbar.showError(err, context);
      return;
    }
    Navigator.pop(context);
    ResponsiveSnackbar.showSuccess(strings.success, context);
  }
}
