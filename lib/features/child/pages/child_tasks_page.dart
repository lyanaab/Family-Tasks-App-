import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as path;
import 'package:provider/provider.dart';
import 'package:lottie/lottie.dart';

import '../../../providers/session_provider.dart';
import '../../../core/constants/colors.dart';

enum TaskCategory {
  study('Study', Icons.school_rounded, '📚'),
  prayer('Prayer', Icons.mosque_rounded, '🕌'),
  hygiene('Hygiene', Icons.clean_hands_rounded, '🧼'),
  sports('Sports', Icons.sports_soccer_rounded, '⚽'),
  art('Art', Icons.palette_rounded, '🎨'),
  behavior('Behavior', Icons.star_rounded, '🌟'),
  other('Other', Icons.category_rounded, '📌');

  final String label;
  final IconData icon;
  final String emoji;
  const TaskCategory(this.label, this.icon, this.emoji);
}

enum _TaskTab { todo, waiting, approved, all }

class ChildTasksPage extends StatefulWidget {
  const ChildTasksPage({super.key});

  @override
  State<ChildTasksPage> createState() => _ChildTasksPageState();
}

class _ChildTasksPageState extends State<ChildTasksPage> {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final ImagePicker _picker = ImagePicker();

  bool _uploading = false;
  String? _uploadingTaskId;

  _TaskTab _tab = _TaskTab.todo;
  String? _expandedTaskId;

  String get _familyId => FirebaseAuth.instance.currentUser!.uid;
  String? get _childId => context.read<SessionProvider>().lastChildId;

  CollectionReference<Map<String, dynamic>> get _tasksRef => _db
      .collection('families')
      .doc(_familyId)
      .collection('tasks');

  CollectionReference<Map<String, dynamic>> get _submissionsRef => _db
      .collection('families')
      .doc(_familyId)
      .collection('submissions');

  static const String _imgbbApiKey = 'e09114e383ebe65fbce890355825203b';

  Future<String?> _uploadImageToImgBB(File file) async {
    try {
      if (_imgbbApiKey.trim().isEmpty) {
        debugPrint('ImgBB key is empty');
        return null;
      }

      final url = Uri.parse('https://api.imgbb.com/1/upload');
      final request = http.MultipartRequest('POST', url);

      request.fields['key'] = _imgbbApiKey;

      request.files.add(await http.MultipartFile.fromPath(
        'image',
        file.path,
        filename: path.basename(file.path),
      ));

      final response = await request.send();
      final body = await response.stream.bytesToString();

      debugPrint('ImgBB status: ${response.statusCode}');
      debugPrint('ImgBB body: $body');

      final jsonData = json.decode(body);

      if (jsonData['success'] == true) {
        return (jsonData['data']['url']).toString();
      }

      return null;
    } catch (e) {
      debugPrint('ImgBB exception: $e');
      return null;
    }
  }

