import 'package:flutter/widgets.dart';

/// Screen-size rules shared by the admin panel.
class AppBreakpoints {
  AppBreakpoints._();

  /// Below this width the panel uses the phone shell (app bar + drawer).
  static const double mobile = 768;

  /// Below this shortest side the device is a phone, even in landscape.
  static const double phoneShortestSide = 480;

  /// Content narrower than this stacks its controls instead of using one row.
  static const double compactContent = 600;

  /// Whether the phone shell is in use. Its app bar already names the open
  /// section, so views leave out their own page title.
  static bool isMobile(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return size.width < mobile || size.shortestSide < phoneShortestSide;
  }

  /// Side padding for page content.
  static double pagePadding(BuildContext context) =>
      isMobile(context) ? 16 : 24;
}
