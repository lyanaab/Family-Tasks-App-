import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../../core/constants/colors.dart';

class ParentRewardsPage extends StatelessWidget {
  const ParentRewardsPage({super.key});

  CollectionReference<Map<String, dynamic>> _rewardsRef(String familyId) {
    return FirebaseFirestore.instance
        .collection('families')
        .doc(familyId)
        .collection('rewards');
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final familyId = FirebaseAuth.instance.currentUser?.uid;

    if (familyId == null) {
      return const Scaffold(body: Center(child: Text('Not logged in')));
    }

    final rewardsRef = _rewardsRef(familyId).orderBy('minPoints');

    final canPop = Navigator.of(context).canPop();

    return Scaffold(
      backgroundColor: AppColors.bgTop,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        titleSpacing: 16,
        automaticallyImplyLeading: false,
        leading: canPop ? const BackButton() : null,
        title: Text(
          'Rewards',
          style: t.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w900,
            letterSpacing: -0.3,
            color: AppColors.textDark,
          ),
        ),
        actions: const [SizedBox(width: 6)],
      ),


      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        elevation: 2,
        onPressed: () => _openRewardSheet(context, familyId: familyId),
        icon: const Icon(Icons.add_rounded),
        label: const Text(
          'Add reward',
          style: TextStyle(fontWeight: FontWeight.w900),
        ),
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
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                  child: _RewardsOverviewCard(familyId: familyId),
                ),
              ),


              StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: rewardsRef.snapshots(),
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
                    return const SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.all(18),
                        child: Text('Error: Something went wrong'),
                      ),
                    );
                  }

                  final docs = snap.data?.docs ?? [];
                  if (docs.isEmpty) {
                    return const SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(16, 6, 16, 140),
                        child: _EmptyCardRewards(),
                      ),
                    );
                  }

                  return SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 140),
                    sliver: SliverList.separated(
                      itemCount: docs.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 12),
                      itemBuilder: (context, i) {
                        final doc = docs[i];
                        final d = doc.data();

                        final title = (d['title'] ?? 'Reward').toString();
                        final minPoints = (d['minPoints'] ?? 0);
                        final desc = (d['description'] ?? '').toString();
                        final isActive = (d['isActive'] ?? true) == true;

                        return _RewardCard(
                          title: title,
                          minPoints: minPoints,
                          description: desc,
                          isActive: isActive,
                          onToggle: (v) => doc.reference.update({'isActive': v}),
                          onEdit: () => _openRewardSheet(
                            context,
                            familyId: familyId,
                            docId: doc.id,
                            initialTitle: title,
                            initialDesc: desc,
                            initialMinPoints: '$minPoints',
                          ),
                          onDelete: () => _confirmDelete(
                            context,
                            title: title,
                            onYes: () => doc.reference.delete(),
                          ),
                        );
                      },
                    ),
                  );
                },
              ),

              const SliverToBoxAdapter(child: SizedBox(height: 110)),
            ],
          ),
        ),
      ),
    );
  }



  static Future<void> _openRewardSheet(
      BuildContext context, {
        required String familyId,
        String? docId,
        String initialTitle = '',
        String initialDesc = '',
        String initialMinPoints = '50',
      }) async {
    final titleC = TextEditingController(text: initialTitle);
    final descC = TextEditingController(text: initialDesc);
    final minPointsC = TextEditingController(text: initialMinPoints);

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) {
        final bottomPad = MediaQuery.of(context).viewInsets.bottom;

        Future<void> submit() async {
          final title = titleC.text.trim();
          final desc = descC.text.trim();
          final minPoints = int.tryParse(minPointsC.text.trim());

          if (title.isEmpty || minPoints == null || minPoints < 0) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Enter valid title & min points')),
            );
            return;
          }

          final col = FirebaseFirestore.instance
              .collection('families')
              .doc(familyId)
              .collection('rewards');

          if (docId == null) {
            await col.add({
              'title': title,
              'description': desc.isEmpty ? null : desc,
              'minPoints': minPoints,
              'isActive': true,
              'createdAt': FieldValue.serverTimestamp(),
            });
          } else {
            await col.doc(docId).update({
              'title': title,
              'description': desc.isEmpty ? null : desc,
              'minPoints': minPoints,
            });
          }

          if (!context.mounted) return;
          Navigator.pop(context);
        }

        return Container(
          padding: EdgeInsets.fromLTRB(16, 10, 16, 16 + bottomPad),
          decoration: const BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 44,
                height: 5,
                decoration: BoxDecoration(
                  color: AppColors.handle,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  const _IconTile(icon: Icons.card_giftcard_rounded),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      docId == null ? 'New reward' : 'Edit reward',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        color: AppColors.textDark,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded,
                        color: AppColors.textMuted),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              _NiceField(
                controller: titleC,
                label: 'Title',
                hint: 'Example: Ice cream',
                icon: Icons.title_rounded,
              ),
              const SizedBox(height: 10),
              _NiceField(
                controller: descC,
                label: 'Description',
                hint: 'Optional',
                icon: Icons.notes_rounded,
              ),
              const SizedBox(height: 10),
              _NiceField(
                controller: minPointsC,
                label: 'Min points',
                hint: '50',
                icon: Icons.star_rounded,
                keyboardType: TextInputType.number,
              ),

              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: TextButton(
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.textDark,
                        backgroundColor: AppColors.sheet,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                          side: const BorderSide(color: AppColors.divider),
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
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18)),
                      ),
                      onPressed: submit,
                      child: Text(
                        docId == null ? 'Add' : 'Save',
                        style: const TextStyle(fontWeight: FontWeight.w900),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  static Future<void> _confirmDelete(
      BuildContext context, {
        required String title,
        required Future<void> Function() onYes,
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
              const Text(
                'Delete reward?',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                  color: AppColors.textDark,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'This will permanently delete “$title”.',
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
                      child: const Text('Cancel',
                          style: TextStyle(fontWeight: FontWeight.w900)),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.danger,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16)),
                      ),
                      onPressed: () => Navigator.pop(context, true),
                      child: const Text('Delete',
                          style: TextStyle(fontWeight: FontWeight.w900)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );

    if (ok == true) {
      await onYes();
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Deleted')));
      }
    }
  }
}



