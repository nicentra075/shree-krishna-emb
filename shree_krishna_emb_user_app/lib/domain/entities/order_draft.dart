import 'package:equatable/equatable.dart';
import 'package:shree_krishna_core/shree_krishna_core.dart';

/// A pre-payment order computed client-side for display + the test/demo write
/// path. ALL amounts are integer rupees. The live server path recomputes these
/// authoritatively; this draft is the display/test source.
class OrderDraft extends Equatable {
  final List<CartItemEntity> items;
  final String buyerName;
  final String buyerEmail;
  final String buyerPhone;

  /// Integer rupees.
  final int subtotal;
  final int platformFee;
  final int gst;
  final int total;

  final double platformFeePercent;
  final double gstPercent;

  const OrderDraft({
    required this.items,
    this.buyerName = '',
    this.buyerEmail = '',
    this.buyerPhone = '',
    required this.subtotal,
    required this.platformFee,
    required this.gst,
    required this.total,
    required this.platformFeePercent,
    required this.gstPercent,
  });

  bool get isFree => total <= 0;

  /// Razorpay options for the buyer details we already know: `prefill` supplies
  /// them and `hidden` removes their fields, since prefilled fields alone are
  /// still shown. Unknown details are left out so Razorpay asks for them.
  Map<String, dynamic> get razorpayContactOptions {
    final email = buyerEmail.trim();
    final contact = _razorpayContact;
    final prefill = <String, dynamic>{
      if (email.isNotEmpty) 'email': email,
      'contact': ?contact,
    };
    if (prefill.isEmpty) return const <String, dynamic>{};
    return <String, dynamic>{
      'prefill': prefill,
      'hidden': <String, dynamic>{for (final key in prefill.keys) key: true},
    };
  }

  /// [buyerPhone] as `+{country code}{number}`, or null when it isn't a usable
  /// number: hiding a bad one would leave the buyer unable to correct it.
  String? get _razorpayContact {
    final phone = buyerPhone.replaceAll(RegExp(r'[^0-9+]'), '');
    if (RegExp(r'^[0-9]{10}$').hasMatch(phone)) return '+91$phone';
    final valid = phone.startsWith('+91')
        ? RegExp(r'^\+91[0-9]{10}$')
        : RegExp(r'^\+[0-9]{8,15}$');
    return valid.hasMatch(phone) ? phone : null;
  }

  /// Builds a draft from cart items and the platform fee/gst percentages.
  /// Mirrors the server fee formula (round each step) but in integer rupees.
  factory OrderDraft.fromCart({
    required List<CartItemEntity> items,
    required double platformFeePercent,
    required double gstPercent,
    String buyerName = '',
    String buyerEmail = '',
    String buyerPhone = '',
  }) {
    final subtotal = items.fold<int>(0, (sum, i) => sum + i.price);
    final platformFee = (subtotal * platformFeePercent / 100).round();
    final gst = ((subtotal + platformFee) * gstPercent / 100).round();
    final total = subtotal + platformFee + gst;
    return OrderDraft(
      items: items,
      buyerName: buyerName,
      buyerEmail: buyerEmail,
      buyerPhone: buyerPhone,
      subtotal: subtotal,
      platformFee: platformFee,
      gst: gst,
      total: total,
      platformFeePercent: platformFeePercent,
      gstPercent: gstPercent,
    );
  }

  OrderDraft copyWith({
    String? buyerName,
    String? buyerEmail,
    String? buyerPhone,
  }) => OrderDraft(
    items: items,
    buyerName: buyerName ?? this.buyerName,
    buyerEmail: buyerEmail ?? this.buyerEmail,
    buyerPhone: buyerPhone ?? this.buyerPhone,
    subtotal: subtotal,
    platformFee: platformFee,
    gst: gst,
    total: total,
    platformFeePercent: platformFeePercent,
    gstPercent: gstPercent,
  );

  @override
  List<Object?> get props => [
    items,
    buyerName,
    buyerEmail,
    buyerPhone,
    subtotal,
    platformFee,
    gst,
    total,
    platformFeePercent,
    gstPercent,
  ];
}