  void _showImageDialog(String imageUrl) {
    showDialog(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(18),
        child: Stack(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: Image.network(
                imageUrl,
                fit: BoxFit.cover,
                width: double.infinity,
              ),
            ),
            Positioned(
              top: 10,
              right: 10,
              child: InkWell(
                borderRadius: BorderRadius.circular(999),
                onTap: () => Navigator.pop(context),
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.45),
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white.withOpacity(0.2)),
                  ),
                  child: const Icon(Icons.close_rounded,
                      color: Colors.white, size: 18),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<ImageSource?> _askPhotoSource() async {
    return showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: AppColors.divider),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Show your proof 📸',
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  color: AppColors.textDark,
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _BigPickButton(
                      icon: Icons.photo_library_rounded,
                      title: 'Gallery',
                      subtitle: 'Pick a photo',
                      onTap: () => Navigator.pop(context, ImageSource.gallery),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _BigPickButton(
                      icon: Icons.photo_camera_rounded,
                      title: 'Camera',
                      subtitle: 'Take a photo',
                      onTap: () => Navigator.pop(context, ImageSource.camera),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              const Padding(
                padding: EdgeInsets.only(top: 6),
                child: Text(
                  'Tip: Use a clear photo so your parent approves faster ✅',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: AppColors.textMuted,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<bool?> _askSubmitWithPhoto() async {
    return showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: AppColors.divider),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Submit mission ✅',
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  color: AppColors.textDark,
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _BigPickButton(
                      icon: Icons.photo_camera_rounded,
                      title: 'With photo',
                      subtitle: 'Take or pick',
                      onTap: () => Navigator.pop(context, true),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _BigPickButton(
                      icon: Icons.check_circle_rounded,
                      title: 'Without',
                      subtitle: 'No photo',
                      onTap: () => Navigator.pop(context, false),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              const Text(
                'You can submit either way.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: AppColors.textMuted,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _celebrateDialog(int stars) async {
    if (!mounted) return;

    await showDialog<void>(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.sheet,
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: AppColors.divider),
            boxShadow: [
              BoxShadow(
                blurRadius: 18,
                offset: const Offset(0, 12),
                color: Colors.black.withOpacity(0.08),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('🎉', style: TextStyle(fontSize: 38)),
              const SizedBox(height: 8),
              const Text(
                'Awesome!',
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  color: AppColors.textDark,
                  fontSize: 20,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '+$stars stars are waiting ⭐\nYour parent will approve it!',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  color: AppColors.textMuted,
                  height: 1.2,
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(context),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: AppColors.surface,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                  ),
                  child: const Text(
                    'YAY!',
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

  Future<void> _submitTaskProofOptional({
    required String taskId,
    required int stars,
  }) async {
    final childId = _childId;
    if (childId == null) return;

    final withPhoto = await _askSubmitWithPhoto();
    if (withPhoto == null) return;

    File? proofFile;

    if (withPhoto == true) {
      final source = await _askPhotoSource();
      if (source == null) return;

      final xfile = await _picker.pickImage(source: source, imageQuality: 85);
      if (xfile == null) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No photo selected.')),
        );
        return;
      }
      proofFile = File(xfile.path);
    }

    setState(() {
      _uploading = true;
      _uploadingTaskId = taskId;
    });

    try {
      String? proofUrl;

      if (proofFile != null) {
        final url = await _uploadImageToImgBB(proofFile);
        if (url == null) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Photo upload failed. Try again.')),
          );
          return;
        }
        proofUrl = url;
      }

      final now = Timestamp.now();

      await _db.runTransaction((tx) async {
        final taskRef = _tasksRef.doc(taskId);
        final taskSnap = await tx.get(taskRef);
        if (!taskSnap.exists) return;

        final task = taskSnap.data() as Map<String, dynamic>;
        final status = (task['status'] ?? 'assigned').toString();
        if (status != 'assigned') return;

        final submissionRef = _submissionsRef.doc();

        tx.set(submissionRef, {
          'taskId': taskId,
          'childId': childId,
          'imageUrl': proofUrl,
          'status': 'submitted',
          'submittedAt': now,
          'reviewedAt': null,
        });

        tx.update(taskRef, {
          'status': 'submitted',
          'submittedAt': now,
        });
      });

      if (!mounted) return;

      await _celebrateDialog(stars);
      if (!mounted) return;

      setState(() {
        _tab = _TaskTab.waiting;
        _expandedTaskId = null;
      });
    } finally {
      if (mounted) {
        setState(() {
          _uploading = false;
          _uploadingTaskId = null;
        });
      }
    }
  }

  void _toggleExpand(String id) {
    setState(() => _expandedTaskId = (_expandedTaskId == id) ? null : id);
  }

  void _openExpand(String id) {
    setState(() => _expandedTaskId = id);
  }

  @override
  Widget build(BuildContext context) {
    final childId = context.watch<SessionProvider>().lastChildId;
    final familyId = FirebaseAuth.instance.currentUser?.uid;

    if (familyId == null) {
      return const Scaffold(body: Center(child: Text('Not logged in')));
    }

    if (childId == null || childId.isEmpty) {
      return Scaffold(
        backgroundColor: AppColors.bgTop,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          surfaceTintColor: Colors.transparent,
          title: const Text('Missions'),
          centerTitle: true,
        ),
        body: const Center(child: Text('Pick a player first')),
      );
    }

    final tasksQuery = _tasksRef.where('assignedChildId', isEqualTo: childId);

    return Scaffold(
      backgroundColor: AppColors.bgTop,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        title: const Text(
          'Missions',
          style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: -0.2),
        ),
        centerTitle: true,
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

              final todo = docs
                  .where((d) => (d.data()['status'] ?? 'assigned') == 'assigned')
                  .toList();
              final waiting = docs
                  .where((d) => (d.data()['status'] ?? '') == 'submitted')
                  .toList();
              final approved = docs
                  .where((d) => (d.data()['status'] ?? '') == 'approved')
                  .toList();

              final total = docs.length;
              final xp =
              total == 0 ? 0.0 : (approved.length / total).clamp(0.0, 1.0);
              final xpPct = (xp * 100).round();

              List<QueryDocumentSnapshot<Map<String, dynamic>>> visible;
              switch (_tab) {
                case _TaskTab.todo:
                  visible = todo;
                  break;
                case _TaskTab.waiting:
                  visible = waiting;
                  break;
                case _TaskTab.approved:
                  visible = approved;
                  break;
                case _TaskTab.all:
                  visible = docs;
                  break;
              }

              final bubble = todo.isEmpty
                  ? (waiting.isNotEmpty
                  ? "Nice! Missions are being checked 🙂"
                  : "All done! You're a star ⭐")
                  : "Pick a mission 🧩\nThen submit proof (photo or not) ✅";

              return ScrollConfiguration(
                behavior: const _NoGlowScroll(),
                child: CustomScrollView(
                  physics: const BouncingScrollPhysics(),
                  slivers: [
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                        child: _MissionHudCard(
                          bubbleText: bubble,
                          todoCount: todo.length,
                          waitingCount: waiting.length,
                          approvedCount: approved.length,
                          xp: xp,
                          xpPct: xpPct,
                        ),
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                        child: _FullXpCard(
                          xp: xp,
                          xpPct: xpPct,
                        ),
                      ),
                    ),


                    SliverToBoxAdapter(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 220),
                        child: visible.isEmpty
                            ? Padding(
                          key: ValueKey('empty_${_tab.name}'),
                          padding:
                          const EdgeInsets.fromLTRB(16, 6, 16, 0),
                          child: _EmptyForTab(tab: _tab),
                        )
                            : Padding(
                          key: ValueKey('list_${_tab.name}'),
                          padding:
                          const EdgeInsets.fromLTRB(16, 0, 16, 16),
                          child: Column(
                            children: List.generate(visible.length, (i) {
                              final d = visible[i];
                              final data = d.data();

                              final title = (data['title'] ??
                                  'Untitled mission')
                                  .toString();
                              final points = data['points'];
                              final stars =
                              (points is num) ? points.toInt() : 0;

                              final status =
                              (data['status'] ?? 'assigned')
                                  .toString();

                              final categoryName =
                              (data['category'] ?? 'other')
                                  .toString();
                              final category =
                              TaskCategory.values.firstWhere(
                                    (c) => c.name == categoryName,
                                orElse: () => TaskCategory.other,
                              );

                              final taskImageUrl = data['taskImageUrl'];
                              final hasClue = taskImageUrl is String &&
                                  taskImageUrl.trim().isNotEmpty;

                              final isThisUploading =
                                  _uploading && _uploadingTaskId == d.id;
                              final disableThis =
                                  _uploading && !isThisUploading;

                              final expanded = _expandedTaskId == d.id;

                              return Padding(
                                padding: EdgeInsets.only(
                                  bottom:
                                  i == visible.length - 1 ? 0 : 12,
                                ),
                                child: _MissionCardInteractive(
                                  id: d.id,
                                  title: title,
                                  category: category,
                                  stars: stars,
                                  status: status,
                                  hasClue: hasClue,
                                  onClue: hasClue
                                      ? () => _showImageDialog(taskImageUrl)
                                      : null,
                                  expanded: expanded,
                                  onToggle: () => _toggleExpand(d.id),
                                  onPlay: status == 'assigned'
                                      ? () => _openExpand(d.id)
                                      : null,
                                  disabled: disableThis,
                                  uploading: isThisUploading,
                                  onSubmit: status == 'assigned'
                                      ? () => _submitTaskProofOptional(
                                    taskId: d.id,
                                    stars: stars,
                                  )
                                      : null,
                                ),
                              );
                            }),
                          ),
                        ),
                      ),
                    ),

                    const SliverToBoxAdapter(child: SizedBox(height: 90)),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/* ------------------------------ SCROLL ------------------------------ */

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


class _MissionHudCard extends StatelessWidget {
  final String bubbleText;
  final int todoCount;
  final int waitingCount;
  final int approvedCount;
  final double xp;
  final int xpPct;

  const _MissionHudCard({
    required this.bubbleText,
    required this.todoCount,
    required this.waitingCount,
    required this.approvedCount,
    required this.xp,
    required this.xpPct,
  });

  String _badgeText() {
    if (xpPct <= 0) return 'WARM UP';
    if (xpPct < 60) return 'LEVELING UP';
    return 'SUPER MODE';
  }

  @override
  Widget build(BuildContext context) {
    final badge = _badgeText();

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: LinearGradient(
          colors: [
            AppColors.primary.withOpacity(0.10),
            AppColors.accent.withOpacity(0.07),
            const Color(0xFFFFF2E6).withOpacity(0.95),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(color: AppColors.divider),
        boxShadow: [
          BoxShadow(
            blurRadius: 16,
            offset: const Offset(0, 10),
            color: Colors.black.withOpacity(0.04),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
              top: 6,
              left: 10,
              child: _Sparkle(color: AppColors.accent.withOpacity(0.55))),
          Positioned(
              top: 28,
              right: 18,
              child: _Sparkle(color: AppColors.primary.withOpacity(0.45))),
          Positioned(
              bottom: 18,
              left: 140,
              child: _Sparkle(color: AppColors.accent.withOpacity(0.35))),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Mission Board',
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        color: AppColors.textDark,
                        fontSize: 18,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(height: 8),
                    _SpeechBubble(text: bubbleText),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        _StatPill(
                          icon: Icons.playlist_add_check_rounded,
                          label: 'To Do',
                          value: '$todoCount',
                          tint: AppColors.primary,
                        ),
                        _StatPill(
                          icon: Icons.hourglass_bottom_rounded,
                          label: 'Wait',
                          value: '$waitingCount',
                          tint: const Color(0xFFFFB74D),
                        ),
                        _StatPill(
                          icon: Icons.verified_rounded,
                          label: 'Win',
                          value: '$approvedCount',
                          tint: const Color(0xFF4CAF50),
                        ),
                        _BadgePill(text: badge),
                      ],
                    ),
                    const SizedBox(height: 12),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              SizedBox(
                width: 108,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: AppColors.sheet,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: AppColors.divider),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('🦁', style: TextStyle(fontSize: 14)),
                          SizedBox(width: 6),
                          Text(
                            "TODAY",
                            style: TextStyle(
                              fontWeight: FontWeight.w900,
                              color: AppColors.textDark,
                              fontSize: 11,
                              letterSpacing: 0.2,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 6),
                    _FloatingTiger(
                      child: Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: RadialGradient(
                            colors: [
                              AppColors.primary.withOpacity(0.18),
                              Colors.transparent,
                            ],
                          ),
                        ),
                        child: Transform.translate(
                          offset: const Offset(4, 2),
                          child: Transform.scale(
                            scale: 1.08,
                            child: Lottie.asset(
                              'assets/animations/CuteTiger.json',
                              repeat: true,
                              fit: BoxFit.contain,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Sparkle extends StatelessWidget {
  final Color color;
  const _Sparkle({required this.color});
  @override
  Widget build(BuildContext context) =>
      Icon(Icons.auto_awesome, size: 18, color: color);
}

class _SpeechBubble extends StatelessWidget {
  final String text;
  const _SpeechBubble({required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: BoxDecoration(
        color: AppColors.sheet,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.divider),
      ),
      child: Text(
        text,
        style: const TextStyle(
          fontWeight: FontWeight.w800,
          color: AppColors.textDark,
          height: 1.15,
          fontSize: 12,
        ),
      ),
    );
  }
}

class _StatPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color tint;

  const _StatPill({
    required this.icon,
    required this.label,
    required this.value,
    required this.tint,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: BoxDecoration(
        color: tint.withOpacity(0.10),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.divider),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: AppColors.textDark),
          const SizedBox(width: 8),
          Text(
            '$label ',
            style: const TextStyle(
              fontWeight: FontWeight.w900,
              color: AppColors.textDark,
              fontSize: 12,
            ),
          ),
          Text(
            value,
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

class _BadgePill extends StatelessWidget {
  final String text;
  const _BadgePill({required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.divider),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.bolt_rounded,
              size: 16, color: AppColors.textDark),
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


class _MissionCardInteractive extends StatelessWidget {
  final String id;
  final String title;
  final TaskCategory category;
  final int stars;
  final String status;

  final bool hasClue;
  final VoidCallback? onClue;

  final bool expanded;
  final VoidCallback onToggle;

  final VoidCallback? onPlay;

  final bool disabled;
  final bool uploading;
  final VoidCallback? onSubmit;

  const _MissionCardInteractive({
    required this.id,
    required this.title,
    required this.category,
    required this.stars,
    required this.status,
    required this.hasClue,
    required this.onClue,
    required this.expanded,
    required this.onToggle,
    required this.onPlay,
    required this.disabled,
    required this.uploading,
    required this.onSubmit,
  });

  Color _tintForCategory(TaskCategory c) {
    switch (c) {
      case TaskCategory.study:
        return AppColors.primary;
      case TaskCategory.prayer:
        return const Color(0xFF7C5CFF);
      case TaskCategory.hygiene:
        return const Color(0xFF00ACC1);
      case TaskCategory.sports:
        return const Color(0xFF4CAF50);
      case TaskCategory.art:
        return const Color(0xFFFF7A59);
      case TaskCategory.behavior:
        return AppColors.accent;
      case TaskCategory.other:
        return const Color(0xFF607D8B);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tint = _tintForCategory(category);

    final ribbonText =
    status == 'assigned' ? 'TO DO' : status == 'submitted' ? 'WAIT' : 'WIN';

    final ribbonColor = status == 'approved'
        ? const Color(0xFF4CAF50)
        : status == 'submitted'
        ? const Color(0xFFFFB74D)
        : AppColors.primary;

    final objective = status == 'assigned'
        ? "Submit proof (photo or not) ✅"
        : status == 'submitted'
        ? "Parent is checking… ⏳"
        : "Mission completed! 🎉";

    return InkWell(
      onTap: onToggle,
      borderRadius: BorderRadius.circular(24),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.sheet,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: AppColors.divider),
          boxShadow: [
            BoxShadow(
              blurRadius: 14,
              offset: const Offset(0, 10),
              color: Colors.black.withOpacity(0.04),
            ),
          ],
        ),
        child: Stack(
          children: [
            Positioned(
              top: 0,
              right: 0,
              child: Container(
                padding:
                const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: ribbonColor.withOpacity(0.16),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: AppColors.divider),
                ),
                child: Text(
                  ribbonText,
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    color: AppColors.textDark,
                    fontSize: 11,
                  ),
                ),
              ),
            ),
            Column(
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 54,
                      height: 54,
                      decoration: BoxDecoration(
                        color: tint.withOpacity(0.14),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: AppColors.divider),
                      ),
                      child: Center(
                        child: Text(category.emoji,
                            style: const TextStyle(fontSize: 22)),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(right: 62),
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
                                fontSize: 15,
                                height: 1.15,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                _TinyChip(
                                    icon: category.icon,
                                    text: category.label,
                                    tint: tint),
                                _TinyChip(
                                  icon: Icons.stars_rounded,
                                  text: '$stars',
                                  tint: const Color(0xFFFFC857),
                                ),
                                if (hasClue)
                                  _TinyChip(
                                    icon: Icons.image_rounded,
                                    text: 'Clue',
                                    tint: AppColors.accent,
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                if (!expanded)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            status == 'assigned'
                                ? 'Tap PLAY ▶'
                                : status == 'submitted'
                                ? 'Waiting…'
                                : 'Completed ✅',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              color: AppColors.textMuted,
                            ),
                          ),
                        ),
                        if (status == 'assigned')
                          _PlayButton(
                            onTap: onPlay,
                            tint: tint,
                          ),
                      ],
                    ),
                  ),
                AnimatedSize(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOut,
                  child: expanded
                      ? Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _ObjectiveBox(text: objective),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            if (hasClue)
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: onClue,
                                  icon: const Icon(Icons.image_rounded),
                                  label: const Text(
                                    'Clue',
                                    style: TextStyle(
                                        fontWeight: FontWeight.w900),
                                  ),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: AppColors.textDark,
                                    backgroundColor: AppColors.sheet,
                                    side: const BorderSide(
                                        color: AppColors.divider),
                                    shape: RoundedRectangleBorder(
                                      borderRadius:
                                      BorderRadius.circular(16),
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 12),
                                  ),
                                ),
                              ),
                            if (hasClue) const SizedBox(width: 10),
                            Expanded(
                              child: _PrimaryActionButton(
                                status: status,
                                disabled: disabled,
                                uploading: uploading,
                                onSubmit: onSubmit,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Center(
                          child: Text(
                            'Tap to close',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              color: AppColors.textMuted.withOpacity(0.9),
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PlayButton extends StatelessWidget {
  final VoidCallback? onTap;
  final Color tint;
  const _PlayButton({required this.onTap, required this.tint});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: tint.withOpacity(0.18),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: AppColors.divider),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.play_arrow_rounded,
                size: 18, color: AppColors.textDark),
            SizedBox(width: 6),
            Text('PLAY',
                style: TextStyle(
                    fontWeight: FontWeight.w900, color: AppColors.textDark)),
          ],
        ),
      ),
    );
  }
}

class _ObjectiveBox extends StatelessWidget {
  final String text;
  const _ObjectiveBox({required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.divider),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: AppColors.primary.withOpacity(0.12),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.divider),
            ),
            child: const Center(child: Text('🎯', style: TextStyle(fontSize: 16))),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontWeight: FontWeight.w900,
                color: AppColors.textDark,
                height: 1.2,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PrimaryActionButton extends StatelessWidget {
  final String status;
  final bool disabled;
  final bool uploading;
  final VoidCallback? onSubmit;

  const _PrimaryActionButton({
    required this.status,
    required this.disabled,
    required this.uploading,
    required this.onSubmit,
  });

  @override
  Widget build(BuildContext context) {
    if (status == 'assigned') {
      return ElevatedButton.icon(
        onPressed: disabled ? null : onSubmit,
        icon: uploading
            ? const SizedBox(
          height: 16,
          width: 16,
          child: CircularProgressIndicator(strokeWidth: 2),
        )
            : const Icon(Icons.send_rounded),
        label: Text(
          uploading ? 'Submitting…' : 'Submit ✅',
          style: const TextStyle(fontWeight: FontWeight.w900),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: AppColors.surface,
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          padding: const EdgeInsets.symmetric(vertical: 12),
        ),
      );
    }

    if (status == 'submitted') {
      return Container(
        height: 46,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: const Color(0xFFFFB74D).withOpacity(0.14),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.divider),
        ),
        child: const Text(
          'Waiting ⏳',
          style: TextStyle(fontWeight: FontWeight.w900, color: AppColors.textDark),
        ),
      );
    }

    return Container(
      height: 46,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: const Color(0xFF4CAF50).withOpacity(0.14),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.divider),
      ),
      child: const Text(
        'Approved ✅',
        style: TextStyle(fontWeight: FontWeight.w900, color: AppColors.textDark),
      ),
    );
  }
}

class _TinyChip extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color tint;

  const _TinyChip({
    required this.icon,
    required this.text,
    required this.tint,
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


class _BigPickButton extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _BigPickButton({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.sheet,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.divider),
        ),
        child: Column(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: AppColors.primary.withOpacity(0.12),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.divider),
              ),
              child: Icon(icon, color: AppColors.textDark),
            ),
            const SizedBox(height: 10),
            Text(
              title,
              style: const TextStyle(
                fontWeight: FontWeight.w900,
                color: AppColors.textDark,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                color: AppColors.textMuted,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }
}


class _EmptyForTab extends StatelessWidget {
  final _TaskTab tab;
  const _EmptyForTab({required this.tab});

  @override
  Widget build(BuildContext context) {
    String emoji;
    String title;
    String subtitle;

    switch (tab) {
      case _TaskTab.todo:
        emoji = '🧩';
        title = 'No missions!';
        subtitle = 'Ask your parent to add one 😄';
        break;
      case _TaskTab.waiting:
        emoji = '⏳';
        title = 'Nothing waiting!';
        subtitle = 'Submit a mission and it will show here.';
        break;
      case _TaskTab.approved:
        emoji = '🏆';
        title = 'No wins yet!';
        subtitle = 'Finish missions to get your first win 🚀';
        break;
      case _TaskTab.all:
        emoji = '📌';
        title = 'No missions found';
        subtitle = 'Your list will appear here.';
        break;
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.sheet,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        children: [
          Text(emoji, style: const TextStyle(fontSize: 34)),
          const SizedBox(height: 10),
          Text(
            title,
            style: const TextStyle(
              fontWeight: FontWeight.w900,
              color: AppColors.textDark,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              color: AppColors.textMuted,
              height: 1.2,
            ),
          ),
        ],
      ),
    );
  }
}


class _FloatingTiger extends StatefulWidget {
  final Widget child;
  const _FloatingTiger({required this.child});

  @override
  State<_FloatingTiger> createState() => _FloatingTigerState();
}

class _FloatingTigerState extends State<_FloatingTiger>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final t = _c.value;
        final dy = (t * 8) - 4;
        final rot = (t * 0.06) - 0.03;

        return Transform.translate(
          offset: Offset(0, dy),
          child: Transform.rotate(
            angle: rot,
            child: widget.child,
          ),
        );
      },
    );
  }
}

class _FullXpCard extends StatelessWidget {
  final double xp;
  final int xpPct;

  const _FullXpCard({
    required this.xp,
    required this.xpPct,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.sheet,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: AppColors.divider),
        boxShadow: [
          BoxShadow(
            blurRadius: 14,
            offset: const Offset(0, 10),
            color: Colors.black.withOpacity(0.04),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.primary.withOpacity(0.14),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.divider),
                ),
                child: const Center(
                  child: Text('🚀', style: TextStyle(fontSize: 18)),
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'Overall XP',
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 16,
                    color: AppColors.textDark,
                  ),
                ),
              ),
              Container(
                padding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: AppColors.divider),
                ),
                child: Text(
                  '$xpPct%',
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    color: AppColors.textDark,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: xp,
              minHeight: 14,
              backgroundColor: AppColors.fieldBorder,
              valueColor: AlwaysStoppedAnimation<Color>(AppColors.primary),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            xpPct == 100
                ? 'Perfect! You finished everything ⭐'
                : 'Keep going! You are doing great 💪',
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              color: AppColors.textMuted,
            ),
          ),
        ],
      ),
    );
  }
}
