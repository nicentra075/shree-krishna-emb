import 'package:flutter/material.dart';
import 'package:shree_krishna_core/shree_krishna_core.dart';

/// The brand logo from [BrandConfig], drawn at [size] x [size].
///
/// Falls back to a generic icon for white-label builds without a logo asset.
class BrandLogo extends StatelessWidget {
  final double size;

  const BrandLogo({super.key, required this.size});

  @override
  Widget build(BuildContext context) {
    final logoAsset = BrandConfig.current.logoAsset;
    if (logoAsset == null) {
      return Icon(
        Icons.spa,
        size: size,
        color: Theme.of(context).colorScheme.primary,
      );
    }
    return Image.asset(
      logoAsset,
      width: size,
      height: size,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
      excludeFromSemantics: true,
    );
  }
}
