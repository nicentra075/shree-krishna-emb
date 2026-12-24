// ignore_for_file: subtype_of_sealed_class
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shree_krishna_core/shree_krishna_core.dart';
import 'package:shree_krishna_emb/data/datasources/firebase_home_feed_datasource.dart';
import 'package:shree_krishna_emb/data/datasources/firebase_seller_datasource.dart';
import 'package:shree_krishna_emb/data/datasources/local_recently_viewed_store.dart';
import 'package:shree_krishna_emb/data/models/seller_model.dart';
import 'package:shree_krishna_emb/domain/entities/home_feed.dart';

FirebaseException _error(String code) =>
    FirebaseException(plugin: 'cloud_firestore', code: code, message: code);

/// Mimics firestore.rules for a normal (non-admin) user: a design is readable
/// only while active, and a query naming any other design is refused whole.
class _Firestore implements FirebaseFirestore {
  _Firestore(this.docs, {this.failWith = const {}});

  /// `collection/id` → data.
  final Map<String, Map<String, dynamic>> docs;

  /// Collection → error code thrown for every query on it.
  final Map<String, String> failWith;

  bool denied(String path) =>
      path.startsWith('designs/') && docs[path]?['status'] != 'active';

  @override
  CollectionReference<Map<String, dynamic>> collection(String path) =>
      _Collection(this, path);

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Collection implements CollectionReference<Map<String, dynamic>> {
  _Collection(this.db, this.name, [this.ids]);
  final _Firestore db;
  final String name;
  final List<String>? ids;

  @override
  DocumentReference<Map<String, dynamic>> doc([String? path]) =>
      _Doc(db, '$name/$path');

  @override
  Query<Map<String, dynamic>> where(
    Object field, {
    Object? isEqualTo,
    Object? isNotEqualTo,
    Object? isLessThan,
    Object? isLessThanOrEqualTo,
    Object? isGreaterThan,
    Object? isGreaterThanOrEqualTo,
    Object? arrayContains,
    Iterable<Object?>? arrayContainsAny,
    Iterable<Object?>? whereIn,
    Iterable<Object?>? whereNotIn,
    bool? isNull,
  }) => _Collection(db, name, whereIn?.cast<String>().toList() ?? ids);

  @override
  Query<Map<String, dynamic>> limit(int limit) => this;

  @override
  Future<QuerySnapshot<Map<String, dynamic>>> get([GetOptions? options]) async {
    final code = db.failWith[name];
    if (code != null) throw _error(code);
    if ((ids ?? const []).any((id) => db.denied('$name/$id'))) {
      throw _error('permission-denied');
    }
    return _Query([
      for (final e in db.docs.entries)
        if (e.key.startsWith('$name/') &&
            (ids == null || ids!.contains(e.key.split('/').last)))
          _Snap(e.key, e.value),
    ]);
  }

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Doc implements DocumentReference<Map<String, dynamic>> {
  _Doc(this.db, this.fullPath);
  final _Firestore db;
  final String fullPath;

  @override
  Future<DocumentSnapshot<Map<String, dynamic>>> get([GetOptions? o]) async {
    if (db.denied(fullPath)) throw _error('permission-denied');
    return _Snap(fullPath, db.docs[fullPath]);
  }

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Snap implements QueryDocumentSnapshot<Map<String, dynamic>> {
  _Snap(this.fullPath, this._data);
  final String fullPath;
  final Map<String, dynamic>? _data;

  @override
  String get id => fullPath.split('/').last;
  @override
  bool get exists => _data != null;
  @override
  Map<String, dynamic> data() => _data!;

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Query implements QuerySnapshot<Map<String, dynamic>> {
  _Query(this.docs);
  @override
  final List<QueryDocumentSnapshot<Map<String, dynamic>>> docs;

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Sellers implements SellerDataSource {
  @override
  Future<List<SellerModel>> getAuthorisedSellers({int limit = 20}) async =>
      const [];
}

class _Recent implements RecentlyViewedStore {
  @override
  Future<void> clear() async {}

  _Recent(this.ids);
  final List<String> ids;
  @override
  List<String> getIds() => ids;
  @override
  Future<void> add(String id) async {}
}

void main() {
  Map<String, dynamic> section(
    HomeSectionType type,
    int position, [
    List<String>? manualIds,
  ]) => {
    'id': type.name,
    'type': type.name,
    'position': position,
    'source': {
      if (manualIds != null) ...{'manual': true, 'manualIds': manualIds},
    },
  };

  final designs = <String, Map<String, dynamic>>{
    'designs/live1': {'status': 'active', 'name': 'One'},
    'designs/draft': {'status': 'draft', 'name': 'Draft'},
    'designs/live2': {'status': 'active', 'name': 'Two'},
    'categories/k1': {'isActive': true, 'name': 'Sarees'},
  };

  Future<HomeFeed> load(
    List<Map<String, dynamic>> sections, {
    List<String> recent = const [],
    Map<String, String> failWith = const {},
  }) => FirebaseHomeFeedDataSource(
    firestore: _Firestore({
      ...designs,
      'config/homeFeed': {'version': 1, 'sections': sections},
    }, failWith: failWith),
    sellerDataSource: _Sellers(),
    recentStore: _Recent(recent),
  ).getHomeFeed();

  List<String> ids(HomeSection s) =>
      s.items.cast<DesignItem>().map((d) => d.id).toList();

  test('hand-picked section skips unpublished and deleted designs', () async {
    final feed = await load([
      section(HomeSectionType.designsHorizontal, 0, [
        'live2',
        'draft',
        'deleted',
        'live1',
      ]),
    ]);
    expect(ids(feed.sections.single), ['live2', 'live1']);
  });

  test('recently viewed skips a design that was unpublished', () async {
    final feed = await load(
      [section(HomeSectionType.recentlyViewed, 0)],
      recent: ['draft', 'live1'],
    );
    expect(ids(feed.sections.single), ['live1']);
  });

  test('a refused section is dropped and the rest still load', () async {
    final feed = await load(
      [
        section(HomeSectionType.collectionsGrid, 0),
        section(HomeSectionType.categoriesHorizontal, 1),
      ],
      failWith: {'collections': 'permission-denied'},
    );
    expect(feed.sections.map((s) => s.type), [
      HomeSectionType.categoriesHorizontal,
    ]);
  });

  test('a network failure still fails the load, so it is not cached', () {
    expect(
      load(
        [
          section(HomeSectionType.collectionsGrid, 0),
          section(HomeSectionType.categoriesHorizontal, 1),
        ],
        failWith: {'collections': 'unavailable'},
      ),
      throwsA(isA<ServerException>()),
    );
  });
}
