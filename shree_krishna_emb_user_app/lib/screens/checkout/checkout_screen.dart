import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shree_krishna_design_system/shree_krishna_design_system.dart';
import 'package:shree_krishna_emb/bloc/auth/auth_bloc.dart';
import 'package:shree_krishna_emb/bloc/auth/auth_state.dart';
import 'package:shree_krishna_emb/bloc/cart/cart_cubit.dart';
import 'package:shree_krishna_emb/bloc/checkout/checkout_cubit.dart';
import 'package:shree_krishna_emb/bloc/platform_config/platform_config_cubit.dart';
import 'package:shree_krishna_emb/bloc/purchases/purchases_cubit.dart';
import 'package:shree_krishna_emb/core/di/service_locator.dart';
import 'package:shree_krishna_emb/domain/entities/order_draft.dart';
import 'package:shree_krishna_emb/domain/services/checkout_service.dart';
import 'package:shree_krishna_emb/localisations/app_localization.dart';
import 'package:shree_krishna_emb/localisations/locales/locale_base.dart';
import 'package:shree_krishna_emb/screens/purchases/my_purchases_screen.dart';
import 'package:shree_krishna_emb/theme/app_theme.dart';

/// Order summary + Pay. Builds an [OrderDraft] from the cart and platform
/// settings, then runs the runtime-selected checkout service (mock / test
/// razorpay / server razorpay). On success: clears the cart, refreshes
/// ownership, and routes to My Purchases.
class CheckoutScreen extends StatelessWidget {
  const CheckoutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider<CheckoutCubit>(
      create: (_) => getIt<CheckoutCubit>(),
      child: const _CheckoutView(),
    );
  }
}

class _CheckoutView extends StatefulWidget {
  const _CheckoutView();

  @override
  State<_CheckoutView> createState() => _CheckoutViewState();
}

class _CheckoutViewState extends State<_CheckoutView> {
  final _emailController = TextEditingController();

  /// Buyer phone taken from the signed-in account; prefilled into Razorpay so
  /// it isn't asked again (and so UPI has the contact it needs).
  String _buyerPhone = '';

  /// True while the settings are reloaded, before the payment starts.
  bool _preparing = false;

