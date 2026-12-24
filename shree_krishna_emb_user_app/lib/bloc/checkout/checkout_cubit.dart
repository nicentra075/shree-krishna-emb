import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shree_krishna_emb/core/utils/app_logger.dart';
import 'package:shree_krishna_emb/data/services/checkout_service_factory.dart';
import 'package:shree_krishna_emb/domain/entities/order_draft.dart';
import 'package:shree_krishna_emb/domain/services/checkout_service.dart';

enum CheckoutStatus { idle, processing, success, pending, cancelled, error }

class CheckoutState extends Equatable {
  final CheckoutStatus status;
  final String? orderId;
  final CheckoutFailure? failure;

  const CheckoutState({
    this.status = CheckoutStatus.idle,
    this.orderId,
    this.failure,
  });

  bool get isProcessing => status == CheckoutStatus.processing;

  CheckoutState copyWith({
    CheckoutStatus? status,
    String? orderId,
    CheckoutFailure? failure,
  }) => CheckoutState(
    status: status ?? this.status,
    orderId: orderId,
    failure: failure,
  );

  @override
  List<Object?> get props => [status, orderId, failure];
}

/// Drives a single checkout attempt. Created per checkout screen (factory),
/// builds the correct [CheckoutService] from the resolved payment mode + key.
class CheckoutCubit extends Cubit<CheckoutState> {
  final CheckoutServiceFactory factory;

  CheckoutService? _service;

  CheckoutCubit({required this.factory}) : super(const CheckoutState());

  Future<void> pay({
    required OrderDraft draft,
    required bool paymentTestMode,
    required String razorpayKeyId,
    required bool useServerInTestMode,
    required String businessName,
  }) async {
    if (state.isProcessing) return;
    emit(state.copyWith(status: CheckoutStatus.processing));

    _service?.dispose();
    final service = factory.create(
      paymentTestMode: paymentTestMode,
      razorpayKeyId: razorpayKeyId,
      useServerInTestMode: useServerInTestMode,
      businessName: businessName,
    );
    _service = service;

    final CheckoutResult result;
    try {
      result = await service.pay(draft);
    } catch (e, s) {
      AppLogger.logError('Checkout failed', error: e, stackTrace: s);
      if (isClosed) return;
      emit(
        state.copyWith(
          status: CheckoutStatus.error,
          failure: CheckoutFailure.generic,
        ),
      );
      return;
    }

    if (isClosed) return;
    if (result.success) {
      emit(
        state.copyWith(status: CheckoutStatus.success, orderId: result.orderId),
      );
    } else if (result.pending) {
      emit(
        state.copyWith(status: CheckoutStatus.pending, orderId: result.orderId),
      );
    } else if (result.cancelled) {
      emit(state.copyWith(status: CheckoutStatus.cancelled));
    } else {
      emit(
        state.copyWith(
          status: CheckoutStatus.error,
          failure: result.failure ?? CheckoutFailure.generic,
        ),
      );
    }
  }

  /// Resets back to idle so the screen can re-enable the Pay button after a
  /// cancellation or error.
  void reset() {
    if (isClosed) return;
    emit(const CheckoutState());
  }

  @override
  Future<void> close() {
    _service?.dispose();
    return super.close();
  }
}
