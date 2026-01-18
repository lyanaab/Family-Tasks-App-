import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'package:finalproject/services/reward_service.dart';
import 'package:finalproject/services/achievement_service.dart';
import '../../../core/constants/colors.dart';

class ParentChildSubmissionsPage extends StatefulWidget {
  final String familyId;
  final String childId;
  final String childName;

  const ParentChildSubmissionsPage({
    super.key,
    required this.familyId,
    required this.childId,
    required this.childName,
  });

  @override
  State<ParentChildSubmissionsPage> createState() =>
      _ParentChildSubmissionsPageState();
}

class _ParentChildSubmissionsPageState extends State<ParentChildSubmissionsPage> {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _submissionsRef => _db
      .collection('families')
      .doc(widget.familyId)
      .collection('submissions');

  CollectionReference<Map<String, dynamic>> get _tasksRef => _db
      .collection('families')
      .doc(widget.familyId)
      .collection('tasks');

  DocumentReference<Map<String, dynamic>> get _childRef => _db
      .collection('families')
      .doc(widget.familyId)
      .collection('children')
      .doc(widget.childId);


  final Map<String, Map<String, dynamic>> _taskCache = {};
  final Set<String> _loadingTaskIds = {};



  Query<Map<String, dynamic>> get _pendingQuery => _submissionsRef
      .where('childId', isEqualTo: widget.childId);



  void _showImageDialog(String url) {
    showDialog(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: Image.network(url, fit: BoxFit.cover),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: TextButton(
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.textDark,
                    backgroundColor: AppColors.sheet,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                      side: const BorderSide(color: AppColors.divider),
                    ),
                  ),
                  onPressed: () => Navigator.pop(context),
                  child: const Text(
                    'Close',
                    style: TextStyle(fontWeight: FontWeight.w900),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _fmtTimestamp(Timestamp? ts) {
    if (ts == null) return '';
    final d = ts.toDate();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${d.year}-${two(d.month)}-${two(d.day)} • ${two(d.hour)}:${two(d.minute)}';
  }

  DateTime _tsToDateSafe(dynamic v) {
    if (v is Timestamp) return v.toDate();

    return DateTime.fromMillisecondsSinceEpoch(0);
  }



  Future<void> _ensureTasksLoaded(List<String> taskIds) async {
    final missing = taskIds
        .where((id) =>
    id.isNotEmpty &&
        !_taskCache.containsKey(id) &&
        !_loadingTaskIds.contains(id))
        .toList();

    if (missing.isEmpty) return;

    _loadingTaskIds.addAll(missing);

    const chunkSize = 10;
    for (var i = 0; i < missing.length; i += chunkSize) {
      final chunk = missing.sublist(i, (i + chunkSize).clamp(0, missing.length));

      try {
        final snap =
        await _tasksRef.where(FieldPath.documentId, whereIn: chunk).get();
        for (final doc in snap.docs) {
          _taskCache[doc.id] = doc.data();
        }
      } catch (_) {

      } finally {
        for (final id in chunk) {
          _loadingTaskIds.remove(id);
        }
      }
    }

    if (mounted) setState(() {});
  }



  Future<void> _approveSubmission({
    required String submissionId,
    required String taskId,
  }) async {
    if (taskId.isEmpty) return;

    final submissionRef = _submissionsRef.doc(submissionId);
    final taskRef = _tasksRef.doc(taskId);

    int? newPoints;

    await _db.runTransaction((tx) async {
      final submissionSnap = await tx.get(submissionRef);
      if (!submissionSnap.exists) return;

      final submission = submissionSnap.data() as Map<String, dynamic>;
      final status = (submission['status'] ?? 'submitted').toString();
      final childId = (submission['childId'] ?? '').toString();

      if (status != 'submitted') return;
      if (childId != widget.childId) return;

      final taskSnap = await tx.get(taskRef);
      if (!taskSnap.exists) return;

      final task = taskSnap.data() as Map<String, dynamic>;
      final assignedChildId = (task['assignedChildId'] ?? '').toString();
      if (assignedChildId != widget.childId) return;

      final taskPointsNum = (task['points'] ?? 0) as num;
      final taskPoints = taskPointsNum.toInt();

      final childSnap = await tx.get(_childRef);
      final childData = childSnap.data() as Map<String, dynamic>?;
      final currentPointsNum = (childData?['points'] ?? 0) as num;
      final currentPoints = currentPointsNum.toInt();

      newPoints = currentPoints + taskPoints;

      tx.update(submissionRef, {
        'status': 'approved',
        'reviewedAt': Timestamp.now(),
      });

      tx.update(taskRef, {
        'status': 'approved',
        'approvedAt': Timestamp.now(),
      });

      tx.update(_childRef, {
        'points': newPoints,
      });
    });

    if (newPoints == null) return;


    try {
      await RewardService.unlockEligibleRewards(
        familyId: widget.familyId,
        childId: widget.childId,
        childPoints: newPoints!,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Reward unlock error: $e')),
        );
      }
    }


    try {
      await AchievementService.syncProgress(
        familyId: widget.familyId,
        childId: widget.childId,
      );
    } catch (_) {

    }

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Approved ✅ Points updated to: $newPoints')),
    );
  }

