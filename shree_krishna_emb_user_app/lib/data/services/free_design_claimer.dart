import 'package:cloud_functions/cloud_functions.dart';
import 'package:shree_krishna_core/shree_krishna_core.dart';
import 'package:shree_krishna_emb/data/datasources/firebase_order_writer.dart';
import 'package:shree_krishna_emb/domain/entities/order_draft.dart';

/// Records ownership of a free design.
///
/// In LIVE mode the security rules stop the app from writing orders and
/// purchases, so the `claimFreeDesign` Cloud Function does it. In test mode the
/// app writes them itself, like the demo checkout.
class FreeDesignClaimer {
  final FirebaseOrderWriter _orderWriter;

  FreeDesignClaimer({required FirebaseOrderWriter orderWriter})
    : _orderWriter = orderWriter;

  Future<void> claim(OrderDraft draft, {required bool paymentTestMode}) async {
    if (paymentTestMode) {
      await _orderWriter.writePaidOrder(draft);
      return;
    }
    final callable = FirebaseFunctions.instanceFor(
      region: CloudFunctionNames.region,
    ).httpsCallable(CloudFunctionNames.claimFreeDesign);
    for (final item in draft.items) {
      await callable.call<Map<String, dynamic>>({'designId': item.designId});
    }
  }
}
