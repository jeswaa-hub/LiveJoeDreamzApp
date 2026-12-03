import 'package:flutter/material.dart';

/// Animated shimmer skeleton matching the exact container geometry of [AdminDashboardScreen].
/// Renders 2x2 KPI cards, pending approval banner, revenue trend chart card, and 7-day signups card.
class AdminDashboardSkeleton extends StatefulWidget {
  const AdminDashboardSkeleton({super.key});

  @override
  State<AdminDashboardSkeleton> createState() => _AdminDashboardSkeletonState();
}

class _AdminDashboardSkeletonState extends State<AdminDashboardSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Widget _shimmerBox({
    double? width,
    required double height,
    double radius = 8,
  }) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final slide = (_controller.value * 2.4) - 0.7;
        return Container(
          width: width,
          height: height,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(radius),
            gradient: LinearGradient(
              begin: Alignment(slide - 0.7, -0.3),
              end: Alignment(slide + 0.7, 0.3),
              colors: const [
                Color(0xFF10253A),
                Color(0xFF1B3B58),
                Color(0xFF10253A),
              ],
              stops: const [0.0, 0.5, 1.0],
            ),
          ),
        );
      },
    );
  }

  Widget _buildKpiSkeletonCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF0A1929),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _shimmerBox(width: 74, height: 10, radius: 5),
              const Spacer(),
              _shimmerBox(width: 22, height: 22, radius: 11),
            ],
          ),
          const SizedBox(height: 14),
          _shimmerBox(width: 92, height: 26, radius: 7),
          const SizedBox(height: 10),
          _shimmerBox(width: 110, height: 10, radius: 5),
        ],
      ),
    );
  }

  Widget _buildBannerSkeletonCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF0A1929),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      child: Row(
        children: [
          _shimmerBox(width: 42, height: 42, radius: 21),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _shimmerBox(width: 160, height: 14, radius: 6),
                const SizedBox(height: 8),
                _shimmerBox(width: 210, height: 10, radius: 5),
              ],
            ),
          ),
          const SizedBox(width: 12),
          _shimmerBox(width: 14, height: 14, radius: 4),
        ],
      ),
    );
  }

  Widget _buildRevenueChartSkeletonCard() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFF0A1929),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _shimmerBox(width: 96, height: 10, radius: 5),
                  const SizedBox(height: 8),
                  _shimmerBox(width: 150, height: 20, radius: 6),
                ],
              ),
              const Spacer(),
              _shimmerBox(width: 78, height: 28, radius: 10),
            ],
          ),
          const SizedBox(height: 18),
          _shimmerBox(width: double.infinity, height: 125, radius: 14),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: List.generate(
              6,
              (_) => _shimmerBox(width: 26, height: 9, radius: 4),
            ),
          ),
          const SizedBox(height: 14),
          _shimmerBox(width: double.infinity, height: 8, radius: 4),
          const SizedBox(height: 10),
          Row(
            children: [
              _shimmerBox(width: 74, height: 10, radius: 4),
              const SizedBox(width: 12),
              _shimmerBox(width: 74, height: 10, radius: 4),
              const Spacer(),
              _shimmerBox(width: 64, height: 10, radius: 4),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSignupsChartSkeletonCard() {
    const barHeights = [34.0, 56.0, 42.0, 74.0, 48.0, 64.0, 38.0];
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFF0A1929),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _shimmerBox(width: 132, height: 11, radius: 5),
              const Spacer(),
              _shimmerBox(width: 66, height: 14, radius: 5),
            ],
          ),
          const SizedBox(height: 20),
          SizedBox(
            height: 92,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: barHeights.map((h) {
                return Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    _shimmerBox(width: 24, height: h, radius: 6),
                    const SizedBox(height: 8),
                    _shimmerBox(width: 20, height: 8, radius: 4),
                  ],
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 110),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. 2x2 Bento KPI Grid
          Row(
            children: [
              Expanded(child: _buildKpiSkeletonCard()),
              const SizedBox(width: 12),
              Expanded(child: _buildKpiSkeletonCard()),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: _buildKpiSkeletonCard()),
              const SizedBox(width: 12),
              Expanded(child: _buildKpiSkeletonCard()),
            ],
          ),
          const SizedBox(height: 16),

          // 2. Pending Approvals Banner
          _buildBannerSkeletonCard(),
          const SizedBox(height: 16),

          // 3. Revenue Trend Chart Card
          _buildRevenueChartSkeletonCard(),
          const SizedBox(height: 16),

          // 4. 7-Day New Signups Card
          _buildSignupsChartSkeletonCard(),
        ],
      ),
    );
  }
}
