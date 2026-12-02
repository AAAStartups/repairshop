import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';
import '../constants/app_colors.dart';

class QFShimmer extends StatelessWidget {
  final double width;
  final double height;
  final double borderRadius;

  const QFShimmer({
    super.key,
    required this.width,
    required this.height,
    this.borderRadius = 8,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = context.qfIsDark;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final baseColor = isDark ? AppColors.darkSurfaceCard : AppColors.lightDivider;
    final highlightColor = isDark ? AppColors.darkCard : const Color(0xFFEEF5F2);

    final box = Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: baseColor,
        borderRadius: BorderRadius.circular(borderRadius),
      ),
    );

    if (reduceMotion) return box;

    return RepaintBoundary(
      child: Shimmer.fromColors(
        baseColor: baseColor,
        highlightColor: highlightColor,
        child: box,
      ),
    );
  }
}

class QFShimmerList extends StatelessWidget {
  final int count;
  final double itemHeight;

  const QFShimmerList({super.key, this.count = 4, this.itemHeight = 80});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Loading content',
      excludeSemantics: true,
      child: ListView.separated(
        physics: const NeverScrollableScrollPhysics(),
        shrinkWrap: true,
        itemCount: count,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (context, index) => QFShimmer(
          width: double.infinity,
          height: itemHeight,
          borderRadius: 16,
        ),
      ),
    );
  }
}
