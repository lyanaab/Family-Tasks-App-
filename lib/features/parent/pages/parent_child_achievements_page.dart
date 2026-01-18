import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../../core/constants/colors.dart';
import '../../../services/achievement_service.dart';

enum _AchFilter { all, locked, unlocked }

class ChildAchievementsPage extends StatefulWidget {
  final String familyId;
  final String childId;
  final String childName;

  const ChildAchievementsPage({
    super.key,
    required this.familyId,
    required this.childId,
    required this.childName,
  });

  @override
  State<ChildAchievementsPage> createState() => _ChildAchievementsPageState();
}

class _ChildAchievementsPageState extends State<ChildAchievementsPage> {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  _AchFilter _filter = _AchFilter.all;

  CollectionReference<Map<String, dynamic>> get _achRef => _db
      .collection('families')
      .doc(widget.familyId)
      .collection('children')
      .doc(widget.childId)
      .collection('achievements');


  Query<Map<String, dynamic>> _query() {
    return _achRef.orderBy('title');
  }

  String _labelOf(_AchFilter f) {
    switch (f) {
      case _AchFilter.all:
        return 'All';
      case _AchFilter.locked:
        return 'Locked';
      case _AchFilter.unlocked:
        return 'Unlocked';
    }
  }

  @override
  void initState() {
    super.initState();

    AchievementService.syncProgress(
      familyId: widget.familyId,
      childId: widget.childId,
    );
  }

  List<QueryDocumentSnapshot<Map<String, dynamic>>> _sortLocally(
      List<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
      ) {
    docs.sort((a, b) {
      final da = a.data();
      final db = b.data();

      final ua = (da['unlocked'] ?? false) == true;
      final ub = (db['unlocked'] ?? false) == true;

      // 1) unlocked أولاً
      if (ua != ub) return ua ? -1 : 1;

      // 2) بعدين حسب نسبة التقدم
      final ta = ((da['target'] ?? 1) as num).toInt();
      final pa = ((da['progress'] ?? 0) as num).toInt();
      final tb = ((db['target'] ?? 1) as num).toInt();
      final pb = ((db['progress'] ?? 0) as num).toInt();

      final ra = ta <= 0 ? 0.0 : (pa / ta);
      final rb = tb <= 0 ? 0.0 : (pb / tb);

      final byRatio = rb.compareTo(ra);
      if (byRatio != 0) return byRatio;


      final tsa = da['createdAt'];
      final tsb = db['createdAt'];
      final aMs = (tsa is Timestamp) ? tsa.millisecondsSinceEpoch : 0;
      final bMs = (tsb is Timestamp) ? tsb.millisecondsSinceEpoch : 0;
      return bMs.compareTo(aMs);
    });

    return docs;
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);

    return Scaffold(
      backgroundColor: AppColors.bgTop,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        titleSpacing: 10,
        leading: const BackButton(),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Achievements',
              style: t.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w900,
                letterSpacing: -0.3,
                color: AppColors.textDark,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              widget.childName,
              style: t.textTheme.bodySmall?.copyWith(
                color: AppColors.textMuted,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: () async {
              await AchievementService.syncProgress(
                familyId: widget.familyId,
                childId: widget.childId,
              );
              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Achievements updated ✅')),
              );
            },
            icon: const Icon(Icons.refresh_rounded),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
            boxShadow: [
              BoxShadow(
                blurRadius: 18,
                offset: const Offset(0, -8),
                color: Colors.black.withOpacity(0.05),
              ),
            ],
          ),
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                  child: _SegmentFilters(
                    value: _filter,
                    onChanged: (v) => setState(() => _filter = v),
                    labelOf: _labelOf,
                  ),
                ),
              ),

              StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: _query().snapshots(),
                builder: (context, snap) {
                  if (snap.connectionState == ConnectionState.waiting) {
                    return const SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.all(18),
                        child: Center(child: CircularProgressIndicator()),
                      ),
                    );
                  }

                  if (snap.hasError) {
                    return SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.all(18),
                        child: Text(
                          'Error: ${snap.error}',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                    );
                  }

                  final allDocs = snap.data?.docs ?? [];


                  var filtered = allDocs.where((d) {
                    final unlocked = (d.data()['unlocked'] ?? false) == true;
                    switch (_filter) {
                      case _AchFilter.locked:
                        return unlocked == false;
                      case _AchFilter.unlocked:
                        return unlocked == true;
                      case _AchFilter.all:
                        return true;
                    }
                  }).toList();

                  if (filtered.isEmpty) {
                    return const SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(16, 8, 16, 18),
                        child: _EmptyState(),
                      ),
                    );
                  }


                  filtered = _sortLocally(filtered);

                  return SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
                    sliver: SliverList.separated(
                      itemCount: filtered.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 12),
                      itemBuilder: (context, i) {
                        final data = filtered[i].data();

                        final title = (data['title'] ?? 'Achievement').toString();
                        final target = ((data['target'] ?? 0) as num).toInt();
                        final progress = ((data['progress'] ?? 0) as num).toInt();
                        final unlocked = (data['unlocked'] ?? false) == true;

                        return _AchievementCardAuto(
                          title: title,
                          progress: progress,
                          target: target,
                          unlocked: unlocked,
                        );
                      },
                    ),
                  );
                },
              ),

              const SliverToBoxAdapter(child: SizedBox(height: 90)),
            ],
          ),
        ),
      ),
    );
  }
}



