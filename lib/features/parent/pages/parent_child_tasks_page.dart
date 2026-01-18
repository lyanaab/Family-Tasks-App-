import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:finalproject/features/parent/pages/parent_child_submissions_page.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as path;

import '../../../core/constants/colors.dart';

enum TaskCategory {
  study('📚 Study', Icons.school_rounded),
  prayer('🕌 Prayer', Icons.mosque_rounded),
  hygiene('🧼 Hygiene', Icons.clean_hands_rounded),
  sports('⚽ Sports', Icons.sports_soccer_rounded),
  art('🎨 Art', Icons.palette_rounded),
  behavior('🌟 Behavior', Icons.star_rounded),
  other('📌 Other', Icons.category_rounded);

  final String label;
  final IconData icon;
  const TaskCategory(this.label, this.icon);
}

enum _TaskFilter { all, assigned, pending, approved }

class ParentChildTasksPage extends StatefulWidget {
  final String familyId;
  final String childId;
  final String childName;

  const ParentChildTasksPage({
    super.key,
    required this.familyId,
    required this.childId,
    required this.childName,
  });

  @override
  State<ParentChildTasksPage> createState() => _ParentChildTasksPageState();
}

class _ParentChildTasksPageState extends State<ParentChildTasksPage> {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final ImagePicker _picker = ImagePicker();

  _TaskFilter _filter = _TaskFilter.all;

  CollectionReference<Map<String, dynamic>> get _tasksRef => _db
      .collection('families')
      .doc(widget.familyId)
      .collection('tasks');

  DocumentReference<Map<String, dynamic>> get _childRef => _db
      .collection('families')
      .doc(widget.familyId)
      .collection('children')
      .doc(widget.childId);


  Stream<QuerySnapshot<Map<String, dynamic>>> _tasksStream() {
    return _tasksRef.where('assignedChildId', isEqualTo: widget.childId).snapshots();
  }

  Future<void> _pickImage(StateSetter setState, ValueSetter<File?> setFile) async {
    final XFile? image = await _picker.pickImage(source: ImageSource.gallery);
    if (image != null) setState(() => setFile(File(image.path)));
  }

