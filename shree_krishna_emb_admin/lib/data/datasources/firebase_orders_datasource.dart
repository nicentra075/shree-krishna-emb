import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shree_krishna_core/shree_krishna_core.dart'
    hide ServerException;
import 'package:shree_krishna_emb_admin/core/errors/exceptions.dart';
import 'package:shree_krishna_emb_admin/core/utils/app_logger.dart';

/// All orders fetched once into an in-memory cache (mirrors the user-list and
/// catalog datasources). Status filter, date range, search and pagination all
/// run client-side over the cache, so a keystroke/filter/page never triggers a
/// fresh Firestore read. The cache refreshes on TTL expiry or [forceRefresh].
///
/// Orders are written ONLY by Cloud Functions — this datasource is read-only
/// except [getCount] which is derived from the same cache.
abstract class OrdersDataSource {
  /// Returns the full, date-desc ordered order list (served from cache when
  /// fresh). Filtering/pagination is done by the repository/cubit.
  ///
  /// [ownerUid] (designer sessions — D2) restricts the read to orders whose
  /// `ownerIds` contains the uid; rules deny designers anything broader.
  Future<List<OrderModel>> getAllOrders({bool forceRefresh, String? ownerUid});

  /// Invalidate the cache so the next read hits Firestore (used after a refund).
  void invalidate();
}

class FirebaseOrdersDataSource implements OrdersDataSource {
  final FirebaseFirestore _firestore;

  FirebaseOrdersDataSource({required FirebaseFirestore firestore})
    : _firestore = firestore;

  static const Duration _ttl = Duration(minutes: 2);

  /// Safety cap so a huge orders collection can't blow up a client read.
  static const int _maxFetch = 2000;

  List<OrderModel>? _cache;
  DateTime? _cachedAt;

  bool get _fresh =>
      _cachedAt != null && DateTime.now().difference(_cachedAt!) < _ttl;

  @override
  void invalidate() {
    _cache = null;
    _cachedAt = null;
  }

  static String _text(Object? value) => value is String ? value.trim() : '';

  /// Fills in the buyer when the order was saved without a name, which is the
  /// case for every email/phone account.
  static Map<String, dynamic> withBuyerDetails(
    Map<String, dynamic> order,
    Map<String, dynamic>? profile,
  ) {
    if (profile == null || _text(order['buyerName']).isNotEmpty) return order;
    final contact = [
      _text(order['buyerEmail']),
      _text(profile['email']),
      _text(profile['phoneNumber']),
    ].firstWhere((v) => v.isNotEmpty, orElse: () => '');
    return {
      ...order,
      'buyerName': _text(profile['name']),
      'buyerEmail': contact,
    };
  }

  /// Profiles of buyers whose orders have no name. Best effort: the list must
  /// still load if this lookup fails.
  Future<Map<String, Map<String, dynamic>>> _buyerProfiles(
    Iterable<Map<String, dynamic>> orders,
  ) async {
    final uids = orders
        .where((o) => _text(o['buyerName']).isEmpty)
        .map((o) => _text(o['userId']))
        .where((uid) => uid.isNotEmpty)
        .toSet()
        .toList();
    const chunkSize = 30; // Firestore whereIn limit
    try {
      final snaps = await Future.wait([
        for (var i = 0; i < uids.length; i += chunkSize)
          _firestore
              .collection(FirestoreCollections.users)
              .where(
                FieldPath.documentId,
                whereIn: uids.skip(i).take(chunkSize).toList(),
              )
              .get(),
      ]);
      return {
        for (final snap in snaps)
          for (final d in snap.docs) d.id: d.data(),
      };
    } on FirebaseException catch (e, s) {
      AppLogger.logError('buyer profiles', error: e, stackTrace: s);
      return const {};
    }
  }

  @override
  Future<List<OrderModel>> getAllOrders({
    bool forceRefresh = false,
    String? ownerUid,
  }) async {
    final cache = _cache;
    if (ownerUid == null && !forceRefresh && cache != null && _fresh) {
      return cache;
    }
    try {
      // Designer scope filters in the QUERY (rules require it) and skips
      // orderBy so no composite index is needed — sorted client-side.
      final snap = ownerUid == null
          ? await _firestore
                .collection(FirestoreCollections.orders)
                .orderBy('createdAt', descending: true)
                .limit(_maxFetch)
                .get()
          : await _firestore
                .collection(FirestoreCollections.orders)
                .where('ownerIds', arrayContains: ownerUid)
                .limit(_maxFetch)
                .get();

      // Designers may not read other users' profiles, so only admins get this.
      final profiles = ownerUid == null
          ? await _buyerProfiles(snap.docs.map((d) => d.data()))
          : const <String, Map<String, dynamic>>{};

      final orders = snap.docs.map((d) {
        final json = d.data();
        return OrderModel.fromFirebaseJson(
          withBuyerDetails(json, profiles[json['userId']]),
          d.id,
        );
      }).toList();
      if (ownerUid != null) {
        orders.sort((a, b) => b.createdAt.compareTo(a.createdAt));
        return orders; // designer reads are small — no shared cache
      }

      _cache = orders;
      _cachedAt = DateTime.now();
      return orders;
    } on FirebaseException catch (e, s) {
      AppLogger.logError('getAllOrders', error: e, stackTrace: s);
      throw ServerException(message: e.message ?? 'Failed to load orders');
    } catch (e, s) {
      AppLogger.logError('getAllOrders', error: e, stackTrace: s);
      throw ServerException(message: 'Unexpected error: $e');
    }
  }
}
