import 'package:get/get.dart';

import '../../core/models/app_user.dart';
import '../../core/models/membership_plan.dart';
import '../../core/models/partner_application_draft.dart';
import '../../core/models/partner_application_status.dart';
import '../../core/models/user_membership.dart';
import '../../core/services/app_log.dart';
import '../../core/services/firebase_auth_service.dart';
import '../../core/services/storage_service.dart';
import '../../routes/app_routes.dart';
import 'partner_application_repository.dart';
import 'user_firestore.dart';

/// User-domain access. Controllers never touch [StorageService] for this.
///
/// Auth = Firebase Auth UID. Profile + `application_status` = Firestore
/// `users/{uid}` with GetStorage as local cache.
class UserRepository extends GetxService {
  UserRepository({
    StorageService? storage,
    FirebaseAuthService? auth,
    UserFirestore? firestore,
    PartnerApplicationRepository? applications,
  })  : _storage = storage ?? Get.find<StorageService>(),
        _auth = auth ?? FirebaseAuthService(),
        _firestore = firestore ?? UserFirestore(),
        _applications = applications ?? Get.find<PartnerApplicationRepository>();

  final StorageService _storage;
  final FirebaseAuthService _auth;
  final UserFirestore _firestore;
  final PartnerApplicationRepository _applications;

  static const String _tag = 'USER_REPO';

  bool get isSignedIn =>
      _auth.currentUser != null || _storage.isLoggedIn;

  bool get onboardingComplete => _storage.onboardingComplete;

  /// Cached `users/{uid}` shape (mirrored from Firestore after auth).
  AppUser? get currentUser => AppUser.tryDecode(_storage.userProfile);

  PartnerApplicationDraft? get partnerApplication =>
      PartnerApplicationDraft.tryDecode(_storage.partnerApplication);

  PartnerApplicationStatus get applicationStatus {
    final stored = PartnerApplicationStatusX.fromStorage(
      _storage.applicationStatus,
    );
    if (stored == PartnerApplicationStatus.none &&
        _storage.onboardingComplete &&
        _storage.applicationStatus == null) {
      return PartnerApplicationStatus.active;
    }
    return stored;
  }

  String get continueRoute {
    if (!isSignedIn) return AppRoutes.welcome;

    switch (applicationStatus) {
      case PartnerApplicationStatus.none:
        return AppRoutes.partnerApplication;
      case PartnerApplicationStatus.submitted:
      case PartnerApplicationStatus.approved:
      case PartnerApplicationStatus.rejected:
        return AppRoutes.applicationStatus;
      case PartnerApplicationStatus.active:
        return AppRoutes.home;
    }
  }

  /// Restore Auth session + refresh profile from Firestore when online.
  Future<void> hydrateSession() async {
    final fbUser = _auth.currentUser;
    if (fbUser == null) {
      if (_storage.isLoggedIn) {
        // Stale local token without Auth session.
        _storage.authToken = null;
      }
      AppLog.i('hydrateSession signedIn=false', tag: _tag);
      return;
    }

    _storage.authToken = fbUser.uid;
    try {
      final remote = await _firestore.fetch(fbUser.uid);
      if (remote != null) {
        final (user, status) = remote;
        _cacheUser(user, status);
        AppLog.i(
          'hydrateSession uid=${user.uid} status=${status.name}',
          tag: _tag,
        );
        return;
      }
      AppLog.w('hydrateSession: no Firestore user doc for ${fbUser.uid}', tag: _tag);
    } catch (e, st) {
      AppLog.e('hydrateSession failed — using cache', error: e, stackTrace: st, tag: _tag);
    }
    AppLog.i(
      'hydrateSession cached uid=${currentUser?.uid} status=${applicationStatus.name}',
      tag: _tag,
    );
  }

  /// Firebase Auth sign-up + create `users/{uid}` with SP role.
  Future<AppUser> signUp({
    required String displayName,
    required String email,
    required String password,
  }) async {
    final cred = await _auth.signUp(email: email, password: password);
    final uid = cred.user!.uid;
    final providerId = _nextProviderId();
    final user = AppUser(
      uid: uid,
      providerId: providerId,
      displayName: displayName.trim(),
      email: email.trim(),
    );
    await _firestore.createServiceProvider(
      user: user,
      status: PartnerApplicationStatus.none,
    );
    _storage.authToken = uid;
    _storage.onboardingComplete = false;
    _cacheUser(user, PartnerApplicationStatus.none);
    AppLog.i(
      'signUp uid=$uid providerId=$providerId email=${user.email}',
      tag: _tag,
    );
    return user;
  }

  /// Firebase Auth sign-in; load `users/{uid}` (must already exist).
  Future<AppUser> signIn({
    required String email,
    required String password,
  }) async {
    final cred = await _auth.signIn(email: email, password: password);
    final uid = cred.user!.uid;
    _storage.authToken = uid;

    final remote = await _firestore.fetch(uid);
    if (remote == null) {
      // Auth user without profile — create SP shell (legacy / seed edge case).
      final user = AppUser(
        uid: uid,
        providerId: _nextProviderId(),
        displayName: email.trim().split('@').first,
        email: email.trim(),
      );
      await _firestore.createServiceProvider(
        user: user,
        status: PartnerApplicationStatus.none,
      );
      _storage.onboardingComplete = false;
      _cacheUser(user, PartnerApplicationStatus.none);
      AppLog.i('signIn created missing profile uid=$uid', tag: _tag);
      return user;
    }

    final (user, status) = remote;
    _cacheUser(user, status);
    if (status != PartnerApplicationStatus.none) {
      _storage.onboardingComplete = true;
    }
    AppLog.i('signIn uid=$uid status=${status.name}', tag: _tag);
    return user;
  }

