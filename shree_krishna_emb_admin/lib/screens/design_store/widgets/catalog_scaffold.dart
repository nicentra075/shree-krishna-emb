import 'package:flutter/material.dart';
import 'package:shree_krishna_design_system/shree_krishna_design_system.dart';
import 'package:shree_krishna_emb_admin/bloc/design_store/collections_cubit.dart'
    show CatalogStatus, kDefaultCatalogPageSize, kCatalogPageSizeOptions;
import 'package:shree_krishna_emb_admin/core/utils/app_breakpoints.dart';
import 'package:shree_krishna_emb_admin/l10n/app_localization.dart';
import 'package:shree_krishna_emb_admin/theme/app_theme.dart';

/// Card grid used by the Designs grid view and the Media page.
const kCatalogGridDelegate = SliverGridDelegateWithMaxCrossAxisExtent(
  maxCrossAxisExtent: 240,
  mainAxisExtent: 300,
  crossAxisSpacing: 16,
  mainAxisSpacing: 16,
);

/// The same grid with shorter cards, so more of them fit on a phone.
const _kCompactGridDelegate = SliverGridDelegateWithMaxCrossAxisExtent(
  maxCrossAxisExtent: 240,
  mainAxisExtent: 236,
  crossAxisSpacing: 12,
  mainAxisSpacing: 12,
);

/// Height the floating add button covers at the end of a phone list.
const double _kFloatingAddSpace = 72;

/// Shared list scaffold for the Design Store tabs: an "Add" header, then a
/// status-driven body (loading / error+retry / empty / list).
class CatalogScaffold extends StatelessWidget {
  /// The add button is left out when these are null.
  final String? addLabel;
  final VoidCallback? onAdd;
  final CatalogStatus status;
  final bool isEmpty;
  final String emptyText;
  final VoidCallback onRetry;
  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;

  /// Lays the items out as a grid instead of a list.
  final bool isGrid;

  /// Optional extra controls placed in the header (e.g. filters/search).
  final List<Widget> headerLeading;

  /// Replaces [headerLeading] where the content is too narrow for one row.
  final Widget? compactHeader;

  /// Optional pagination — when [totalPages] > 1 a pagination bar is shown.
  final int currentPage;
  final int totalPages;
  final ValueChanged<int>? onPageChanged;

  /// Optional rows-per-page selector. When [onPageSizeChanged] is provided a
  /// "Per page" dropdown is shown in the footer.
  final int pageSize;
  final ValueChanged<int>? onPageSizeChanged;

