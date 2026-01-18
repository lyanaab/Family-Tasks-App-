import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/colors.dart';
import '../../../providers/session_provider.dart';
import 'child_shell.dart';

class ChildCompletedTasksPage extends StatelessWidget {
  const ChildCompletedTasksPage({super.key});

  @override
  Widget build(BuildContext context) {
    final familyId = FirebaseAuth.instance.currentUser?.uid;
    final childId = context.watch<SessionProvider>().lastChildId;

    Widget content;

    if (familyId == null) {
      content = const Center(child: Text('Not logged in'));
    } else if (childId == null || childId.isEmpty) {
      content = const Center(child: Text('Pick a player first'));
    } else {
      final tasksQuery = FirebaseFirestore.instance
          .collection('families')
          .doc(familyId)
          .collection('tasks')
          .where('assignedChildId', isEqualTo: childId)
          .where('status', isEqualTo: 'approved');

      content = StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: tasksQuery.snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          }

          final docs = snapshot.data?.docs ?? [];

          docs.sort((a, b) {
            final ta = a.data()['createdAt'];
            final tb = b.data()['createdAt'];
            final am = (ta is Timestamp) ? ta.millisecondsSinceEpoch : 0;
            final bm = (tb is Timestamp) ? tb.millisecondsSinceEpoch : 0;
            return bm.compareTo(am);
          });

          final totalWins = docs.length;
          final stars = docs.fold<int>(0, (sum, d) {
            final p = d.data()['points'];
            return sum + ((p is num) ? p.toInt() : 0);
          });

          if (docs.isEmpty) {
            return const _WinsEmptyState();
          }

          return ScrollConfiguration(
            behavior: const _NoGlowScroll(),
            child: CustomScrollView(
              physics: const BouncingScrollPhysics(),
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                    child: _WinsHeaderCard(
                      totalWins: totalWins,
                      totalStars: stars,
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 2, 16, 10),
                    child: Row(
                      children: const [
                        Text(
                          'Completed Missions',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                            color: AppColors.textDark,
                            letterSpacing: -0.2,
                          ),
                        ),
                        SizedBox(width: 8),
                        Text('🏆', style: TextStyle(fontSize: 16)),
                      ],
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  sliver: SliverList.separated(
                    itemCount: docs.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, i) {
                      final data = docs[i].data();
                      final title = (data['title'] ?? 'Mission').toString();
                      final category = (data['category'] ?? '').toString();
                      final points = data['points'];
                      final pointsInt = (points is num) ? points.toInt() : 0;

                      final createdAt = data['createdAt'];
                      final dateText = _formatDate(createdAt);

                      return _WinTile(
                        title: title,
                        category: category,
                        points: pointsInt,
                        dateText: dateText,
                      );
                    },
                  ),
                ),
                const SliverToBoxAdapter(child: SizedBox(height: 90)),
              ],
            ),
          );
        },
      );
    }

    return ChildShell(
      title: 'Wins',
      topSafeArea: false,
      allowSwitchPlayer: false,
      allowLogout: false,
      body: content,
    );
  }

  static String _formatDate(dynamic createdAt) {
    if (createdAt is! Timestamp) return '';
    final dt = createdAt.toDate();
    final mm = dt.month.toString().padLeft(2, '0');
    final dd = dt.day.toString().padLeft(2, '0');
    return '$dd/$mm/${dt.year}';
  }
}

class _NoGlowScroll extends ScrollBehavior {
  const _NoGlowScroll();

  @override
  Widget buildOverscrollIndicator(
      BuildContext context,
      Widget child,
      ScrollableDetails details,
      ) {
    return child;
  }
}

class _WinsHeaderCard extends StatelessWidget {
  final int totalWins;
  final int totalStars;