  Future<String?> _uploadImageToImgBB(File file) async {
    try {
      final url = Uri.parse('https://api.imgbb.com/1/upload');
      final request = http.MultipartRequest('POST', url);

      const apiKey = 'e09114e383ebe65fbce890355825203b';
      request.fields['key'] = apiKey;

      request.files.add(
        await http.MultipartFile.fromPath(
          'image',
          file.path,
          filename: path.basename(file.path),
        ),
      );

      final response = await request.send();
      final responseData = await response.stream.bytesToString();
      final jsonData = json.decode(responseData);

      if (jsonData['success'] == true) {
        return (jsonData['data']['url']).toString();
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<void> _deleteTask(String taskId) async {
    await _tasksRef.doc(taskId).delete();
  }

  Future<void> _confirmDeleteTask({
    required String taskId,
    required String title,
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
                'Delete task?',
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
                          side: BorderSide(color: AppColors.divider),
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
                        backgroundColor: AppColors.primary,
                        foregroundColor: AppColors.surface,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      onPressed: () => Navigator.pop(context, true),
                      child: const Text(
                        'Delete',
                        style: TextStyle(fontWeight: FontWeight.w900),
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

    if (ok == true) await _deleteTask(taskId);
  }

  void _showImageDialog(String imageUrl) {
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
                child: Image.network(imageUrl, fit: BoxFit.cover),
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
                      side: BorderSide(color: AppColors.divider),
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

  ({String label, Color dot}) _statusUi(String status) {
    switch (status) {
      case 'submitted':
        return (label: 'Pending', dot: AppColors.accent);
      case 'approved':
        return (label: 'Approved', dot: AppColors.primary);
      default:
        return (label: 'Assigned', dot: AppColors.textSoft);
    }
  }

  String _filterLabel(_TaskFilter f) {
    switch (f) {
      case _TaskFilter.all:
        return 'All';
      case _TaskFilter.assigned:
        return 'Assigned';
      case _TaskFilter.pending:
        return 'Pending';
      case _TaskFilter.approved:
        return 'Approved';
    }
  }

  bool _matchesFilter(String status) {
    switch (_filter) {
      case _TaskFilter.assigned:
        return status == 'assigned';
      case _TaskFilter.pending:
        return status == 'submitted';
      case _TaskFilter.approved:
        return status == 'approved';
      case _TaskFilter.all:
        return true;
    }
  }

  int _createdAtMs(Map<String, dynamic> data) {
    final ts = data['createdAt'];
    if (ts is Timestamp) return ts.millisecondsSinceEpoch;
    return 0;
  }


  Future<void> _addTaskBottomSheet() async {
    final titleC = TextEditingController();
    final descC = TextEditingController();
    final pointsC = TextEditingController(text: '10');

    File? selectedImage;
    TaskCategory selectedCategory = TaskCategory.study;
    bool uploading = false;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) {
        return StatefulBuilder(
          builder: (context, setState) {
            final bottomPad = MediaQuery.of(context).viewInsets.bottom;

            Future<void> submit() async {
              final title = titleC.text.trim();
              final desc = descC.text.trim();
              final points = int.tryParse(pointsC.text.trim()) ?? 0;

              if (title.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Please enter a title')),
                );
                return;
              }

              setState(() => uploading = true);

              String? taskImageUrl;
              if (selectedImage != null) {
                taskImageUrl = await _uploadImageToImgBB(selectedImage!);
                if (taskImageUrl == null) {
                  setState(() => uploading = false);
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Image upload failed')),
                  );
                  return;
                }
              }

              await _tasksRef.add({
                'title': title,
                'description': desc,
                'points': points,
                'category': selectedCategory.name,
                'taskImageUrl': taskImageUrl,
                'assignedChildId': widget.childId,
                'status': 'assigned',
                'createdAt': FieldValue.serverTimestamp(),
              });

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
                      const _IconTile(icon: Icons.checklist_rounded, muted: true),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'New task',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w900,
                                color: AppColors.textDark,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              widget.childName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: uploading ? null : () => Navigator.pop(context),
                        icon: const Icon(Icons.close_rounded, color: AppColors.textMuted),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  _SectionCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const _SectionTitle('Category'),
                        const SizedBox(height: 10),
                        _CategoryStrip(
                          value: selectedCategory,
                          onChanged: (v) => setState(() => selectedCategory = v),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  _SectionCard(
                    child: Column(
                      children: [
                        _NiceField(
                          controller: titleC,
                          label: 'Title',
                          hint: 'Example: Math homework',
                          icon: Icons.title_rounded,
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: _NiceField(
                                controller: pointsC,
                                label: 'Points',
                                hint: '10',
                                icon: Icons.star_rounded,
                                keyboardType: TextInputType.number,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _NiceField(
                                controller: descC,
                                label: 'Note',
                                hint: 'Optional',
                                icon: Icons.notes_rounded,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  _SectionCard(
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: AppColors.textDark,
                                  side: BorderSide(color: AppColors.divider),
                                  backgroundColor: AppColors.sheet,
                                  padding: const EdgeInsets.symmetric(vertical: 12),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                ),
                                onPressed: uploading
                                    ? null
                                    : () => _pickImage(setState, (f) => selectedImage = f),
                                icon: const Icon(Icons.image_rounded, color: AppColors.textMuted),
                                label: Text(
                                  selectedImage == null ? 'Attach image' : 'Change image',
                                  style: const TextStyle(fontWeight: FontWeight.w900),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            if (selectedImage != null)
                              IconButton(
                                tooltip: 'Remove',
                                onPressed: uploading ? null : () => setState(() => selectedImage = null),
                                icon: const Icon(Icons.delete_outline_rounded),
                                color: AppColors.textMuted,
                              ),
                          ],
                        ),
                        if (selectedImage != null) ...[
                          const SizedBox(height: 10),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(18),
                            child: Container(
                              height: 150,
                              width: double.infinity,
                              decoration: BoxDecoration(
                                border: Border.all(color: AppColors.divider),
                                borderRadius: BorderRadius.circular(18),
                              ),
                              child: Image.file(selectedImage!, fit: BoxFit.cover),
                            ),
                          ),
                        ],
                        if (uploading) ...[
                          const SizedBox(height: 10),
                          const LinearProgressIndicator(minHeight: 3),
                        ],
                      ],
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
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(18),
                              side: BorderSide(color: AppColors.divider),
                            ),
                          ),
                          onPressed: uploading ? null : () => Navigator.pop(context),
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
                            backgroundColor: AppColors.primary,
                            foregroundColor: AppColors.surface,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(18),
                            ),
                          ),
                          onPressed: uploading ? null : submit,
                          child: const Text(
                            'Add',
                            style: TextStyle(fontWeight: FontWeight.w900),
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
      },
    );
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
          'Tasks',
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
        foregroundColor: AppColors.surface,
        elevation: 2,
        onPressed: _addTaskBottomSheet,
        icon: const Icon(Icons.add_rounded),
        label: const Text(
          'Add task',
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
          child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: _tasksStream(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                return const Center(child: Text('Error: Something went wrong'));
              }

              final allDocs = snapshot.data?.docs ?? [];


              final pendingCount = allDocs.where((d) => (d.data()['status'] ?? '') == 'submitted').length;
              final totalCount = allDocs.length;


              var docs = allDocs.where((d) {
                final status = (d.data()['status'] ?? 'assigned').toString();
                return _matchesFilter(status);
              }).toList();


              docs.sort((a, b) => _createdAtMs(b.data()).compareTo(_createdAtMs(a.data())));

              return CustomScrollView(
                slivers: [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                      child: _TopSummaryCard(
                        childRef: _childRef,
                        childName: widget.childName,
                        totalTasks: totalCount,
                        pendingTasks: pendingCount,
                        onOpenSubmissions: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => ParentChildSubmissionsPage(
                                familyId: widget.familyId,
                                childId: widget.childId,
                                childName: widget.childName,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                      child: _SegmentFilters(
                        value: _filter,
                        onChanged: (v) => setState(() => _filter = v),
                        labelOf: _filterLabel,
                      ),
                    ),
                  ),

                  if (docs.isEmpty)
                    const SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(16, 10, 16, 24),
                        child: _EmptyState(),
                      ),
                    )
                  else
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
                      sliver: SliverList.separated(
                        itemCount: docs.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 12),
                        itemBuilder: (context, i) {
                          final d = docs[i];
                          final data = d.data();

                          final title = (data['title'] ?? 'Untitled').toString();
                          final points = (data['points'] ?? 0);
                          final status = (data['status'] ?? 'assigned').toString();

                          final categoryName = (data['category'] ?? 'other').toString();
                          final category = TaskCategory.values.firstWhere(
                                (c) => c.name == categoryName,
                            orElse: () => TaskCategory.other,
                          );

                          final taskImageUrl = data['taskImageUrl'];
                          final hasTaskImage = taskImageUrl is String && taskImageUrl.isNotEmpty;

                          final st = _statusUi(status);

                          return _TaskCardClean(
                            title: title,
                            points: points,
                            category: category,
                            statusText: st.label,
                            statusDot: st.dot,
                            hasImage: hasTaskImage,
                            onOpenImage: hasTaskImage ? () => _showImageDialog(taskImageUrl) : null,
                            onDelete: () => _confirmDeleteTask(taskId: d.id, title: title),
                          );
                        },
                      ),
                    ),

                  const SliverToBoxAdapter(child: SizedBox(height: 110)),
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
  final DocumentReference<Map<String, dynamic>> childRef;
  final String childName;

  final int totalTasks;
  final int pendingTasks;

  final VoidCallback onOpenSubmissions;

  const _TopSummaryCard({
    required this.childRef,
    required this.childName,
    required this.totalTasks,
    required this.pendingTasks,
    required this.onOpenSubmissions,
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
              const _IconTile(icon: Icons.auto_awesome_rounded, muted: true),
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
              _SmallIconButton(
                icon: Icons.inbox_rounded,
                onTap: onOpenSubmissions,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                  future: childRef.get(),
                  builder: (context, snap) {
                    final points = (snap.data?.data()?['points'] ?? 0);
                    return _StatChip(
                      title: 'Points',
                      value: '$points',
                      badgeColor: AppColors.primary.withOpacity(0.12),
                    );
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _StatChip(
                  title: 'Pending',
                  value: '$pendingTasks',
                  badgeColor: AppColors.accent.withOpacity(0.18),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _StatChip(
                  title: 'Tasks',
                  value: '$totalTasks',
                  badgeColor: AppColors.primary.withOpacity(0.08),
                ),
              ),
            ],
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



class _SegmentFilters extends StatelessWidget {
  final _TaskFilter value;
  final ValueChanged<_TaskFilter> onChanged;
  final String Function(_TaskFilter) labelOf;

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
        children: _TaskFilter.values.map((f) {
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



class _TaskCardClean extends StatelessWidget {
  final String title;
  final dynamic points;
  final TaskCategory category;

  final String statusText;
  final Color statusDot;

  final bool hasImage;
  final VoidCallback? onOpenImage;
  final VoidCallback onDelete;

  const _TaskCardClean({
    required this.title,
    required this.points,
    required this.category,
    required this.statusText,
    required this.statusDot,
    required this.hasImage,
    required this.onOpenImage,
    required this.onDelete,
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
          _IconTile(icon: category.icon, solid: true, muted: true),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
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
                    ),
                    const SizedBox(width: 10),
                    Column(
                      children: [
                        if (hasImage)
                          _SmallIconButton(
                            icon: Icons.image_rounded,
                            onTap: onOpenImage,
                          ),
                        if (hasImage) const SizedBox(height: 8),
                        _SmallIconButton(
                          icon: Icons.delete_outline_rounded,
                          onTap: onDelete,
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                _StatusBadge(text: statusText, dot: statusDot),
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
                    _Pill(
                      icon: null,
                      text: category.label,
                      tone: _PillTone.neutralSoft,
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

  const _StatusBadge({
    required this.text,
    required this.dot,
  });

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
          Container(width: 8, height: 8, decoration: BoxDecoration(color: dot, shape: BoxShape.circle)),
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
          const _IconTile(icon: Icons.auto_awesome_rounded, muted: true),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'No tasks yet',
                  style: t.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w900,
                    color: AppColors.textDark,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'Tap “Add task” to create one',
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

class _IconTile extends StatelessWidget {
  final IconData icon;
  final bool solid;
  final bool muted;

  const _IconTile({
    required this.icon,
    this.solid = false,
    this.muted = false,
  });

  @override
  Widget build(BuildContext context) {
    final iconColor = muted ? AppColors.textMuted : AppColors.textDark;

    return Container(
      width: 46,
      height: 46,
      decoration: BoxDecoration(
        color: solid ? AppColors.sheet : AppColors.primary.withOpacity(0.08),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: solid ? AppColors.divider : AppColors.primary.withOpacity(0.16),
        ),
      ),
      child: Icon(icon, color: iconColor, size: 20),
    );
  }
}

class _SectionCard extends StatelessWidget {
  final Widget child;
  const _SectionCard({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.divider),
      ),
      child: child,
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String text;
  const _SectionTitle(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontWeight: FontWeight.w900,
        color: AppColors.textDark,
        fontSize: 12,
      ),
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
          borderSide: BorderSide(color: AppColors.fieldBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: AppColors.fieldBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: AppColors.primary.withOpacity(0.55)),
        ),
      ),
    );
  }
}

class _CategoryStrip extends StatelessWidget {
  final TaskCategory value;
  final ValueChanged<TaskCategory> onChanged;

  const _CategoryStrip({
    required this.value,
    required this.onChanged,
  });

  String _emojiOnly(String label) {
    final parts = label.trim().split(' ');
    return parts.isNotEmpty ? parts.first : label;
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 46,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: TaskCategory.values.length,
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder: (_, i) {
          final c = TaskCategory.values[i];
          final selected = c == value;

          final bg = selected ? AppColors.sheet : AppColors.surface;
          final border = selected ? AppColors.primary : AppColors.divider;

          return InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => onChanged(c),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: border),
              ),
              child: Row(
                children: [
                  Text(
                    _emojiOnly(c.label),
                    style: const TextStyle(fontSize: 18, height: 1),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    c.label.replaceFirst(_emojiOnly(c.label), '').trim(),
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
        },
      ),
    );
  }
}

enum _PillTone { primarySoft, neutralSoft }

class _Pill extends StatelessWidget {
  final IconData? icon;
  final Color? dot;
  final String text;
  final _PillTone tone;

  const _Pill({
    super.key,
    this.icon,
    this.dot,
    required this.text,
    required this.tone,
  });

  @override
  Widget build(BuildContext context) {
    final bg = switch (tone) {
      _PillTone.primarySoft => AppColors.primary.withOpacity(0.10),
      _PillTone.neutralSoft => AppColors.surface,
    };

    final border = switch (tone) {
      _PillTone.primarySoft => AppColors.primary.withOpacity(0.18),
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
          if (dot != null) ...[
            Container(width: 8, height: 8, decoration: BoxDecoration(color: dot, shape: BoxShape.circle)),
            const SizedBox(width: 8),
          ],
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
