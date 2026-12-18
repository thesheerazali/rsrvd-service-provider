import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:get/get.dart';

import '../../core/models/partner_service.dart';
import '../../core/services/app_log.dart';
import '../../core/services/firebase_auth_service.dart';

/// Partner catalog — `services/{id}` filtered by `provider_uid`.
class ServicesRepository extends GetxService {
  ServicesRepository({
    FirebaseFirestore? firestore,
    FirebaseAuthService? auth,
  })  : _db = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuthService();

  final FirebaseFirestore _db;
  final FirebaseAuthService _auth;
  static const String _tag = 'SERVICES_REPO';

  CollectionReference<Map<String, dynamic>> get _col =>
      _db.collection('services');

  Future<List<PartnerService>> fetchMyServices() async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return const [];

    final snap = await _col
        .where('provider_uid', isEqualTo: uid)
        .orderBy('updated_at', descending: true)
        .get();

    AppLog.i('fetchMyServices count=${snap.docs.length}', tag: _tag);
    return snap.docs.map((d) {
      final data = d.data();
      return PartnerService.fromJson({...data, 'id': d.id});
    }).toList();
  }

  Future<void> upsert(PartnerService service) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) throw StateError('Not signed in');

    final ref = service.id.isEmpty ? _col.doc() : _col.doc(service.id);
    await ref.set({
      ...service.toJson(),
      'id': ref.id,
      'provider_uid': uid,
      'updated_at': FieldValue.serverTimestamp(),
      'created_at': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<void> delete(String serviceId) async {
    await _col.doc(serviceId).delete();
    AppLog.i('delete $serviceId', tag: _tag);
  }

  Future<void> setBoosted(String serviceId, {required bool boosted}) async {
    await _col.doc(serviceId).set({
      'is_boosted': boosted,
      'updated_at': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }
}