  const _WinsHeaderCard({
    required this.totalWins,
    required this.totalStars,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: LinearGradient(
          colors: [
            const Color(0xFFFFE8D6).withOpacity(0.85),
            const Color(0xFFFFF2E6).withOpacity(0.95),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(color: AppColors.divider),
      ),
      child: Row(
        children: [
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              color: AppColors.accent.withOpacity(0.14),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.divider),
            ),
            child: const Center(child: Text('🏆', style: TextStyle(fontSize: 22))),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Your Wins',
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    color: AppColors.textDark,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '$totalWins missions completed • $totalStars stars earned',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: AppColors.textMuted,
                    height: 1.15,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          _PillCount(
            label: 'Stars',
            value: totalStars,
            tint: const Color(0xFFFFC857),
          ),
        ],
      ),
    );
  }
}

class _PillCount extends StatelessWidget {
  final String label;
  final int value;
  final Color tint;

  const _PillCount({
    required this.label,
    required this.value,
    required this.tint,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: tint.withOpacity(0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.divider),
      ),
      child: Row(
        children: [
          const Text('⭐', style: TextStyle(fontSize: 14)),
          const SizedBox(width: 6),
          Text(
            '$value',
            style: const TextStyle(
              fontWeight: FontWeight.w900,
              color: AppColors.textDark,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}

class _WinTile extends StatelessWidget {
  final String title;
  final String category;
  final int points;
  final String dateText;

  const _WinTile({
    required this.title,
    required this.category,
    required this.points,
    required this.dateText,
  });

  Color _tintFromCategory(String cat) {
    final c = cat.toLowerCase();
    if (c.contains('study') || c.contains('school')) return AppColors.primary;
    if (c.contains('sport')) return const Color(0xFF4CAF50);
    if (c.contains('hygiene')) return const Color(0xFF00ACC1);
    if (c.contains('prayer')) return const Color(0xFF7C5CFF);
    if (c.contains('art')) return const Color(0xFFFF7A59);
    if (c.contains('behavior')) return AppColors.accent;
    return AppColors.primary;
  }

  @override
  Widget build(BuildContext context) {
    final tint = _tintFromCategory(category);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.sheet,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.divider),
        boxShadow: [
          BoxShadow(
            blurRadius: 14,
            offset: const Offset(0, 10),
            color: Colors.black.withOpacity(0.04),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: tint.withOpacity(0.14),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.divider),
            ),
            child: const Center(
              child: Icon(Icons.verified_rounded, color: AppColors.textDark),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    color: AppColors.textDark,
                    fontSize: 14,
                    height: 1.15,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (category.isNotEmpty)
                      _TinyChip(
                        text: category,
                        tint: tint,
                        icon: Icons.category_rounded,
                      ),
                    if (dateText.isNotEmpty)
                      _TinyChip(
                        text: dateText,
                        tint: AppColors.accent,
                        icon: Icons.calendar_month_rounded,
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          _StarPill(points: points),
        ],
      ),
    );
  }
}

class _TinyChip extends StatelessWidget {
  final String text;
  final Color tint;
  final IconData icon;

  const _TinyChip({
    required this.text,
    required this.tint,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: tint.withOpacity(0.10),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.divider),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: AppColors.textMuted),
          const SizedBox(width: 6),
          Text(
            text,
            style: const TextStyle(
              fontWeight: FontWeight.w900,
              color: AppColors.textDark,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}

class _StarPill extends StatelessWidget {
  final int points;
  const _StarPill({required this.points});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFFFC857).withOpacity(0.16),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.divider),
      ),
      child: Row(
        children: [
          const Text('⭐', style: TextStyle(fontSize: 14)),
          const SizedBox(width: 6),
          Text(
            '$points',
            style: const TextStyle(
              fontWeight: FontWeight.w900,
              color: AppColors.textDark,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}

class _WinsEmptyState extends StatelessWidget {
  const _WinsEmptyState();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 22, 22, 22),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.sheet,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: AppColors.divider),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: const [
              Text('🏆', style: TextStyle(fontSize: 34)),
              SizedBox(height: 10),
              Text(
                'No wins yet…',
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  color: AppColors.textDark,
                  fontSize: 16,
                ),
              ),
              SizedBox(height: 6),
              Text(
                'Complete your first mission and you’ll see it here! 🚀',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: AppColors.textMuted,
                  height: 1.2,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
