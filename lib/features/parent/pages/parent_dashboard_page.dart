import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:finalproject/features/parent/pages/parent_child_tasks_page.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';


import 'package:finalproject/features/parent/pages/parent_child_submissions_page.dart'
as submissions;
import 'package:finalproject/features/parent/pages/parent_child_achievements_page.dart'
as ach;

import '../../../core/constants/colors.dart';
import '../../../core/constants/shadows.dart';
import '../../../core/constants/sizes.dart';
import '../../../providers/session_provider.dart';

class ParentDashboardPage extends StatelessWidget {
  const ParentDashboardPage({super.key});

  Future<void> _logoutAndReset(BuildContext context) async {
    await context.read<SessionProvider>().clearAll();
    await FirebaseAuth.instance.signOut();
    if (!context.mounted) return;
    Navigator.of(context).pushNamedAndRemoveUntil('/', (route) => false);
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;


    if (user == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted) return;
        Navigator.of(context).pushNamedAndRemoveUntil('/', (route) => false);
      });
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final parentUid = user.uid;

    final childrenRef = FirebaseFirestore.instance
        .collection('families')
        .doc(parentUid)
        .collection('children')
        .orderBy('name');

    final submissionsRef = FirebaseFirestore.instance
        .collection('families')
        .doc(parentUid)
        .collection('submissions');

    final t = Theme.of(context);

    final titleStyle = t.textTheme.titleLarge?.copyWith(
      fontWeight: FontWeight.w900,
      color: AppColors.textDark,
      letterSpacing: -0.2,
    );

    final subtitleStyle = t.textTheme.bodySmall?.copyWith(
      color: AppColors.textMuted,
      fontWeight: FontWeight.w800,
      height: 1.2,
    );

    return Scaffold(
      backgroundColor: AppColors.bgTop,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        titleSpacing: AppSizes.side,
        centerTitle: false,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Dashboard', style: titleStyle),
            const SizedBox(height: 2),
            Text('Manage your family tasks', style: subtitleStyle),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Rewards',
            icon: const Icon(Icons.card_giftcard_rounded),
            onPressed: () => Navigator.pushNamed(context, '/parent_rewards'),
          ),
          IconButton(
            tooltip: 'Log out',
            icon: const Icon(Icons.logout_rounded),
            onPressed: () => _logoutAndReset(context),
          ),
          const SizedBox(width: 6),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        tooltip: 'Add child',
        onPressed: () => _showAddChildDialog(context, parentUid),
        child: const Icon(Icons.person_add_alt_1_rounded),
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: childrenRef.snapshots(),
        builder: (context, childSnap) {
          if (childSnap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (childSnap.hasError) {
            return Center(child: Text('Error: ${childSnap.error}'));
          }

          final childrenDocs = childSnap.data?.docs ?? [];
          final childrenCount = childrenDocs.length;

          return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: submissionsRef
                .where('status', isEqualTo: 'submitted')
                .snapshots(),
            builder: (context, subSnap) {
              final pendingApprovals = subSnap.data?.docs.length ?? 0;

              return SafeArea(
                top: false,
                child: Container(
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(30)),
                    boxShadow: [
                      BoxShadow(
                        blurRadius: 18,
                        offset: const Offset(0, -8),
                        color: Colors.black.withOpacity(0.05),
                      ),
                    ],
                  ),
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(
                        AppSizes.side, 14, AppSizes.side, 90),
                    children: [
                      _Card(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const _IconTile(icon: Icons.auto_awesome_rounded),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Today overview',
                                    style: t.textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w900,
                                      color: AppColors.textDark,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Quick snapshot for your family',
                                    style: t.textTheme.bodySmall?.copyWith(
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.textMuted,
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: _StatChip(
                                          title: 'Children',
                                          value: '$childrenCount',
                                          badgeColor:
                                          AppColors.primary.withOpacity(0.10),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: _StatChip(
                                          title: 'Pending',
                                          value: '$pendingApprovals',
                                          badgeColor:
                                          AppColors.accent.withOpacity(0.18),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      const _SectionHeader(
                        title: 'Children',
                        hint: 'Open a child to manage tasks and progress.',
                      ),
                      const SizedBox(height: 10),
                      if (childrenDocs.isEmpty)
                        const _EmptyState(
                            text: 'No children yet. Tap + to add one.')
                      else
                        Column(
                          children: List.generate(childrenDocs.length, (i) {
                            final d = childrenDocs[i];
                            final data = d.data();
                            final name = (data['name'] ?? 'Child').toString();
                            final points = (data['points'] ?? 0);

                            return Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: _ChildCard(
                                name: name,
                                points: points,
                                onTasks: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => ParentChildTasksPage(
                                        familyId: parentUid,
                                        childId: d.id,
                                        childName: name,
                                      ),
                                    ),
                                  );
                                },


                                onSubmissions: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) =>
                                          submissions.ParentChildSubmissionsPage(
                                            familyId: parentUid,
                                            childId: d.id,
                                            childName: name,
                                          ),
                                    ),
                                  );
                                },


                                onAchievements: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => ach.ChildAchievementsPage(
                                        familyId: parentUid,
                                        childId: d.id,
                                        childName: name,
                                      ),
                                    ),
                                  );
                                },
                              ),
                            );
                          }),
                        ),
                      const SizedBox(height: 8),
                      _Card(
                        child: Row(
                          children: [
                            const _SmallIconButton(
                                icon: Icons.inbox_rounded, onTap: null),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                'Tip: Approve submissions from each child page.',
                                style: t.textTheme.bodySmall?.copyWith(
                                  color: AppColors.textMuted,
                                  fontWeight: FontWeight.w800,
                                  height: 1.25,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  void _showAddChildDialog(BuildContext context, String parentUid) {
    final nameController = TextEditingController();
    final pinController = TextEditingController();

    showDialog(
      context: context,
      builder: (_) {
        final t = Theme.of(context);
        return Dialog(
          backgroundColor: AppColors.surface,
          shape:
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Add child',
                  style: t.textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: nameController,
                  decoration: const InputDecoration(labelText: 'Child name'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: pinController,
                  keyboardType: TextInputType.number,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'Child PIN'),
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
                            side: BorderSide(color: AppColors.divider),
                          ),
                        ),
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Cancel',
                            style: TextStyle(fontWeight: FontWeight.w900)),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        onPressed: () async {
                          final name = nameController.text.trim();
                          final pin = pinController.text.trim();

                          if (name.isEmpty || pin.isEmpty) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                  content: Text('Please enter name and PIN')),
                            );
                            return;
                          }

                          await FirebaseFirestore.instance
                              .collection('families')
                              .doc(parentUid)
                              .collection('children')
                              .add({
                            'name': name,
                            'pin': pin,
                            'points': 0,
                            'createdAt': FieldValue.serverTimestamp(),
                          });

                          if (context.mounted) Navigator.pop(context);
                        },
                        child: const Text('Add',
                            style: TextStyle(fontWeight: FontWeight.w900)),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}



class _Card extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;

  const _Card({
    required this.child,
    this.padding = const EdgeInsets.all(14),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.divider),
        boxShadow: AppShadows.card,
      ),
      child: child,
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final String hint;

  const _SectionHeader({required this.title, required this.hint});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: t.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w900,
            color: AppColors.textDark,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          hint,
          style: t.textTheme.bodySmall?.copyWith(
            color: AppColors.textMuted,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}

class _EmptyState extends StatelessWidget {
  final String text;
  const _EmptyState({required this.text});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return _Card(
      child: Row(
        children: [
          const _IconTile(icon: Icons.info_outline_rounded),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: t.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w800,
                color: AppColors.textDark,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _IconTile extends StatelessWidget {
  final IconData icon;
  const _IconTile({required this.icon});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 46,
      height: 46,
      decoration: BoxDecoration(
        color: AppColors.primary.withOpacity(0.08),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.primary.withOpacity(0.14)),
      ),
      child: Icon(icon, size: 20, color: AppColors.textMuted),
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
            child: Center(
              child: Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: AppColors.textMuted,
                  borderRadius: BorderRadius.circular(99),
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
        width: 36,
        height: 36,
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

class _ChildCard extends StatelessWidget {
  final String name;
  final dynamic points;
  final VoidCallback onTasks;
  final VoidCallback onSubmissions;
  final VoidCallback onAchievements;

  const _ChildCard({
    required this.name,
    required this.points,
    required this.onTasks,
    required this.onSubmissions,
    required this.onAchievements,
  });

  String get _initial => name.isNotEmpty ? name.characters.first.toUpperCase() : '?';

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.divider),
        boxShadow: AppShadows.card,
      ),
      child: Column(
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: AppColors.accent.withOpacity(0.18),
                child: Text(
                  _initial,
                  style: t.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w900,
                    color: AppColors.textDark,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.textTheme.bodyLarge?.copyWith(
                        fontWeight: FontWeight.w900,
                        color: AppColors.textDark,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(Icons.star_rounded, size: 16, color: AppColors.textMuted),
                        const SizedBox(width: 4),
                        Text(
                          '$points points',
                          style: t.textTheme.bodySmall?.copyWith(
                            color: AppColors.textMuted,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _ActionPill(
                  icon: Icons.checklist_rounded,
                  text: 'Tasks',
                  onTap: onTasks,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _ActionPill(
                  icon: Icons.inbox_rounded,
                  text: 'Submissions',
                  onTap: onSubmissions,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _ActionPill(
                  icon: Icons.emoji_events_rounded,
                  text: 'Achievements',
                  onTap: onAchievements,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ActionPill extends StatelessWidget {
  final IconData icon;
  final String text;
  final VoidCallback onTap;

  const _ActionPill({
    required this.icon,
    required this.text,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.sheet,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.divider),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 16, color: AppColors.textMuted),
            const SizedBox(width: 6),
            Text(
              text,
              style: const TextStyle(
                fontWeight: FontWeight.w900,
                fontSize: 12,
                color: AppColors.textDark,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