  const CatalogScaffold({
    super.key,
    this.addLabel,
    this.onAdd,
    required this.status,
    required this.isEmpty,
    required this.emptyText,
    required this.onRetry,
    required this.itemCount,
    required this.itemBuilder,
    this.isGrid = false,
    this.headerLeading = const [],
    this.compactHeader,
    this.currentPage = 1,
    this.totalPages = 1,
    this.onPageChanged,
    this.pageSize = kDefaultCatalogPageSize,
    this.onPageSizeChanged,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) =>
          constraints.maxWidth < AppBreakpoints.compactContent
          ? _compact(context)
          : _wide(context),
    );
  }

  bool get _hasAdd => addLabel != null && onAdd != null;

  Widget _footer({bool compact = false}) => _FooterBar(
    currentPage: currentPage,
    totalPages: totalPages,
    onPageChanged: onPageChanged,
    pageSize: pageSize,
    onPageSizeChanged: onPageSizeChanged,
    compact: compact,
  );

  /// Filters on top and the add button floating over the list, which leaves
  /// a phone screen mostly to the items.
  Widget _compact(BuildContext context) {
    final header =
        compactHeader ??
        (headerLeading.isEmpty
            ? null
            : Wrap(spacing: 12, runSpacing: 8, children: headerLeading));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (header != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: header,
          ),
        Expanded(
          child: Stack(
            children: [
              Positioned.fill(child: _body(context, compact: true)),
              if (_hasAdd)
                Positioned(
                  right: 16,
                  bottom: 12,
                  child: FloatingAddButton(label: addLabel!, onPressed: onAdd!),
                ),
            ],
          ),
        ),
        if (status == CatalogStatus.loaded && !isEmpty) _footer(compact: true),
      ],
    );
  }

  Widget _wide(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
          child: Row(
            children: [
              // Leading controls (search/sort/filters) wrap onto a new line on
              // narrow widths instead of overflowing.
              Expanded(
                child: Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: headerLeading,
                ),
              ),
              if (_hasAdd) ...[
                const SizedBox(width: 12),
                AppButton(
                  label: addLabel!,
                  leadingIcon: Icons.add,
                  onPressed: onAdd!,
                  size: AppButtonSize.medium,
                ),
              ],
            ],
          ),
        ),
        Expanded(child: _body(context)),
        if (status == CatalogStatus.loaded && !isEmpty) _footer(),
      ],
    );
  }

  Widget _body(BuildContext context, {bool compact = false}) {
    final colorScheme = Theme.of(context).colorScheme;
    if (status == CatalogStatus.loading || status == CatalogStatus.initial) {
      return const Center(child: AppLoader());
    }
    if (status == CatalogStatus.error) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              AppLocalization.strings.error,
              style: AppTextStyles.bodyMedium(color: colorScheme.onSurface),
            ),
            const SizedBox(height: 12),
            AppButton(
              label: AppLocalization.strings.retry,
              onPressed: onRetry,
              variant: AppButtonVariant.secondary,
            ),
          ],
        ),
      );
    }
    if (isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.inventory_2_outlined,
              size: 40,
              color: colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 12),
            Text(
              emptyText,
              style: AppTextStyles.bodyMedium(
                color: colorScheme.onSurfaceVariant,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      );
    }
    final padding = compact
        ? EdgeInsets.fromLTRB(16, 8, 16, _hasAdd ? _kFloatingAddSpace : 16)
        : const EdgeInsets.fromLTRB(24, 8, 24, 24);
    if (isGrid) {
      return GridView.builder(
        padding: padding,
        gridDelegate: compact ? _kCompactGridDelegate : kCatalogGridDelegate,
        itemCount: itemCount,
        itemBuilder: itemBuilder,
      );
    }
    return ListView.separated(
      padding: padding,
      itemCount: itemCount,
      separatorBuilder: (_, _) => SizedBox(height: compact ? 10 : 12),
      itemBuilder: itemBuilder,
    );
  }
}

/// The phone version of a tab's "Add" button, placed over its list.
class FloatingAddButton extends StatelessWidget {
  final String label;
  final VoidCallback onPressed;
  const FloatingAddButton({
    super.key,
    required this.label,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(100),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.25),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: AppButton(
        label: label,
        leadingIcon: Icons.add,
        onPressed: onPressed,
      ),
    );
  }
}

enum _RowAction { edit, delete }

/// Edit / delete behind one "more" button, for rows too narrow for both icons.
/// A null callback hides its entry; with neither, nothing is shown.
class CatalogRowMenu extends StatelessWidget {
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  const CatalogRowMenu({super.key, this.onEdit, this.onDelete});