  Future<void> _rejectSubmission({
    required String submissionId,
    required String taskId,
  }) async {
    if (taskId.isEmpty) return;

    final submissionRef = _submissionsRef.doc(submissionId);
    final taskRef = _tasksRef.doc(taskId);

    await _db.runTransaction((tx) async {
      final submissionSnap = await tx.get(submissionRef);
      if (!submissionSnap.exists) return;

      final submission = submissionSnap.data() as Map<String, dynamic>;
      final status = (submission['status'] ?? 'submitted').toString();
      final childId = (submission['childId'] ?? '').toString();

      if (status != 'submitted') return;
      if (childId != widget.childId) return;

      tx.update(submissionRef, {
        'status': 'rejected',
        'reviewedAt': Timestamp.now(),
      });

      tx.update(taskRef, {
        'status': 'assigned',
        'submittedAt': FieldValue.delete(),
      });
    });

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Rejected ❌ Task returned to the child')),
    );
  }

  Future<void> _confirmDecision({
    required bool approve,
    required String title,
    required VoidCallback onYes,
  }) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                approve ? 'Approve submission?' : 'Reject submission?',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                  color: AppColors.textDark,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  color: AppColors.textMuted,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: TextButton(
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.textDark,
                        backgroundColor: AppColors.sheet,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: const BorderSide(color: AppColors.divider),
                        ),
                      ),
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text(
                        'Cancel',
                        style: TextStyle(fontWeight: FontWeight.w900),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor:
                        approve ? AppColors.primary : AppColors.textDark,
                        foregroundColor: AppColors.surface,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      onPressed: () => Navigator.pop(context, true),
                      child: Text(
                        approve ? 'Approve' : 'Reject',
                        style: const TextStyle(fontWeight: FontWeight.w900),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );

    if (ok == true) onYes();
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
        title: Text(
          'Submissions',
          style: t.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w900,
            letterSpacing: -0.3,
            color: AppColors.textDark,
          ),
        ),
        actions: const [SizedBox(width: 6)],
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
          child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: _pendingQuery.snapshots(),
            builder: (context, snap) {
              if (snap.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }

              if (snap.hasError) {
                final err = snap.error;
                debugPrint('Submissions stream error: $err');
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      'Firestore error:\n$err',
                      textAlign: TextAlign.center,
                    ),
                  ),
                );
              }

              final allDocs = (snap.data?.docs ?? []).toList();


              allDocs.sort((a, b) {
                final da = _tsToDateSafe(a.data()['submittedAt']);
                final db = _tsToDateSafe(b.data()['submittedAt']);
                return db.compareTo(da);
              });


              final docs = allDocs.where((d) {
                final s = d.data();
                return (s['status'] ?? '').toString() == 'submitted';
              }).toList();

              final pendingCount = docs.length;


              final taskIds = docs
                  .map((d) => (d.data()['taskId'] ?? '').toString())
                  .where((id) => id.isNotEmpty)
                  .toSet()
                  .toList();

              WidgetsBinding.instance.addPostFrameCallback((_) {
                _ensureTasksLoaded(taskIds);
              });

              return CustomScrollView(
                slivers: [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                      child: _TopSummaryCard(
                        childName: widget.childName,
                        waitingCount: pendingCount,
                      ),
                    ),
                  ),
                  if (docs.isEmpty)
                    const SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(16, 8, 16, 18),
                        child: _NoPendingState(),
                      ),
                    )
                  else
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
                      sliver: SliverList.separated(
                        itemCount: docs.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 12),
                        itemBuilder: (context, i) {
                          final sDoc = docs[i];
                          final s = sDoc.data();

                          final taskId = (s['taskId'] ?? '').toString();
                          final submittedAt = s['submittedAt'] as Timestamp?;
                          final imageUrl = s['imageUrl'];
                          final hasImage =
                              imageUrl is String && imageUrl.isNotEmpty;

                          final task = _taskCache[taskId];
                          final title = (task?['title'] ?? 'Task').toString();
                          final points = (task?['points'] ?? 0);

                          return _SubmissionCard(
                            title: title,
                            subtitle: _fmtTimestamp(submittedAt),
                            points: points,
                            hasImage: hasImage,
                            onOpenImage:
                            hasImage ? () => _showImageDialog(imageUrl) : null,
                            onReject: () => _confirmDecision(
                              approve: false,
                              title: title,
                              onYes: () => _rejectSubmission(
                                submissionId: sDoc.id,
                                taskId: taskId,
                              ),
                            ),
                            onApprove: () => _confirmDecision(
                              approve: true,
                              title: title,
                              onYes: () => _approveSubmission(
                                submissionId: sDoc.id,
                                taskId: taskId,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  const SliverToBoxAdapter(child: SizedBox(height: 80)),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/* ------------------------------ TOP SUMMARY ------------------------------ */

class _TopSummaryCard extends StatelessWidget {
  final String childName;
  final int waitingCount;

  const _TopSummaryCard({
    required this.childName,
    required this.waitingCount,
  });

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
      child: Column(
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Container(
              width: 54,
              height: 6,
              decoration: BoxDecoration(
                color: AppColors.primary.withOpacity(0.20),
                borderRadius: BorderRadius.circular(99),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _IconTile(icon: Icons.inbox_rounded),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Pending approvals',
                      style: t.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w900,
                        color: AppColors.textDark,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Quick snapshot for $childName',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _StatChip(
            title: 'Waiting',
            value: '$waitingCount',
            badgeColor: AppColors.accent.withOpacity(0.20),
          ),
        ],
      ),
    );
  }
}

class _StatChip extends StatelessWidget {
  final String title;
  final String value;
  final Color badgeColor;

  const _StatChip({
    required this.title,
    required this.value,
    required this.badgeColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.divider),
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: badgeColor,
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Center(
              child: SizedBox(
                width: 8,
                height: 8,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: AppColors.textMuted,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textMuted,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    color: AppColors.textDark,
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

/* ------------------------------ LIST ITEMS ------------------------------ */

class _SubmissionCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final dynamic points;

  final bool hasImage;
  final VoidCallback? onOpenImage;
  final VoidCallback onReject;
  final VoidCallback onApprove;

  const _SubmissionCard({
    required this.title,
    required this.subtitle,
    required this.points,
    required this.hasImage,
    required this.onOpenImage,
    required this.onReject,
    required this.onApprove,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);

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
          const _IconTile(icon: Icons.task_alt_rounded),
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
                if (subtitle.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: AppColors.textMuted,
                      fontSize: 12,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    _Pill(
                      icon: Icons.star_rounded,
                      text: '$points',
                      tone: _PillTone.primarySoft,
                    ),
                    if (hasImage)
                      const _Pill(
                        icon: Icons.image_rounded,
                        text: 'Image',
                        tone: _PillTone.neutralSoft,
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _ActionButton(
                        text: 'Reject',
                        icon: Icons.close_rounded,
                        fill: AppColors.sheet,
                        border: AppColors.divider,
                        fg: AppColors.textDark,
                        onTap: onReject,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _ActionButton(
                        text: 'Approve',
                        icon: Icons.check_rounded,
                        fill: AppColors.primary,
                        border: AppColors.primary,
                        fg: AppColors.surface,
                        onTap: onApprove,
                      ),
                    ),
                    if (hasImage) ...[
                      const SizedBox(width: 10),
                      _SmallIconButton(
                        icon: Icons.open_in_new_rounded,
                        onTap: onOpenImage,
                      ),
                    ],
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

/* ------------------------------ EMPTY STATE ------------------------------ */

class _NoPendingState extends StatelessWidget {
  const _NoPendingState();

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
          const _IconTile(icon: Icons.verified_rounded),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'No pending submissions',
                  style: t.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w900,
                    color: AppColors.textDark,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'Everything is up to date.',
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

/* ------------------------------ SMALL BUILDING BLOCKS ------------------------------ */

class _IconTile extends StatelessWidget {
  final IconData icon;

  const _IconTile({required this.icon});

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
      child: Icon(icon, color: AppColors.textMuted, size: 20),
    );
  }
}

class _SmallIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;

  const _SmallIconButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: AppColors.sheet,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.divider),
        ),
        child: Icon(icon, size: 18, color: AppColors.textMuted),
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  final String text;
  final IconData icon;
  final Color fill;
  final Color border;
  final Color fg;
  final VoidCallback onTap;

  const _ActionButton({
    required this.text,
    required this.icon,
    required this.fill,
    required this.border,
    required this.fg,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: fill,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: border),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 18, color: fg),
            const SizedBox(width: 8),
            Text(
              text,
              style: TextStyle(
                fontWeight: FontWeight.w900,
                color: fg,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

enum _PillTone { primarySoft, neutralSoft }

class _Pill extends StatelessWidget {
  final IconData? icon;
  final String text;
  final _PillTone tone;

  const _Pill({
    super.key,
    this.icon,
    required this.text,
    required this.tone,
  });

  @override
  Widget build(BuildContext context) {
    final bg = switch (tone) {
      _PillTone.primarySoft => AppColors.primary.withOpacity(0.12),
      _PillTone.neutralSoft => AppColors.surface,
    };

    final border = switch (tone) {
      _PillTone.primarySoft => AppColors.primary.withOpacity(0.20),
      _PillTone.neutralSoft => AppColors.divider,
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 16, color: AppColors.textMuted),
            const SizedBox(width: 8),
          ],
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
