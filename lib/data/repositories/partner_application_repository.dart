import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;

import '../../core/models/partner_application_draft.dart';
import '../../core/models/partner_application_status.dart';
import '../../core/models/partner_uploaded_document.dart';
import '../../core/services/app_log.dart';
import '../../core/services/firebase_auth_service.dart';

/// Firestore `partner_applications` + signed-URL document uploads.
class PartnerApplicationRepository extends GetxService {
  PartnerApplicationRepository({
    FirebaseFirestore? firestore,
    FirebaseFunctions? functions,
    FirebaseAuthService? auth,
  })  : _db = firestore ?? FirebaseFirestore.instance,
        _functions = functions ??
            FirebaseFunctions.instanceFor(region: 'us-central1'),
        _auth = auth ?? FirebaseAuthService();

  final FirebaseFirestore _db;
  final FirebaseFunctions _functions;
  final FirebaseAuthService _auth;
  static const String _tag = 'PARTNER_APP_REPO';

  CollectionReference<Map<String, dynamic>> get _col =>
      _db.collection('partner_applications');

  String? get _uid => _auth.currentUser?.uid;

  /// Doc id strategy: one active application per uid (`partner_applications/{uid}`).
  DocumentReference<Map<String, dynamic>> _doc(String uid) => _col.doc(uid);

  Future<PartnerUploadedDocument> uploadVerificationFile({
    required String docTypeKey,
    required String displayDocType,
    required String fileName,
    required Uint8List bytes,
    required String contentType,
  }) async {
    final uid = _uid;
    if (uid == null) throw StateError('Not signed in');

    final callable = _functions.httpsCallable('createPartnerDocUploadUrl');
    final result = await callable.call(<String, dynamic>{
      'doc_type': docTypeKey,
      'file_name': fileName,
      'content_type': contentType,
    });
    final data = Map<String, dynamic>.from(result.data as Map);
    final uploadUrl = data['upload_url'] as String;
    final storagePath = data['storage_path'] as String;

    final put = await http.put(
      Uri.parse(uploadUrl),
      headers: {'Content-Type': contentType},
      body: bytes,
    );
    if (put.statusCode < 200 || put.statusCode >= 300) {
      AppLog.e(
        'upload PUT failed status=${put.statusCode}',
        tag: _tag,
      );
      throw StateError('Upload failed (${put.statusCode})');
    }

    final format = fileName.contains('.')
        ? fileName.split('.').last.toUpperCase()
        : (contentType.contains('pdf') ? 'PDF' : 'FILE');

    final doc = PartnerUploadedDocument(
      id: 'doc_${DateTime.now().millisecondsSinceEpoch}',
      fileName: fileName,
      docType: displayDocType,
      docTypeKey: docTypeKey,
      format: format,
      uploadedAt: DateTime.now(),
      storagePath: storagePath,
      contentType: contentType,
    );
    AppLog.i('uploaded $storagePath', tag: _tag);
    return doc;
  }

  /// Own application dossier (Admin review snapshot). Null if none.
  Future<PartnerApplicationDraft?> fetchOwn() async {
    final uid = _uid;
    if (uid == null) return null;
    final snap = await _doc(uid).get();
    if (!snap.exists) return null;
    final data = snap.data();
    if (data == null) return null;
    final payload = data['payload'];
    if (payload is Map) {
      final map = Map<String, dynamic>.from(payload);
      // Prefer top-level documents if present (upload metadata).
      if (data['documents'] is List && map['documents'] == null) {
        map['documents'] = data['documents'];
      }
      if (data['nda_accepted'] is bool) {
        map['nda_accepted'] = data['nda_accepted'];
      }
      return PartnerApplicationDraft.fromJson(map);
    }
    return PartnerApplicationDraft.fromJson(data);
  }

  /// Create / update application as draft or submitted.
  Future<void> saveApplication({
    required PartnerApplicationDraft draft,
    required PartnerApplicationStatus status,
  }) async {
    final uid = _uid;
    if (uid == null) throw StateError('Not signed in');
    final email = _auth.currentUser?.email ?? '';
    final now = FieldValue.serverTimestamp();

    await _doc(uid).set({
      'uid': uid,
      'email': email,
      'role': 'service_provider',
      'status': status.storageValue,
      'payload': draft.toJson(),
      'documents': draft.documents.map((d) => d.toJson()).toList(),
      'nda_accepted': draft.ndaAccepted,
      'nda_accepted_at': draft.ndaAccepted ? now : null,
      'updated_at': now,
      'created_at': now,
      if (status == PartnerApplicationStatus.submitted) 'submitted_at': now,
    }, SetOptions(merge: true));

    AppLog.i('saveApplication status=${status.name}', tag: _tag);
  }
}
