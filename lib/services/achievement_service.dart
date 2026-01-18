import 'package:cloud_firestore/cloud_firestore.dart';

class AchievementService {
  AchievementService._();

  static final _db = FirebaseFirestore.instance;


  static const _defs = <_AchDef>[

    _AchDef(
      id: 'points_100',
      title: 'Reach 100 points',
      category: 'behavior',
      metric: _AchMetric.points,
      target: 100,
    ),
    _AchDef(
      id: 'points_300',
      title: 'Reach 300 points',
      category: 'study',
      metric: _AchMetric.points,
      target: 300,
    ),


    _AchDef(
      id: 'tasks_5',
      title: 'Complete 5 tasks',
      category: 'other',
      metric: _AchMetric.approvedTasks,
      target: 5,
    ),
    _AchDef(
      id: 'tasks_20',
      title: 'Complete 20 tasks',
      category: 'other',
      metric: _AchMetric.approvedTasks,
      target: 20,
    ),


    _AchDef(
      id: 'study_10',
      title: 'Finish 10 Study tasks',
      category: 'study',
      metric: _AchMetric.categoryApprovedTasks,
      target: 10,
      categoryKey: 'study',
    ),
    _AchDef(
      id: 'hygiene_7',
      title: 'Finish 7 Hygiene tasks',
      category: 'hygiene',
      metric: _AchMetric.categoryApprovedTasks,
      target: 7,
      categoryKey: 'hygiene',
    ),
  ];


  static CollectionReference<Map<String, dynamic>> _achievementsRef({
    required String familyId,
    required String childId,
  }) =>
      _db
          .collection('families')
          .doc(familyId)
          .collection('children')
          .doc(childId)
          .collection('achievements');

  static DocumentReference<Map<String, dynamic>> _childRef({
    required String familyId,
    required String childId,
  }) =>
      _db.collection('families').doc(familyId).collection('children').doc(childId);

  static CollectionReference<Map<String, dynamic>> _tasksRef({
    required String familyId,
  }) =>
      _db.collection('families').doc(familyId).collection('tasks');

  static Future<void> ensureDefaults({
    required String familyId,
    required String childId,
  }) async {
    final ref = _achievementsRef(familyId: familyId, childId: childId);
    final batch = _db.batch();

    for (final d in _defs) {
      final doc = ref.doc(d.id);
      batch.set(
        doc,
        {
          'title': d.title,
          'category': d.category,
          'metric': d.metric.name,
          'target': d.target,
          'progress': 0,
          'unlocked': false,
          'unlockedAt': null,
          'createdAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );
    }

    await batch.commit();
  }

  static Future<void> syncProgress({
    required String familyId,
    required String childId,
  }) async {
    await ensureDefaults(familyId: familyId, childId: childId);

    final childSnap = await _childRef(familyId: familyId, childId: childId).get();
    final childData = childSnap.data() ?? {};
    final pointsNum = (childData['points'] ?? 0) as num;
    final points = pointsNum.toInt();

    final tasksSnap = await _tasksRef(familyId: familyId)
        .where('assignedChildId', isEqualTo: childId)
        .where('status', isEqualTo: 'approved')
        .get();

    final approvedCount = tasksSnap.docs.length;

    final Map<String, int> catCounts = {};
    for (final doc in tasksSnap.docs) {
      final data = doc.data();
      final cat = (data['category'] ?? 'other').toString();
      catCounts[cat] = (catCounts[cat] ?? 0) + 1;
    }

    final achRef = _achievementsRef(familyId: familyId, childId: childId);
    final batch = _db.batch();
    final now = Timestamp.now();

    for (final d in _defs) {
      int progress;
      switch (d.metric) {
        case _AchMetric.points:
          progress = points;
          break;
        case _AchMetric.approvedTasks:
          progress = approvedCount;
          break;
        case _AchMetric.categoryApprovedTasks:
          final key = d.categoryKey ?? 'other';
          progress = catCounts[key] ?? 0;
          break;
      }

      final unlocked = progress >= d.target;

      batch.set(
        achRef.doc(d.id),
        {
          'progress': progress,
          'unlocked': unlocked,
          if (unlocked) 'unlockedAt': FieldValue.serverTimestamp(),
          'updatedAt': now,
        },
        SetOptions(merge: true),
      );
    }

    await batch.commit();
  }
}

enum _AchMetric { points, approvedTasks, categoryApprovedTasks }

class _AchDef {
  final String id;
  final String title;
  final String category;
  final _AchMetric metric;
  final int target;
  final String? categoryKey;

  const _AchDef({
    required this.id,
    required this.title,
    required this.category,
    required this.metric,
    required this.target,
    this.categoryKey,
  });
}
