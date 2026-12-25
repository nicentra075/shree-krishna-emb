import 'package:shree_krishna_emb_admin/data/models/category_model.dart';
import 'package:shree_krishna_emb_admin/data/models/collection_model.dart';
import 'package:shree_krishna_emb_admin/data/models/design_file_asset_model.dart';
import 'package:shree_krishna_emb_admin/data/models/home_feed_config_model.dart';
import 'package:shree_krishna_emb_admin/data/models/media_asset_model.dart';
import 'package:shree_krishna_emb_admin/domain/entities/design.dart';

enum MediaKind { image, designFile }

/// Places other than designs that can show a library image.
enum MediaPlace { collection, category, homeLayout }

typedef MediaUse = ({MediaPlace place, String name});

/// Identifies a stored file however it is referenced. The same file can be saved
/// as a Storage path or as a download link, and a link's token can change.
String mediaKey({String url = '', String path = ''}) {
  if (path.isNotEmpty) return path;
  final match = RegExp(
    r'^https://firebasestorage\.[^/]+/v0/b/[^/]+/o/([^?]+)',
  ).firstMatch(url);
  return match == null ? url : Uri.decodeComponent(match[1]!);
}

/// One image or design file on the Media page, with everything that uses it.
class MediaItem {
  final MediaKind kind;
  final String key;
  final String name;
  final String url;
  final String path;
  final String format;
  final int sizeBytes;
  final DateTime createdAt;
  final List<DesignEntity> designs;
  final List<MediaUse> otherUses;

  /// The library entry; both are null for a file only a design refers to.
  final MediaAssetModel? image;
  final DesignFileAssetModel? file;

  const MediaItem({
    required this.kind,
    required this.key,
    required this.name,
    required this.createdAt,
    this.url = '',
    this.path = '',
    this.format = '',
    this.sizeBytes = 0,
    this.designs = const [],
    this.otherUses = const [],
    this.image,
    this.file,
  });

  bool get isUsed => designs.isNotEmpty || otherUses.isNotEmpty;

  /// The picture to show: the image itself, or the cover of a file's design.
  String? get previewUrl => kind == MediaKind.image
      ? url
      : designs.map((d) => d.firstImageUrl).nonNulls.firstOrNull;

  /// Codes of the designs using this, or their names when they have no code.
  List<String> get designCodes => [
    for (final d in designs) (d.code ?? '').isEmpty ? d.name : d.code!,
  ];

  /// File name for a download, led by the design code so it can be recognised.
  String get downloadName {
    final code = designs.firstOrNull?.code ?? '';
    return code.isEmpty || name.startsWith(code) ? name : '${code}_$name';
  }

  bool matches(String query) {
    final q = query.trim().toLowerCase();
    return q.isEmpty ||
        name.toLowerCase().contains(q) ||
        format.toLowerCase() == q ||
        designs.any(
          (d) =>
              d.name.toLowerCase().contains(q) ||
              (d.code ?? '').toLowerCase().contains(q),
        );
  }

  bool hasSameUsesAs(MediaItem other) {
    Set<Object> uses(MediaItem i) => {
      ...i.designs.map((d) => d.id),
      ...i.otherUses,
    };
    final mine = uses(this);
    final theirs = uses(other);
    return mine.length == theirs.length && mine.containsAll(theirs);
  }
}

/// Joins both libraries with whatever uses each file. Files that only a design
/// refers to (saved before the libraries existed) are included. Newest first.
List<MediaItem> buildMediaItems({
  required List<MediaAssetModel> images,
  required List<DesignFileAssetModel> files,
  required List<DesignEntity> designs,
  required List<CollectionModel> collections,
  required List<CategoryModel> categories,
  required HomeFeedConfig home,
}) {
  final imageDesigns = <String, List<DesignEntity>>{};
  final fileDesigns = <String, List<DesignEntity>>{};
  final looseImages = <String, String>{};
  final looseFiles = <String, DesignFileRef>{};
  for (final d in designs) {
    for (final url in d.images.where((u) => u.isNotEmpty).toSet()) {
      final key = mediaKey(url: url);
      final users = imageDesigns.putIfAbsent(key, () => []);
      if (!users.contains(d)) users.add(d);
      looseImages.putIfAbsent(key, () => url);
    }
    for (final f in d.designFiles) {
      final key = mediaKey(url: f.url, path: f.path);
      final users = fileDesigns.putIfAbsent(key, () => []);
      if (!users.contains(d)) users.add(d);
      looseFiles.putIfAbsent(key, () => f);
    }
  }

  final otherUses = <String, List<MediaUse>>{};
  void addUse(String? url, MediaPlace place, String name) {
    if (url == null || url.isEmpty) return;
    otherUses.putIfAbsent(mediaKey(url: url), () => []).add((
      place: place,
      name: name,
    ));
  }

  for (final c in collections) {
    addUse(c.imageUrl, MediaPlace.collection, c.name);
  }
  for (final c in categories) {
    addUse(c.imageUrl, MediaPlace.category, c.name);
  }
  for (final s in home.sections) {
    for (final banner in s.source.items) {
      addUse(banner.imageUrl, MediaPlace.homeLayout, s.title ?? '');
    }
  }

  final items = <MediaItem>[];
  for (final a in images) {
    final key = mediaKey(url: a.url, path: a.path);
    looseImages.remove(key);
    items.add(
      MediaItem(
        kind: MediaKind.image,
        key: key,
        name: a.name,
        url: a.url,
        path: a.path,
        sizeBytes: a.sizeBytes,
        createdAt: a.createdAt,
        designs: imageDesigns[key] ?? const [],
        otherUses: otherUses[key] ?? const [],
        image: a,
      ),
    );
  }
  for (final a in files) {
    final key = mediaKey(url: a.url, path: a.path);
    looseFiles.remove(key);
    items.add(
      MediaItem(
        kind: MediaKind.designFile,
        key: key,
        name: a.name,
        url: a.url,
        path: a.path,
        format: a.format,
        sizeBytes: a.sizeBytes,
        createdAt: a.createdAt,
        designs: fileDesigns[key] ?? const [],
        file: a,
      ),
    );
  }
  looseImages.forEach((key, url) {
    final users = imageDesigns[key]!;
    items.add(
      MediaItem(
        kind: MediaKind.image,
        key: key,
        name: key.split('?').first.split('/').last,
        url: url,
        createdAt: users.first.createdAt,
        designs: users,
        otherUses: otherUses[key] ?? const [],
      ),
    );
  });
  looseFiles.forEach((key, f) {
    final users = fileDesigns[key]!;
    items.add(
      MediaItem(
        kind: MediaKind.designFile,
        key: key,
        name: f.name,
        url: f.url,
        path: f.path,
        format: f.format,
        sizeBytes: f.sizeBytes,
        createdAt: users.first.createdAt,
        designs: users,
      ),
    );
  });
  return items..sort((a, b) => b.createdAt.compareTo(a.createdAt));
}
