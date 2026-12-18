import 'package:flutter/material.dart';

import '../../core/extensions/extensions.dart';
import '../../core/styles/app_colors.dart';
import '../../core/styles/app_spacing.dart';

/// Lightweight shimmer skeleton — no extra package.
class AppShimmer extends StatefulWidget {
  const AppShimmer({
    super.key,
    required this.child,
  });

  final Widget child;

  @override
  State<AppShimmer> createState() => _AppShimmerState();
}

class _AppShimmerState extends State<AppShimmer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final t = _controller.value;
        return ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (bounds) {
            return LinearGradient(
              begin: Alignment(-1.0 - t * 2, 0),
              end: Alignment(1.0 + t * 2, 0),
              colors: [
                AppColors.surfaceCard,
                AppColors.surfaceRaised,
                AppColors.surfaceCard,
              ],
              stops: const [0.25, 0.5, 0.75],
            ).createShader(bounds);
          },
          child: child,
        );
      },
      child: widget.child,
    );
  }
}

class AppShimmerBox extends StatelessWidget {
  const AppShimmerBox({
    super.key,
    this.height = 16,
    this.width,
    this.radius,
  });

  final double height;
  final double? width;
  final double? radius;

  @override
  Widget build(BuildContext context) {
    return AppShimmer(
      child: Container(
        height: context.dw(height),
        width: width == null ? double.infinity : context.dw(width!),
        decoration: BoxDecoration(
          color: AppColors.surfaceCard,
          borderRadius: BorderRadius.circular(
            context.dw(radius ?? AppSpacing.radiusMd),
          ),
        ),
      ),
    );
  }
}

/// Home / list placeholder while Firestore loads.
class AppListShimmer extends StatelessWidget {
  const AppListShimmer({
    super.key,
    this.itemCount = 4,
    this.itemHeight = 96,
  });

  final int itemCount;
  final double itemHeight;

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      physics: const NeverScrollableScrollPhysics(),
      shrinkWrap: true,
      itemCount: itemCount,
      separatorBuilder: (_, _) => SizedBox(height: context.dw(AppSpacing.t10)),
      itemBuilder: (_, _) => AppShimmerBox(height: itemHeight),
    );
  }
}

class AppHomeShimmer extends StatelessWidget {
  const AppHomeShimmer({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppShimmerBox(height: 88, radius: AppSpacing.radiusLg),
        SizedBox(height: context.dw(AppSpacing.t30)),
        Row(
          children: [
            Expanded(child: AppShimmerBox(height: 72)),
            SizedBox(width: context.dw(AppSpacing.t10)),
            Expanded(child: AppShimmerBox(height: 72)),
          ],
        ),
        SizedBox(height: context.dw(AppSpacing.t10)),
        Row(
          children: [
            Expanded(child: AppShimmerBox(height: 72)),
            SizedBox(width: context.dw(AppSpacing.t10)),
            Expanded(child: AppShimmerBox(height: 72)),
          ],
        ),
        SizedBox(height: context.dw(AppSpacing.t30)),
        AppShimmerBox(height: 56),
        SizedBox(height: context.dw(AppSpacing.t30)),
        const AppListShimmer(itemCount: 2, itemHeight: 110),
      ],
    );
  }
}
