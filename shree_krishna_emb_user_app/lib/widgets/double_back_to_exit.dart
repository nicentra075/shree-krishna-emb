import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shree_krishna_design_system/shree_krishna_design_system.dart';
import 'package:shree_krishna_emb/localisations/app_localization.dart';

/// Closes the app when back is pressed (or swiped) twice within [exitWindow].
/// The first press only shows a hint.
class DoubleBackToExit extends StatefulWidget {
  const DoubleBackToExit({required this.child, super.key});

  /// How long the second press counts, and how long the hint stays visible.
  static const Duration exitWindow = Duration(seconds: 2);

  final Widget child;

  @override
  State<DoubleBackToExit> createState() => _DoubleBackToExitState();
}

class _DoubleBackToExitState extends State<DoubleBackToExit> {
  DateTime? _lastBackPressTime;

  void _onBackPressed() {
    final now = DateTime.now();
    final lastPress = _lastBackPressTime;

    if (lastPress != null &&
        now.difference(lastPress) < DoubleBackToExit.exitWindow) {
      _lastBackPressTime = null;
      // PopScope has already blocked the pop, so close the app explicitly.
      SystemNavigator.pop();
      return;
    }

    _lastBackPressTime = now;
    AppSnackbar.showInfo(
      AppLocalization.strings.pressBackAgainToExit,
      duration: DoubleBackToExit.exitWindow,
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _onBackPressed();
      },
      child: widget.child,
    );
  }
}