  Future<void> completePartnerApplication(PartnerApplicationDraft draft) async {
    _storage.partnerApplication = draft.encode();
    _storage.onboardingComplete = true;

    // Full application payload → Firestore partner_applications/{uid}
    await _applications.saveApplication(
      draft: draft,
      status: PartnerApplicationStatus.submitted,
    );
    await setApplicationStatus(PartnerApplicationStatus.submitted);

    final existing = currentUser;
    if (existing != null) {
      final name = draft.businessName.trim().isNotEmpty
          ? draft.businessName.trim()
          : existing.displayName;
      final specialty =
          draft.expertise.isNotEmpty ? draft.expertise.first : existing.occupation;
      final location = draft.city.trim().isNotEmpty ? draft.city.trim() : '';
      final occupation = [
        if (specialty.isNotEmpty) specialty,
        if (location.isNotEmpty) location,
      ].join(' · ');
      final updated = existing.copyWith(
        displayName: name,
        occupation: occupation,
      );
      _writeUserDoc(updated);
      try {
        await _firestore.upsertProfile(updated);
      } catch (e, st) {
        AppLog.e('completePartnerApplication profile sync', error: e, stackTrace: st, tag: _tag);
      }
    }
    AppLog.i('partner application submitted → status screen', tag: _tag);
  }

  Future<void> setApplicationStatus(PartnerApplicationStatus status) async {
    _setStatus(status);
    if (status == PartnerApplicationStatus.none) {
      _storage.onboardingComplete = false;
    } else {
      _storage.onboardingComplete = true;
    }
    final uid = _auth.currentUser?.uid ?? currentUser?.uid;
    if (uid != null) {
      try {
        await _firestore.setApplicationStatus(uid, status);
      } catch (e, st) {
        AppLog.e('setApplicationStatus remote', error: e, stackTrace: st, tag: _tag);
      }
    }
    AppLog.i('applicationStatus → ${status.name}', tag: _tag);
  }

  Future<void> beginResubmit() async {
    await setApplicationStatus(PartnerApplicationStatus.none);
  }

  Future<void> activateMembership(
    MembershipPlan plan, {
    String? gatewaySubscriptionId,
  }) async {
    final existing = currentUser;
    if (existing == null) {
      AppLog.w('activateMembership: no user doc', tag: _tag);
      return;
    }
    final membership = UserMembership.activeFromPlan(
      plan,
      gatewaySubscriptionId: gatewaySubscriptionId,
    );
    final updated = existing.copyWith(membership: membership);
    _writeUserDoc(updated);
    try {
      await _firestore.setMembership(updated.uid, membership);
    } catch (e, st) {
      AppLog.e('activateMembership remote', error: e, stackTrace: st, tag: _tag);
    }
    await setApplicationStatus(PartnerApplicationStatus.active);
    AppLog.i(
      'membership active plan=${plan.code} sub=$gatewaySubscriptionId',
      tag: _tag,
    );
  }

  Future<AppUser> updateProfile({
    required String displayName,
    required String email,
    required String occupation,
    String? phone,
    String? experienceYears,
    List<String>? expertise,
    List<String>? serviceAreas,
  }) async {
    final existing = currentUser;
    if (existing == null) {
      throw StateError('Not signed in');
    }
    final updated = existing.copyWith(
      displayName: displayName.trim(),
      email: email.trim(),
      occupation: occupation.trim(),
    );
    _writeUserDoc(updated);
    try {
      await _firestore.upsertProfile(updated);
    } catch (e, st) {
      AppLog.e('updateProfile remote', error: e, stackTrace: st, tag: _tag);
    }

    final draft = partnerApplication;
    if (draft != null) {
      _storage.partnerApplication = draft
          .copyWith(
            contactName: displayName.trim(),
            businessName: displayName.trim(),
            phone: phone?.trim() ?? draft.phone,
            experienceYears: experienceYears?.trim() ?? draft.experienceYears,
            expertise: expertise ?? draft.expertise,
            serviceAreas: serviceAreas ?? draft.serviceAreas,
          )
          .encode();
    } else if (phone != null ||
        experienceYears != null ||
        expertise != null ||
        serviceAreas != null) {
      _storage.partnerApplication = PartnerApplicationDraft(
        contactName: displayName.trim(),
        businessName: displayName.trim(),
        phone: phone?.trim() ?? '',
        experienceYears: experienceYears?.trim() ?? '',
        expertise: expertise ?? const [],
        serviceAreas: serviceAreas ?? const [],
      ).encode();
    }

    AppLog.i('updateProfile uid=${updated.uid}', tag: _tag);
    return updated;
  }

  Future<void> signOut() async {
    await _auth.signOut();
    _storage.authToken = null;
    AppLog.i('Signed out (cached profile kept)', tag: _tag);
  }

  void _cacheUser(AppUser user, PartnerApplicationStatus status) {
    _writeUserDoc(user);
    _setStatus(status);
  }

  void _setStatus(PartnerApplicationStatus status) {
    _storage.applicationStatus = status.storageValue;
  }

  void _writeUserDoc(AppUser user) {
    _storage.userProfile = user.encode();
  }

  String _nextProviderId() {
    final seq = _storage.providerSeq;
    _storage.providerSeq = seq + 1;
    return 'RSP-${seq.toString().padLeft(4, '0')}';
  }
}
