import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/models/app_user.dart';
import '../../core/models/partner_application_status.dart';
import '../../core/models/user_membership.dart';
import '../../core/services/app_log.dart';

/// Firestore access for `users/{uid}` (SP).
class UserFirestore {
  UserFirestore({FirebaseFirestore? firestore})
      : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;
  static const String _tag = 'USER_FS';

  DocumentReference<Map<String, dynamic>> _ref(String uid) =>
      _db.collection('users').doc(uid);

  Future<Map<String, dynamic>?> fetchRaw(String uid) async {
    final snap = await _ref(uid).get();
    if (!snap.exists) return null;
    return snap.data();
  }

  Future<(AppUser user, PartnerApplicationStatus status)?> fetch(String uid) async {
    final data = await fetchRaw(uid);
    if (data == null) return null;
    final user = AppUser.fromJson({...data, 'uid': uid});
    final status = PartnerApplicationStatusX.fromStorage(
      data['application_status'] as String?,
    );
    return (user, status);
  }

  /// Create SP user doc at signup (roles locked for v1).
  Future<void> createServiceProvider({
    required AppUser user,
    required PartnerApplicationStatus status,
  }) async {
    final now = FieldValue.serverTimestamp();
    await _ref(user.uid).set({
      ...user.toJson(),
      'roles': ['service_provider'],
      'primary_app': 'service_provider',
      'application_status': status.storageValue,
      'status': 'active',
      'created_at': now,
      'updated_at': now,
    });
    AppLog.i('createServiceProvider uid=${user.uid}', tag: _tag);
  }

  Future<void> upsertProfile(AppUser user) async {
    await _ref(user.uid).set({
      ...user.toJson(),
      'updated_at': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<void> setApplicationStatus(
    String uid,
    PartnerApplicationStatus status,
  ) async {
    await _ref(uid).set({
      'application_status': status.storageValue,
      'updated_at': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<void> setMembership(String uid, UserMembership membership) async {
    await _ref(uid).set({
      'membership': membership.toJson(),
      'updated_at': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }
}
