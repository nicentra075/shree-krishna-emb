import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shree_krishna_design_system/shree_krishna_design_system.dart';
import 'package:shree_krishna_emb_admin/bloc/design_store/categories_cubit.dart';
import 'package:shree_krishna_emb_admin/bloc/design_store/collections_cubit.dart';
import 'package:shree_krishna_emb_admin/bloc/design_store/designs_cubit.dart';
import 'package:shree_krishna_emb_admin/core/constants/app_constants.dart';
import 'package:shree_krishna_emb_admin/core/utils/responsive_snackbar.dart';
import 'package:shree_krishna_emb_admin/data/datasources/firebase_catalog_datasource.dart';
import 'package:shree_krishna_emb_admin/data/models/design_model.dart';
import 'package:shree_krishna_emb_admin/l10n/app_localization.dart';
import 'package:shree_krishna_emb_admin/screens/design_store/dialogs/design_edit_dialog.dart';
import 'package:shree_krishna_emb_admin/screens/design_store/widgets/catalog_scaffold.dart';
import 'package:shree_krishna_emb_admin/screens/design_store/widgets/collection_picker.dart';
import 'package:shree_krishna_emb_admin/screens/design_store/widgets/form_section.dart';
import 'package:shree_krishna_emb_admin/theme/app_theme.dart';

class DesignsView extends StatefulWidget {
  const DesignsView({super.key});

  @override
  State<DesignsView> createState() => _DesignsViewState();
}

class _DesignsViewState extends State<DesignsView> {
  final _searchController = TextEditingController();
  bool _grid = false;

  @override
  void initState() {
    super.initState();
    _restoreLayout();
  }

  /// Opens in the layout (list or grid) the admin used last.
  Future<void> _restoreLayout() async {
    final prefs = await SharedPreferences.getInstance();
    final grid = prefs.getBool(AppConstants.kDesignsGridView) ?? false;
    if (mounted && grid != _grid) setState(() => _grid = grid);
  }

