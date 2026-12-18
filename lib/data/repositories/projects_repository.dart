import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:get/get.dart';

import '../../core/models/project_detail.dart';
import '../../core/models/projects_feed.dart';
import '../../core/services/app_log.dart';
import '../../core/services/firebase_auth_service.dart';

/// Partners Projects — Firestore `projects` where `partner_uid` matches.
class ProjectsRepository extends GetxService {
  ProjectsRepository({
    FirebaseFirestore? firestore,
    FirebaseAuthService? auth,
  })  : _db = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuthService();

  final FirebaseFirestore _db;
  final FirebaseAuthService _auth;
  static const String _tag = 'PROJECTS_REPO';

  CollectionReference<Map<String, dynamic>> get _col =>
      _db.collection('projects');

  Future<ProjectsFeed> fetchProjectsFeed() async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) {
      return ProjectsFeed.fromJson({
        'search_placeholder': 'Search projects',
        'stage_tabs': ['Active', 'Completed', 'Cancelled'],
        'projects': <Map<String, dynamic>>[],
      });
    }

    final snap = await _col
        .where('partner_uid', isEqualTo: uid)
        .orderBy('updated_at', descending: true)
        .get();

    AppLog.i('fetchProjectsFeed count=${snap.docs.length}', tag: _tag);
    final projects = snap.docs.map((d) {
      final data = d.data();
      return Map<String, dynamic>.from({...data, 'id': d.id});
    }).toList();

    return ProjectsFeed.fromJson({
      'search_placeholder': 'Search projects',
      'stage_tabs': ['Active', 'Completed', 'Cancelled'],
      'projects': projects,
    });
  }

  Future<ProjectDetail> fetchProjectDetail(String id) async {
    final snap = await _col.doc(id).get();
    if (!snap.exists) {
      throw StateError('Project not found');
    }
    final data = Map<String, dynamic>.from(snap.data()!);
    data['id'] = snap.id;
    data.putIfAbsent('activities', () => <Map<String, dynamic>>[]);
    data.putIfAbsent('documents', () => <Map<String, dynamic>>[]);
    data.putIfAbsent('overview_rows', () => <Map<String, dynamic>>[]);
    AppLog.i('fetchProjectDetail $id', tag: _tag);
    return ProjectDetail.fromJson(data);
  }

  Future<ProjectDetail> markProjectComplete(String id) async {
    await _col.doc(id).set({
      'completion_status': 'provider_marked_complete',
      'status': 'Completed',
      'status_tone': 'completed',
      'stage': 'completed',
      'secondary_cta_label': '',
      'updated_at': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    AppLog.i('markProjectComplete $id', tag: _tag);
    return fetchProjectDetail(id);
  }
}