class _RewardsOverviewCard extends StatelessWidget {
  final String familyId;
  const _RewardsOverviewCard({required this.familyId});

  CollectionReference<Map<String, dynamic>> get _ref =>
      FirebaseFirestore.instance.collection('families').doc(familyId).collection('rewards');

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
              const _IconTile(icon: Icons.card_giftcard_rounded),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Rewards overview',
                      style: t.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w900,
                        color: AppColors.textDark,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Quick snapshot of milestones',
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
          Row(
            children: [
              Expanded(
                child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                  stream: _ref.where('isActive', isEqualTo: true).snapshots(),
                  builder: (context, snap) {
                    final v = snap.data?.docs.length ?? 0;
                    return _StatChip(
                      title: 'Active',
                      value: '$v',
                      badgeColor: AppColors.primary.withOpacity(0.12),
                    );
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                  stream: _ref.snapshots(),
                  builder: (context, snap) {
                    final v = snap.data?.docs.length ?? 0;
                    return _StatChip(
                      title: 'Total',
                      value: '$v',
                      badgeColor: AppColors.accent.withOpacity(0.18),
                    );
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}



class _RewardCard extends StatelessWidget {
  final String title;
  final dynamic minPoints;
  final String description;
  final bool isActive;

  final ValueChanged<bool> onToggle;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _RewardCard({
    required this.title,
    required this.minPoints,
    required this.description,
    required this.isActive,
    required this.onToggle,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final hasDesc = description.trim().isNotEmpty;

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
          const _IconTile(icon: Icons.emoji_events_rounded),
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
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Unlock at: $minPoints points',
                  style: t.textTheme.bodySmall?.copyWith(
                    color: AppColors.textMuted,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (hasDesc) ...[
                  const SizedBox(height: 6),
                  Text(
                    description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: t.textTheme.bodySmall?.copyWith(
                      color: AppColors.textMuted,
                      fontWeight: FontWeight.w700,
                      height: 1.2,
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                Row(
                  children: [
                    _MiniBtn(icon: Icons.edit_rounded, text: 'Edit', onTap: onEdit),
                    const SizedBox(width: 10),
                    _MiniBtn(icon: Icons.delete_outline_rounded, text: 'Delete', onTap: onDelete),
                    const Spacer(),
                    Switch(
                      value: isActive,
                      activeColor: AppColors.primary,
                      onChanged: onToggle,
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

class _EmptyCardRewards extends StatelessWidget {
  const _EmptyCardRewards();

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
          const _IconTile(icon: Icons.card_giftcard_rounded),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'No rewards yet',
                  style: t.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w900,
                    color: AppColors.textDark,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'Tap “Add reward” to create one',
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



class _MiniBtn extends StatelessWidget {
  final IconData icon;
  final String text;
  final VoidCallback onTap;

  const _MiniBtn({required this.icon, required this.text, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.sheet,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.divider),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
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

class _NiceField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final String hint;
  final IconData icon;
  final TextInputType? keyboardType;

  const _NiceField({
    required this.controller,
    required this.label,
    required this.hint,
    required this.icon,
    this.keyboardType,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      style: const TextStyle(fontWeight: FontWeight.w800),
      decoration: InputDecoration(
        prefixIcon: Icon(icon, size: 20, color: AppColors.textMuted),
        labelText: label,
        hintText: hint,
        filled: true,
        fillColor: AppColors.sheet,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColors.fieldBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColors.fieldBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: AppColors.primary.withOpacity(0.55)),
        ),
      ),
    );
  }
}
