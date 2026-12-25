import 'dart:typed_data';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shree_krishna_emb_admin/bloc/design_store/collections_cubit.dart'
    show CatalogStatus;
import 'package:shree_krishna_emb_admin/domain/entities/media_item.dart';
import 'package:shree_krishna_emb_admin/domain/repositories/catalog_repository.dart';
import 'package:shree_krishna_emb_admin/domain/repositories/design_file_repository.dart';
import 'package:shree_krishna_emb_admin/domain/repositories/home_config_repository.dart';
import 'package:shree_krishna_emb_admin/domain/repositories/media_repository.dart';

enum MediaDeleteResult {
  deleted,
  failed,

  /// Something started or stopped using the file since the admin was asked, so
  /// nothing was deleted and the list now shows the current uses.
  usesChanged,
}

class MediaManagerState extends Equatable {
  final CatalogStatus status;
  final List<MediaItem> items;
  final MediaKind kind;
  final String search;
  final bool unusedOnly;
  final int page;
  final int pageSize;

  /// Keys of files being downloaded or deleted.
  final Set<String> busy;

  const MediaManagerState({
    this.status = CatalogStatus.initial,
    this.items = const [],
    this.kind = MediaKind.image,
    this.search = '',
    this.unusedOnly = false,
    this.page = 1,
    this.pageSize = 25,
    this.busy = const {},
  });

  /// Items of the selected kind that match the search and filter.
  List<MediaItem> get visible => items
      .where(
        (i) =>
            i.kind == kind && (!unusedOnly || !i.isUsed) && i.matches(search),
      )
      .toList();

  MediaManagerState copyWith({
    CatalogStatus? status,
    List<MediaItem>? items,
    MediaKind? kind,
    String? search,
    bool? unusedOnly,
    int? page,
    int? pageSize,
    Set<String>? busy,
  }) => MediaManagerState(
    status: status ?? this.status,
    items: items ?? this.items,
    kind: kind ?? this.kind,
    search: search ?? this.search,
    unusedOnly: unusedOnly ?? this.unusedOnly,
    page: page ?? this.page,
    pageSize: pageSize ?? this.pageSize,
    busy: busy ?? this.busy,
  );

  @override
  List<Object?> get props => [
    status,
    items,
    kind,
    search,
    unusedOnly,
    page,
    pageSize,
    busy,
  ];
}

/// Media page: every image and design file, what uses it, download and delete.
class MediaManagerCubit extends Cubit<MediaManagerState> {
  final MediaRepository media;
  final DesignFileRepository files;
  final CatalogRepository catalog;
  final HomeConfigRepository home;

  MediaManagerCubit({
    required this.media,
    required this.files,
    required this.catalog,
    required this.home,
  }) : super(const MediaManagerState());

  Future<void> load() async {
    emit(state.copyWith(status: CatalogStatus.loading));
    final items = await _fetch();
    if (isClosed) return;
    emit(
      items == null
          ? state.copyWith(status: CatalogStatus.error)
          : state.copyWith(status: CatalogStatus.loaded, items: items),
    );
  }

  /// Null when any part failed: with uses missing, a file could look unused.
  Future<List<MediaItem>?> _fetch() async {
    final (
      images,
      designFiles,
      designs,
      collections,
      categories,
      layout,
    ) = await (
      media.list(),
      files.list(),
      catalog.getDesigns(forceRefresh: true),
      catalog.getCollections(forceRefresh: true),
      catalog.getCategories(forceRefresh: true),
      home.read(),
    ).wait;
    return images.fold(
      (_) => null,
      (images) => designFiles.fold(
        (_) => null,
        (designFiles) => designs.fold(
          (_) => null,
          (designs) => collections.fold(
            (_) => null,
            (collections) => categories.fold(
              (_) => null,
              (categories) => layout.fold(
                (_) => null,
                (layout) => buildMediaItems(
                  images: images,
                  files: designFiles,
                  designs: designs,
                  collections: collections,
                  categories: categories,
                  home: layout,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void setKind(MediaKind kind) => emit(state.copyWith(kind: kind, page: 1));

  void setSearch(String value) => emit(state.copyWith(search: value, page: 1));

  void setUnusedOnly(bool value) =>
      emit(state.copyWith(unusedOnly: value, page: 1));

  void setPage(int page) => emit(state.copyWith(page: page));

  void setPageSize(int size) => emit(state.copyWith(pageSize: size, page: 1));

  void _setBusy(MediaItem item, bool busy) {
    if (isClosed) return;
    final next = {...state.busy};
    busy ? next.add(item.key) : next.remove(item.key);
    emit(state.copyWith(busy: next));
  }

  /// The file's bytes, or null when they could not be fetched.
  Future<Uint8List?> download(MediaItem item) async {
    _setBusy(item, true);
    final result = await media.download(url: item.url, path: item.path);
    _setBusy(item, false);
    return result.fold((_) => null, (bytes) => bytes);
  }

  /// Deletes [item] for good and takes it off the designs that use it.
  Future<MediaDeleteResult> remove(MediaItem item) async {
    _setBusy(item, true);
    try {
      return await _remove(item);
    } finally {
      _setBusy(item, false);
    }
  }

  Future<MediaDeleteResult> _remove(MediaItem item) async {
    final fresh = await _fetch();
    if (fresh == null) return MediaDeleteResult.failed;
    final current = fresh
        .where((i) => i.kind == item.kind && i.key == item.key)
        .firstOrNull;
    if (current == null ||
        current.otherUses.isNotEmpty ||
        !current.hasSameUsesAs(item)) {
      _show(fresh);
      return MediaDeleteResult.usesChanged;
    }

    // The file goes first: if that is refused, the designs stay untouched. If a
    // design then fails, the file is still listed under it and can be retried.
    final image = current.image;
    final file = current.file;
    final result = image != null
        ? await media.delete(image)
        : file != null
        ? await files.delete(file)
        : await media.deleteStored(url: current.url, path: current.path);
    if (result.fold((_) => true, (_) => false)) return _failed();
    for (final design in current.designs) {
      final result = await catalog.removeMediaFromDesign(
        design.id,
        current.key,
      );
      if (result.fold((_) => true, (_) => false)) return _failed();
    }

    _show(fresh.where((i) => !identical(i, current)).toList());
    return MediaDeleteResult.deleted;
  }

  void _show(List<MediaItem> items) {
    if (!isClosed) emit(state.copyWith(items: items));
  }

  /// Some designs may already have changed: show what is really there.
  Future<MediaDeleteResult> _failed() async {
    final items = await _fetch();
    if (items != null) _show(items);
    return MediaDeleteResult.failed;
  }
}