  @override
  void initState() {
    super.initState();
    // Seed the email field + phone from the logged-in user so the buyer doesn't
    // have to retype details Razorpay would otherwise prompt for.
    final authState = getIt<AuthBloc>().state;
    if (authState is AuthAuthenticated) {
      final user = authState.user;
      if (user.email.trim().isNotEmpty) {
        _emailController.text = user.email.trim();
      }
      _buyerPhone = user.phoneNumber?.trim() ?? '';
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  OrderDraft _buildDraft(BuildContext context) {
    final cart = context.read<CartCubit>().state;
    final config = context.read<PlatformConfigCubit>().state;
    return OrderDraft.fromCart(
      items: cart.items,
      platformFeePercent: config.feePercent,
      gstPercent: config.gstPercent,
      buyerEmail: _emailController.text.trim().isEmpty
          ? config.buyerSupportEmail
          : _emailController.text.trim(),
      buyerPhone: _buyerPhone,
    );
  }

  Future<void> _onPay(BuildContext context) async {
    if (_preparing) return;
    final checkoutCubit = context.read<CheckoutCubit>();
    final configCubit = context.read<PlatformConfigCubit>();
    final shownTotal = _buildDraft(context).total;

    // The settings were loaded when the app opened. Fees or the payment mode may
    // have changed since, and without them the app would assume test mode.
    setState(() => _preparing = true);
    await configCubit.load();
    if (!context.mounted) return;
    setState(() => _preparing = false);

    final config = configCubit.state;
    if (config.status != PlatformConfigStatus.loaded) {
      AppSnackbar.showError(AppLocalization.strings.noInternetConnection);
      return;
    }
    final draft = _buildDraft(context);
    if (draft.total != shownTotal) {
      AppSnackbar.showError(AppLocalization.strings.paymentPriceChanged);
      return;
    }
    await checkoutCubit.pay(
      draft: draft,
      paymentTestMode: config.paymentTestMode,
      razorpayKeyId: config.razorpayKeyId,
      useServerInTestMode: config.useServerInTestMode,
      businessName: config.config?.settings.sellerName ?? 'Shree Krishna',
    );
  }

  String _failureMessage(CheckoutFailure? failure) {
    final strings = AppLocalization.strings;
    return switch (failure) {
      CheckoutFailure.network => strings.noInternetConnection,
      CheckoutFailure.priceChanged => strings.paymentPriceChanged,
      CheckoutFailure.alreadyOwned => strings.paymentAlreadyOwned,
      CheckoutFailure.itemsUnavailable => strings.paymentItemsUnavailable,
      CheckoutFailure.notConfigured => strings.paymentNotConfigured,
      CheckoutFailure.generic || null => strings.paymentFailed,
    };
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalization.strings;
    final processing = context.select<CheckoutCubit, bool>(
      (c) => c.state.isProcessing,
    );
    // Leaving mid-payment would drop Razorpay's answer.
    return PopScope(canPop: !processing, child: _scaffold(context, strings));
  }

  Widget _scaffold(BuildContext context, LocaleStrings strings) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppAppBar(
        title: strings.checkoutTitle,
        onBack: () => Navigator.maybePop(context),
      ),
      body: BlocConsumer<CheckoutCubit, CheckoutState>(
        listener: (context, state) async {
          switch (state.status) {
            case CheckoutStatus.success:
              // Capture before awaiting so no BuildContext crosses async gaps.
              final navigator = Navigator.of(context);
              final cartCubit = context.read<CartCubit>();
              final purchasesCubit = context.read<PurchasesCubit>();
              // Whoever recorded the order also emptied the saved cart, keeping
              // anything added meanwhile. Show that, and the new ownership.
              await cartCubit.load();
              await purchasesCubit.refresh();
              AppSnackbar.showSuccess(strings.paymentSuccessMessage);
              navigator.pushReplacement(
                MaterialPageRoute(builder: (_) => const MyPurchasesScreen()),
              );
              break;
            case CheckoutStatus.pending:
              // Paid but unconfirmed: leave checkout so nobody pays twice.
              final cartCubit = context.read<CartCubit>();
              Navigator.of(context).pushReplacement(
                MaterialPageRoute(
                  builder: (_) =>
                      MyPurchasesScreen(notice: strings.paymentPending),
                ),
              );
              await cartCubit.load();
              break;
            case CheckoutStatus.cancelled:
              AppSnackbar.showError(strings.paymentCancelled);
              context.read<CheckoutCubit>().reset();
              break;
            case CheckoutStatus.error:
              AppSnackbar.showError(_failureMessage(state.failure));
              context.read<CheckoutCubit>().reset();
              // The server may have corrected prices or removed designs.
              await context.read<CartCubit>().load();
              break;
            case CheckoutStatus.idle:
            case CheckoutStatus.processing:
              break;
          }
        },
        builder: (context, checkout) {
          return Stack(
            children: [
              _form(context, checkout.isProcessing || _preparing),
              if (checkout.isProcessing || _preparing)
                Positioned.fill(
                  child: ColoredBox(
                    color: Colors.black.withValues(alpha: 0.3),
                    child: const Center(child: AppLoader()),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _form(BuildContext context, bool processing) {
    final strings = AppLocalization.strings;
    return BlocBuilder<CartCubit, CartState>(
      builder: (context, cart) {
        if (cart.isEmpty) {
          return AppEmptyState(
            message: strings.cartEmptyMessage,
            icon: Icons.shopping_cart_outlined,
          );
        }
        return BlocBuilder<PlatformConfigCubit, PlatformConfigState>(
          builder: (context, config) {
            final draft = OrderDraft.fromCart(
              items: cart.items,
              platformFeePercent: config.feePercent,
              gstPercent: config.gstPercent,
            );
            return Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      Text(
                        strings.orderSummary,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.bodyLarge(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),
                      ...cart.items.map(
                        (i) => Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  i.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTextStyles.bodyMedium(),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Text(
                                i.price <= 0 ? strings.free : '₹${i.price}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyles.bodyMedium(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const Divider(height: 24),
                      _amountRow(context, strings.subtotal, draft.subtotal),
                      // Fee / GST shown only when the admin has them active.
                      if (config.platformFeeActive) ...[
                        const SizedBox(height: 6),
                        _amountRow(
                          context,
                          '${strings.platformFee} '
                          '(${config.feePercent.toStringAsFixed(0)}%)',
                          draft.platformFee,
                        ),
                      ],
                      if (config.gstActive) ...[
                        const SizedBox(height: 6),
                        _amountRow(
                          context,
                          '${strings.gst} '
                          '(${config.gstPercent.toStringAsFixed(0)}%)',
                          draft.gst,
                        ),
                      ],
                      const Divider(height: 24),
                      _amountRow(
                        context,
                        strings.grandTotal,
                        draft.total,
                        emphasize: true,
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
                  child: AppButton(
                    label: draft.isFree
                        ? strings.payNow
                        : '${strings.payNow}  •  ₹${draft.total}',
                    leadingIcon: Icons.lock_outline,
                    isFullWidth: true,
                    isLoading: processing,
                    onPressed: processing ? null : () => _onPay(context),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _amountRow(
    BuildContext context,
    String label,
    int amount, {
    bool emphasize = false,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    final labelStyle = emphasize
        ? AppTextStyles.bodyLarge(fontWeight: FontWeight.bold)
        : AppTextStyles.bodyMedium(color: colorScheme.onSurfaceVariant);
    final valueStyle = emphasize
        ? AppTextStyles.bodyLarge(
            color: AppTheme.primaryLight,
            fontWeight: FontWeight.bold,
          )
        : AppTextStyles.bodyMedium(fontWeight: FontWeight.w600);
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: labelStyle,
          ),
        ),
        const SizedBox(width: 12),
        Text(
          '₹$amount',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: valueStyle,
        ),
      ],
    );
  }
}