  Future<void> _setGrid(bool grid) async {
    setState(() => _grid = grid);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(AppConstants.kDesignsGridView, grid);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalization.strings;
    final colorScheme = Theme.of(context).colorScheme;

    return BlocBuilder<DesignsCubit, DesignsState>(
      builder: (context, state) {
        final all = state.designs;
        final pageSize = state.pageSize;
        final totalPages = all.isEmpty ? 1 : (all.length / pageSize).ceil();
        final page = state.page.clamp(1, totalPages).toInt();
        final items = all.skip((page - 1) * pageSize).take(pageSize).toList();
        final layoutSwitch = SegmentedButton<bool>(
          showSelectedIcon: false,
          segments: [
            ButtonSegment(
              value: false,
              icon: const Icon(Icons.view_list_outlined),
              tooltip: strings.listView,
            ),
            ButtonSegment(
              value: true,
              icon: const Icon(Icons.grid_view_outlined),
              tooltip: strings.gridView,
            ),
          ],
          selected: {_grid},
          onSelectionChanged: (s) => _setGrid(s.first),
        );
        final search = AppTextField(
          controller: _searchController,
          hint: strings.search,
          prefixIcon: const Icon(Icons.search, size: 18),
          onChanged: (v) => context.read<DesignsCubit>().setSearch(v),
        );
        return CatalogScaffold(
          addLabel: strings.addDesign,
          onAdd: () => _openDialog(context),
          status: state.status,
          isEmpty: all.isEmpty,
          emptyText: strings.noDesigns,
          onRetry: () => context.read<DesignsCubit>().load(forceRefresh: true),
          itemCount: items.length,
          currentPage: page,
          totalPages: totalPages,
          onPageChanged: (p) => context.read<DesignsCubit>().setPage(p),
          pageSize: pageSize,
          onPageSizeChanged: (n) => context.read<DesignsCubit>().setPageSize(n),
          isGrid: _grid,
          headerLeading: [
            layoutSwitch,
            SizedBox(width: 220, child: search),
            SizedBox(
              width: 180,
              child: _SortDropdown(
                value: state.sort,
                onChanged: (s) => context.read<DesignsCubit>().setSort(s),
              ),
            ),
            SizedBox(
              width: 200,
              child: CollectionPicker(
                collections: context
                    .watch<CollectionsCubit>()
                    .state
                    .collections,
                value: state.collectionId,
                includeAll: true,
                onChanged: (id) =>
                    context.read<DesignsCubit>().setCollectionFilter(id),
              ),
            ),
            SizedBox(
              width: 200,
              child: CategoryPicker(
                categories: context
                    .watch<CategoriesCubit>()
                    .state
                    .categories
                    .where(
                      (c) =>
                          state.collectionId == null ||
                          c.collectionId == state.collectionId,
                    )
                    .toList(),
                value: state.categoryId,
                includeAll: true,
                onChanged: (id) =>
                    context.read<DesignsCubit>().setCategoryFilter(id),
              ),
            ),
            if (state.hasFilters)
              OutlinedButton.icon(
                onPressed: () {
                  _searchController.clear();
                  context.read<DesignsCubit>().clearFilters();
                },
                icon: const Icon(Icons.close, size: 16),
                label: const Text('Clear filters'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppTheme.primaryDark,
                  side: BorderSide(
                    color: AppTheme.primaryDark.withValues(alpha: 0.4),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                ),
              ),
          ],
          compactHeader: Row(
            children: [
              Expanded(child: search),
              const SizedBox(width: 8),
              _FilterButton(
                active: state.collectionId != null || state.categoryId != null,
                onPressed: () => _openFilters(context),
              ),
              IconButton(
                tooltip: _grid ? strings.listView : strings.gridView,
                icon: Icon(
                  _grid ? Icons.view_list_outlined : Icons.grid_view_outlined,
                ),
                color: colorScheme.onSurfaceVariant,
                onPressed: () => _setGrid(!_grid),
              ),
            ],
          ),
          itemBuilder: (context, index) {
            final d = items[index];
            final priceText = d.isFree ? strings.free : '₹${d.finalPrice}';
            final subtitle = [
              if ((d.code ?? '').isNotEmpty) d.code,
              priceText,
            ].whereType<String>().join('  •  ');
            if (_grid) {
              return CatalogGridCard(
                imageUrl: d.firstImageUrl,
                title: d.name,
                subtitle: subtitle,
                badge: CatalogStatusBadge(isActive: d.status == 'active'),
                onTap: () => _openDialog(context, design: d),
                actions: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: strings.edit,
                      icon: Icon(
                        Icons.edit_outlined,
                        size: 20,
                        color: colorScheme.primary,
                      ),
                      onPressed: () => _openDialog(context, design: d),
                    ),
                    IconButton(
                      tooltip: strings.delete,
                      icon: Icon(
                        Icons.delete_outline,
                        size: 20,
                        color: colorScheme.error,
                      ),
                      onPressed: () => _confirmDelete(context, d),
                    ),
                  ],
                ),
              );
            }
            return CatalogListRow(
              imageUrl: d.firstImageUrl,
              title: d.name,
              subtitle: subtitle,
              isActive: d.status == 'active',
              onEdit: () => _openDialog(context, design: d),
              onDelete: () => _confirmDelete(context, d),
            );
          },
        );
      },
    );
  }

  /// Sort, collection and category in a sheet, for phones.
  void _openFilters(BuildContext context) {
    final designs = context.read<DesignsCubit>();
    final collections = context.read<CollectionsCubit>();
    final categories = context.read<CategoriesCubit>();
    AppBottomSheet.show<void>(
      context,
      title: AppLocalization.strings.filter,
      child: MultiBlocProvider(
        providers: [
          BlocProvider.value(value: designs),
          BlocProvider.value(value: collections),
          BlocProvider.value(value: categories),
        ],
        child: _FilterSheet(onClear: _searchController.clear),
      ),
    );
  }

  void _confirmDelete(BuildContext context, DesignModel d) {
    final cubit = context.read<DesignsCubit>();
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(AppLocalization.strings.delete),
        content: Text(
          '${AppLocalization.strings.confirmDeleteMessage}\n\n${d.name}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(AppLocalization.strings.cancel),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              final err = await cubit.remove(d.id);
              if (context.mounted) {
                err == null
                    ? ResponsiveSnackbar.showSuccess(
                        AppLocalization.strings.deleteSuccess,
                        context,
                      )
                    : ResponsiveSnackbar.showError(err, context);
              }
            },
            child: Text(
              AppLocalization.strings.delete,
              style: const TextStyle(color: Color(0xFFFF6B6B)),
            ),
          ),
        ],
      ),
    );
  }

  void _openDialog(BuildContext context, {DesignModel? design}) {
    // Pass through the three cubits so the dialog has collections + categories
    // for its pickers and the designs cubit to save.
    showDialog(
      context: context,
      builder: (_) => MultiBlocProvider(
        providers: [
          BlocProvider.value(value: context.read<DesignsCubit>()),
          BlocProvider.value(value: context.read<CollectionsCubit>()),
          BlocProvider.value(value: context.read<CategoriesCubit>()),
        ],
        child: DesignEditDialog(design: design),
      ),
    );
  }
}