class _SegmentFilters extends StatelessWidget {
  final _AchFilter value;
  final ValueChanged<_AchFilter> onChanged;
  final String Function(_AchFilter) labelOf;

  const _SegmentFilters({
    required this.value,
    required this.onChanged,
    required this.labelOf,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: AppColors.sheet,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.divider),
      ),
      child: Row(
        children: _AchFilter.values.map((f) {
          final selected = f == value;

          final bg = selected ? AppColors.sheet : AppColors.surface;
          final border = selected ? AppColors.primary : AppColors.divider;
          final textColor = selected ? AppColors.textDark : AppColors.textMuted;

          return Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => onChanged(f),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: bg,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: border),
                  ),
                  child: Center(
                    child: Text(
                      labelOf(f),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                        color: textColor,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _AchievementCardAuto extends StatelessWidget {
  final String title;
  final int progress;
  final int target;
  final bool unlocked;

  const _AchievementCardAuto({
    required this.title,
    required this.progress,
    required this.target,
    required this.unlocked,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);

    final safeTarget = target <= 0 ? 1 : target;
    final clamped = progress.clamp(0, safeTarget);
    final ratio = clamped / safeTarget;

    final badgeText = unlocked ? 'Unlocked' : 'Locked';
    final badgeDot = unlocked ? AppColors.success : AppColors.textSoft;
    final icon = unlocked ? Icons.verified_rounded : Icons.lock_rounded;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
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
          _IconTile(icon: icon, toneDot: badgeDot),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: t.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w900,
                    color: AppColors.textDark,
                    letterSpacing: -0.2,
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 10),
                _StatusBadge(text: badgeText, dot: badgeDot),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: LinearProgressIndicator(
                          value: ratio,
                          minHeight: 8,
                          backgroundColor: AppColors.sheet,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            unlocked ? AppColors.success : AppColors.primary,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      '$clamped/$safeTarget',
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        color: AppColors.textDark,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  final String text;
  final Color dot;

  const _StatusBadge({required this.text, required this.dot});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.sheet,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.divider),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
          ),
          const SizedBox(width: 8),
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

class _IconTile extends StatelessWidget {
  final IconData icon;
  final Color toneDot;

  const _IconTile({required this.icon, required this.toneDot});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 46,
      height: 46,
      decoration: BoxDecoration(
        color: AppColors.sheet,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.divider),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Icon(icon, color: AppColors.textMuted, size: 20),
          Positioned(
            right: 8,
            top: 8,
            child: Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: toneDot, shape: BoxShape.circle),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.sheet,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.divider),
      ),
      child: Row(
        children: [
          const _IconTile(icon: Icons.emoji_events_rounded, toneDot: AppColors.textSoft),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'No achievements found',
                  style: t.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w900,
                    color: AppColors.textDark,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'Pull refresh or approve tasks to unlock achievements.',
                  style: t.textTheme.bodySmall?.copyWith(
                    color: AppColors.textMuted,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