  @override
  Widget build(BuildContext context) {
    if (onEdit == null && onDelete == null) return const SizedBox.shrink();
    final strings = AppLocalization.strings;
    final colorScheme = Theme.of(context).colorScheme;

    PopupMenuItem<_RowAction> item(
      _RowAction action,
      IconData icon,
      String label,
      Color color,
    ) => PopupMenuItem(
      value: action,
      child: Row(
        children: [
          Icon(icon, size: 20, color: color),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              label,
              style: AppTextStyles.bodyMedium(color: color),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );

    return PopupMenuButton<_RowAction>(
      icon: Icon(Icons.more_vert, color: colorScheme.onSurfaceVariant),
      color: colorScheme.surface,
      onSelected: (action) => switch (action) {
        _RowAction.edit => onEdit?.call(),
        _RowAction.delete => onDelete?.call(),
      },
      itemBuilder: (_) => [
        if (onEdit != null)
          item(
            _RowAction.edit,
            Icons.edit_outlined,
            strings.edit,
            colorScheme.onSurface,
          ),
        if (onDelete != null)
          item(
            _RowAction.delete,
            Icons.delete_outline,
            strings.delete,
            colorScheme.error,
          ),
      ],
    );
  }
}

/// A single catalog row: thumbnail + title/subtitle + active badge + actions.
class CatalogListRow extends StatelessWidget {
  final String? imageUrl;
  final String title;
  final String? subtitle;
  final bool isActive;

  /// Null hides the corresponding action (e.g. designers cannot edit/delete
  /// the shared taxonomy — D2).
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final Widget? trailingInfo;

  const CatalogListRow({
    super.key,
    required this.imageUrl,
    required this.title,
    required this.isActive,
    required this.onEdit,
    required this.onDelete,
    this.subtitle,
    this.trailingInfo,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) =>
          constraints.maxWidth < AppBreakpoints.compactContent
          ? _compact(context)
          : _wide(context),
    );
  }

  /// Gives the name the full width: the status moves below it and the actions
  /// into a menu. Tapping the row edits it.
  Widget _compact(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Material(
      color: colorScheme.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: colorScheme.outline.withValues(alpha: 0.2)),
      ),
      child: InkWell(
        onTap: onEdit,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            12,
            12,
            onEdit == null && onDelete == null ? 12 : 0,
            12,
          ),
          child: Row(
            children: [
              AppNetworkImage(
                imageUrl: imageUrl,
                width: 60,
                height: 60,
                borderRadius: BorderRadius.circular(8),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppTextStyles.bodyMedium(
                        color: colorScheme.onSurface,
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (subtitle != null && subtitle!.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        style: AppTextStyles.bodySmall(
                          color: colorScheme.onSurfaceVariant,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                    const SizedBox(height: 6),
                    CatalogStatusBadge(isActive: isActive),
                    if (trailingInfo != null) ...[
                      const SizedBox(height: 4),
                      trailingInfo!,
                    ],
                  ],
                ),
              ),
              CatalogRowMenu(onEdit: onEdit, onDelete: onDelete),
            ],
          ),
        ),
      ),
    );
  }

  Widget _wide(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: colorScheme.outline.withValues(alpha: 0.2)),
      ),
      child: Row(
        children: [
          AppNetworkImage(
            imageUrl: imageUrl,
            width: 48,
            height: 48,
            borderRadius: BorderRadius.circular(8),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTextStyles.labelMedium(
                    color: colorScheme.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (subtitle != null && subtitle!.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    style: AppTextStyles.bodySmall(
                      color: colorScheme.onSurfaceVariant,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
                if (trailingInfo != null) ...[
                  const SizedBox(height: 4),
                  trailingInfo!,
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          CatalogStatusBadge(isActive: isActive),
          if (onEdit != null)
            IconButton(
              tooltip: AppLocalization.strings.edit,
              icon: Icon(
                Icons.edit_outlined,
                size: 20,
                color: Theme.of(context).colorScheme.primary,
              ),
              onPressed: onEdit,
            ),
          if (onDelete != null)
            IconButton(
              tooltip: AppLocalization.strings.delete,
              icon: const Icon(
                Icons.delete_outline,
                size: 20,
                color: Color(0xFFFF6B6B),
              ),
              onPressed: onDelete,
            ),
        ],
      ),
    );
  }
}

/// Small tinted label.
class CatalogBadge extends StatelessWidget {
  final String label;

  /// Defaults to the theme's primary colour.
  final Color? color;
  const CatalogBadge({super.key, required this.label, this.color});

  @override
  Widget build(BuildContext context) {
    final color = this.color ?? Theme.of(context).colorScheme.primary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        label,
        style: AppTextStyles.labelSmall(
          color: color,
          fontWeight: FontWeight.w600,
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}

/// Active / Inactive label.
class CatalogStatusBadge extends StatelessWidget {
  final bool isActive;
  const CatalogStatusBadge({super.key, required this.isActive});

  @override
  Widget build(BuildContext context) => CatalogBadge(
    label: isActive
        ? AppLocalization.strings.active
        : AppLocalization.strings.inactive,
    color: isActive ? const Color(0xFF4CAF50) : const Color(0xFFFF6B6B),
  );
}

/// A single grid card: large uncropped image, title/subtitle, badge, actions.
class CatalogGridCard extends StatelessWidget {
  final String? imageUrl;
  final IconData placeholderIcon;
  final String title;
  final String subtitle;
  final Widget? badge;
  final VoidCallback? onTap;
  final Widget actions;

  const CatalogGridCard({
    super.key,
    required this.imageUrl,
    required this.title,
    required this.subtitle,
    required this.actions,
    this.placeholderIcon = Icons.image_outlined,
    this.badge,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) =>
        _card(context, narrow: constraints.maxWidth < 190),
  );

  Widget _card(BuildContext context, {required bool narrow}) {
    final colorScheme = Theme.of(context).colorScheme;
    return Material(
      color: colorScheme.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: colorScheme.outline.withValues(alpha: 0.2)),
      ),
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(
                    child: AppNetworkImage(
                      imageUrl: imageUrl,
                      width: double.infinity,
                      height: double.infinity,
                      fit: BoxFit.contain,
                      borderRadius: BorderRadius.zero,
                      memCacheWidth: 480,
                      placeholderIcon: placeholderIcon,
                    ),
                  ),
                  // Beside the actions a narrow card would cut the badge off.
                  if (narrow && badge != null)
                    Positioned(
                      left: 8,
                      top: 8,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: colorScheme.surface,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: badge,
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
              child: Text(
                title,
                style: AppTextStyles.labelMedium(
                  color: colorScheme.onSurface,
                  fontWeight: FontWeight.w600,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 2, 12, 0),
              child: Text(
                subtitle,
                style: AppTextStyles.bodySmall(
                  color: colorScheme.onSurfaceVariant,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 2, 4, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: narrow
                          ? const SizedBox.shrink()
                          : badge ?? const SizedBox.shrink(),
                    ),
                  ),
                  actions,
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Footer with a "Per page" selector (left) and pagination (center).
class _FooterBar extends StatelessWidget {
  final int currentPage;
  final int totalPages;
  final ValueChanged<int>? onPageChanged;
  final int pageSize;
  final ValueChanged<int>? onPageSizeChanged;

  /// Shows "page / total" instead of numbered pages, which need more room.
  final bool compact;

  const _FooterBar({
    required this.currentPage,
    required this.totalPages,
    required this.onPageChanged,
    required this.pageSize,
    required this.onPageSizeChanged,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final showPager = totalPages > 1 && onPageChanged != null;
    if (compact) return _compactBar(context, showPager);
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 4, 24, 16),
      child: Row(
        children: [
          if (onPageSizeChanged != null)
            _PageSizeSelector(
              pageSize: pageSize,
              onChanged: onPageSizeChanged!,
            ),
          Expanded(
            child: showPager
                ? _PaginationBar(
                    currentPage: currentPage,
                    totalPages: totalPages,
                    onPageChanged: onPageChanged!,
                  )
                : const SizedBox.shrink(),
          ),
          // Balances the per-page selector so the pager stays centred.
          if (onPageSizeChanged != null && showPager)
            const SizedBox(width: 120),
        ],
      ),
    );
  }

  Widget _compactBar(BuildContext context, bool showPager) {
    if (!showPager && onPageSizeChanged == null) return const SizedBox.shrink();
    final colorScheme = Theme.of(context).colorScheme;
    final tooltips = MaterialLocalizations.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        border: Border(
          top: BorderSide(color: colorScheme.outline.withValues(alpha: 0.2)),
        ),
      ),
      constraints: const BoxConstraints(minHeight: 52),
      child: Row(
        children: [
          if (onPageSizeChanged != null)
            _PageSizeSelector(
              pageSize: pageSize,
              onChanged: onPageSizeChanged!,
            ),
          if (showPager)
            Expanded(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  IconButton(
                    tooltip: tooltips.previousPageTooltip,
                    icon: const Icon(Icons.chevron_left),
                    onPressed: currentPage > 1
                        ? () => onPageChanged!(currentPage - 1)
                        : null,
                  ),
                  Flexible(
                    child: Text(
                      '$currentPage / $totalPages',
                      style: AppTextStyles.labelMedium(
                        color: colorScheme.onSurface,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    tooltip: tooltips.nextPageTooltip,
                    icon: const Icon(Icons.chevron_right),
                    onPressed: currentPage < totalPages
                        ? () => onPageChanged!(currentPage + 1)
                        : null,
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// "Per page" rows-per-page dropdown.
class _PageSizeSelector extends StatelessWidget {
  final int pageSize;
  final ValueChanged<int> onChanged;
  const _PageSizeSelector({required this.pageSize, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final value = kCatalogPageSizeOptions.contains(pageSize)
        ? pageSize
        : kDefaultCatalogPageSize;
    return Container(
      height: 36,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colorScheme.outline.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '${AppLocalization.strings.perPage}: ',
            style: AppTextStyles.labelSmall(
              color: colorScheme.onSurfaceVariant,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          DropdownButton<int>(
            value: value,
            underline: const SizedBox(),
            isDense: true,
            dropdownColor: colorScheme.surface,
            style: AppTextStyles.labelMedium(color: colorScheme.onSurface),
            items: kCatalogPageSizeOptions
                .map(
                  (n) => DropdownMenuItem(
                    value: n,
                    child: Text(
                      '$n',
                      style: AppTextStyles.labelMedium(
                        color: colorScheme.onSurface,
                      ),
                    ),
                  ),
                )
                .toList(),
            onChanged: (n) {
              if (n != null) onChanged(n);
            },
          ),
        ],
      ),
    );
  }
}

/// Prev / numbered pages / next bar for catalog lists.
class _PaginationBar extends StatelessWidget {
  final int currentPage;
  final int totalPages;
  final ValueChanged<int> onPageChanged;

  const _PaginationBar({
    required this.currentPage,
    required this.totalPages,
    required this.onPageChanged,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final start = (currentPage - 2).clamp(1, totalPages);
    final end = (start + 4).clamp(1, totalPages);
    final pages = [for (var p = start; p <= end; p++) p];

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        IconButton(
          tooltip: MaterialLocalizations.of(context).previousPageTooltip,
          icon: const Icon(Icons.chevron_left),
          onPressed: currentPage > 1
              ? () => onPageChanged(currentPage - 1)
              : null,
        ),
        ...pages.map((p) {
          final selected = p == currentPage;
          return GestureDetector(
            onTap: () => onPageChanged(p),
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 4),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: selected ? AppTheme.primaryDark : Colors.transparent,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                '$p',
                style: AppTextStyles.labelSmall(
                  color: selected ? Colors.white : colorScheme.onSurfaceVariant,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
          );
        }),
        IconButton(
          tooltip: MaterialLocalizations.of(context).nextPageTooltip,
          icon: const Icon(Icons.chevron_right),
          onPressed: currentPage < totalPages
              ? () => onPageChanged(currentPage + 1)
              : null,
        ),
      ],
    );
  }
}