/// Opens the filters; a dot marks that some are set.
class _FilterButton extends StatelessWidget {
  final bool active;
  final VoidCallback onPressed;
  const _FilterButton({required this.active, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return IconButton(
      tooltip: AppLocalization.strings.filter,
      icon: Badge(
        isLabelVisible: active,
        smallSize: 8,
        backgroundColor: colorScheme.primary,
        child: const Icon(Icons.tune),
      ),
      color: active ? colorScheme.primary : colorScheme.onSurfaceVariant,
      onPressed: onPressed,
    );
  }
}

class _FilterSheet extends StatelessWidget {
  /// Runs with "Clear filters", to empty the search box as well.
  final VoidCallback onClear;
  const _FilterSheet({required this.onClear});

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalization.strings;
    final cubit = context.read<DesignsCubit>();
    return BlocBuilder<DesignsCubit, DesignsState>(
      builder: (context, state) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LabeledField(
                label: strings.sortBy,
                child: _SortDropdown(
                  value: state.sort,
                  onChanged: cubit.setSort,
                ),
              ),
              const SizedBox(height: 12),
              LabeledField(
                label: strings.collections,
                child: CollectionPicker(
                  collections: context
                      .watch<CollectionsCubit>()
                      .state
                      .collections,
                  value: state.collectionId,
                  includeAll: true,
                  onChanged: cubit.setCollectionFilter,
                ),
              ),
              const SizedBox(height: 12),
              LabeledField(
                label: strings.categories,
                child: CategoryPicker(
                  categories: context
                      .watch<CategoriesCubit>()
                      .state
                      .categories
                      .where(
                        (c) =>
                            state.collectionId == null ||
                            c.collectionId == state.collectionId,
                      )
                      .toList(),
                  value: state.categoryId,
                  includeAll: true,
                  onChanged: cubit.setCategoryFilter,
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  if (state.hasFilters) ...[
                    Expanded(
                      child: AppButton(
                        label: strings.clearFilters,
                        variant: AppButtonVariant.ghost,
                        size: AppButtonSize.small,
                        onPressed: () {
                          onClear();
                          cubit.clearFilters();
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    child: AppButton(
                      label: strings.applyChanges,
                      onPressed: () => Navigator.pop(context),
                    ),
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

class _SortDropdown extends StatelessWidget {
  final DesignSort value;
  final ValueChanged<DesignSort> onChanged;
  const _SortDropdown({required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalization.strings;
    final colorScheme = Theme.of(context).colorScheme;
    String label(DesignSort s) => switch (s) {
      DesignSort.popularity => strings.sortPopularity,
      DesignSort.newest => strings.sortNewest,
      DesignSort.priceAsc => strings.sortPriceLowHigh,
      DesignSort.priceDesc => strings.sortPriceHighLow,
    };
    return Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colorScheme.outline.withValues(alpha: 0.3)),
      ),
      child: Align(
        alignment: Alignment.centerLeft,
        child: DropdownButton<DesignSort>(
          value: value,
          underline: const SizedBox(),
          isDense: true,
          isExpanded: true,
          dropdownColor: colorScheme.surface,
          icon: Icon(Icons.sort, size: 18, color: colorScheme.onSurfaceVariant),
          items: DesignSort.values
              .map(
                (s) => DropdownMenuItem(
                  value: s,
                  child: Text(
                    label(s),
                    style: AppTextStyles.bodyMedium(
                      color: colorScheme.onSurface,
                    ),
                  ),
                ),
              )
              .toList(),
          onChanged: (s) {
            if (s != null) onChanged(s);
          },
        ),
      ),
    );
  }
}
