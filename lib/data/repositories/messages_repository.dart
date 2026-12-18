import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:get/get.dart';

import '../../core/models/chat_message.dart';
import '../../core/models/messages_feed.dart';
import '../../core/models/partner_contract.dart';
import '../../core/services/app_log.dart';
import '../../core/services/firebase_auth_service.dart';

/// Messages / chat — Firestore `conversations` + `messages` subcollection.
class MessagesRepository extends GetxService {
  MessagesRepository({
    FirebaseFirestore? firestore,
    FirebaseAuthService? auth,
  })  : _db = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuthService();

  final FirebaseFirestore _db;
  final FirebaseAuthService _auth;
  static const String _tag = 'MESSAGES_REPO';

  CollectionReference<Map<String, dynamic>> get _conversations =>
      _db.collection('conversations');

  Future<MessagesFeed> fetchInbox() async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) {
      return const MessagesFeed(
        searchPlaceholder: 'Person, project or subject',
        categoryChips: [],
        threads: [],
      );
    }

    final snap = await _conversations
        .where('participant_uids', arrayContains: uid)
        .orderBy('updated_at', descending: true)
        .get();

    AppLog.i('fetchInbox count=${snap.docs.length}', tag: _tag);
    final threads = snap.docs.map((d) {
      final data = d.data();
      return Map<String, dynamic>.from({...data, 'id': d.id});
    }).toList();

    return MessagesFeed.fromJson({
      'search_placeholder': 'Person, project or subject',
      'category_chips': [
        {'id': 'all', 'label': 'All'},
        {'id': 'unread', 'label': 'Unread'},
      ],
      'threads': threads,
    });
  }

  Future<ChatThreadDetail> fetchThread(String threadId) async {
    final conv = await _conversations.doc(threadId).get();
    if (!conv.exists) {
      return ChatThreadDetail.fromJson({
        'thread': {
          'id': threadId,
          'counterpart_name': '',
          'desk_label': '',
          'subject': {
            'domain': 'service_providers',
            'entity_id': '',
            'category_label': '',
            'title': '',
          },
        },
        'messages': <Map<String, dynamic>>[],
      });
    }

    final data = conv.data()!;
    final msgSnap = await _conversations
        .doc(threadId)
        .collection('messages')
        .orderBy('created_at')
        .get();

    final uid = _auth.currentUser?.uid;
    final messages = msgSnap.docs.map((d) {
      final m = Map<String, dynamic>.from(d.data());
      m['id'] = d.id;
      final sender = m['sender_uid'] as String?;
      if (sender != null && uid != null) {
        m['is_mine'] = sender == uid;
      }
      return m;
    }).toList();

    AppLog.i('fetchThread $threadId msgs=${messages.length}', tag: _tag);
    return ChatThreadDetail.fromJson({
      'thread': {...data, 'id': threadId},
      'messages': messages,
    });
  }

  Future<ChatMessage> sendText({
    required String threadId,
    required String body,
  }) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) throw StateError('Not signed in');

    final ref = _conversations.doc(threadId).collection('messages').doc();
    final payload = {
      'id': ref.id,
      'kind': 'text',
      'body': body,
      'time_label': 'Just now',
      'is_mine': true,
      'sender_uid': uid,
      'created_at': FieldValue.serverTimestamp(),
    };
    await ref.set(payload);
    await _conversations.doc(threadId).set({
      'preview': body,
      'time_label': 'Just now',
      'updated_at': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    return ChatMessage.fromJson(payload);
  }

  Future<ChatMessage> sendContract(PartnerContract contract) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) throw StateError('Not signed in');

    final threadId = contract.threadId;
    final sent = contract.copyWith(status: PartnerContractStatus.inReview);
    final ref = _conversations.doc(threadId).collection('messages').doc();
    final payload = {
      'id': ref.id,
      'kind': 'rich_card',
      'body': '',
      'time_label': 'Just now',
      'is_mine': true,
      'sender_uid': uid,
      'contract_id': sent.id,
      'contract_status': sent.status.key,
      'rich_card': sent.toRichCard().toJson(),
      'created_at': FieldValue.serverTimestamp(),
    };
    await ref.set(payload);
    await _conversations.doc(threadId).set({
      'preview': 'Contract sent',
      'status_label': 'In Review',
      'updated_at': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    AppLog.i('sendContract ${sent.id} → $threadId', tag: _tag);
    return ChatMessage.fromJson(payload);
  }

}

