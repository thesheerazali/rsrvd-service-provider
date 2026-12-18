import 'package:get/get.dart';

import '../../core/models/partner_application_draft.dart';
import '../../core/models/profile_feed.dart';
import '../../core/services/app_log.dart';
import 'partner_application_repository.dart';
import 'user_firestore.dart';
import 'user_repository.dart';

/// Partners Profile tab — live data from `users/{uid}`, with
/// `partner_applications/{uid}` as a pending-only bridge until approve copies.
class ProfileRepository extends GetxService {
  ProfileRepository({
    UserRepository? users,
    UserFirestore? firestore,
    PartnerApplicationRepository? applications,
  })  : _users = users ?? Get.find<UserRepository>(),
        _firestore = firestore ?? UserFirestore(),
        _applications =
            applications ?? Get.find<PartnerApplicationRepository>();

  final UserRepository _users;
  final UserFirestore _firestore;
  final PartnerApplicationRepository _applications;
  static const String _tag = 'PROFILE_REPO';

  Future<ProfileFeed> fetchProfileFeed() async {
    AppLog.i('fetchProfileFeed', tag: _tag);

    final cached = _users.currentUser;
    final uid = cached?.uid;
    Map<String, dynamic>? userDoc;
    if (uid != null && uid.isNotEmpty) {
      try {
        userDoc = await _firestore.fetchRaw(uid);
      } catch (e, st) {
        AppLog.e('fetchRaw failed', error: e, stackTrace: st, tag: _tag);
      }
    }

    PartnerApplicationDraft? application;
    final needsBridge = !_hasProfileFields(userDoc);
    if (needsBridge) {
      try {
        application = await _applications.fetchOwn();
      } catch (e, st) {
        AppLog.e('fetchOwn application failed', error: e, stackTrace: st, tag: _tag);
      }
      application ??= _users.partnerApplication;
    }

    final name = _firstNonEmpty([
          userDoc?['display_name'] as String?,
          userDoc?['business_name'] as String?,
          cached?.displayName,
          application?.contactName,
          application?.businessName,
        ]) ??
        '';

    final email = _firstNonEmpty([
          userDoc?['email'] as String?,
          cached?.email,
        ]) ??
        '';

    final phone = _firstNonEmpty([
          userDoc?['phone'] as String?,
          application?.phone,
        ]) ??
        '';

    final expertiseList = _stringList(userDoc?['expertise']);
    final expertiseResolved = expertiseList.isNotEmpty
        ? expertiseList
        : (application?.expertise ?? const <String>[]);

    final serviceAreasList = _stringList(userDoc?['service_areas']);
    final serviceAreasResolved = serviceAreasList.isNotEmpty
        ? serviceAreasList
        : (application?.serviceAreas ?? const <String>[]);

    final occupation = _firstNonEmpty([
      userDoc?['occupation'] as String?,
      cached?.occupation,
      expertiseResolved.isNotEmpty ? expertiseResolved.first : null,
      application?.otherCategory,
    ]);

    final city = _firstNonEmpty([
      userDoc?['city'] as String?,
      application?.city,
    ]);

    final primaryCategory = _primaryCategory(occupation) ??
        (expertiseResolved.isNotEmpty ? expertiseResolved.first : '');
    final location = _location(
      occupation: occupation,
      city: city,
      serviceAreas: serviceAreasResolved,
    );
    final subtitle = [
      if (primaryCategory.isNotEmpty) primaryCategory,
      if (location.isNotEmpty) location,
    ].join(' · ');

    final experience = _experienceDisplay(
          _firstNonEmpty([
            userDoc?['experience_years'] as String?,
            application?.experienceYears,
          ]),
        ) ??
        '';

    final bio = _firstNonEmpty([
          userDoc?['bio'] as String?,
          application?.bio,
        ]) ??
        '';

    final logoUrl = _firstNonEmpty([
          userDoc?['logo_url'] as String?,
          userDoc?['photo_url'] as String?,
          cached?.logoUrl,
        ]) ??
        '';

    final initials = (cached?.initials.isNotEmpty == true)
        ? cached!.initials
        : _initialsFrom(name);

    return ProfileFeed(
      displayName: name.isNotEmpty ? name : 'Partner',
      subtitle: subtitle.isNotEmpty ? subtitle : 'Service Provider',
      initials: initials.isNotEmpty ? initials : 'SP',
      logoUrl: logoUrl,
      bio: bio,
      email: email,
      phone: phone,
      primaryCategory: primaryCategory.isNotEmpty ? primaryCategory : '—',
      experience: experience.isNotEmpty ? experience : '—',
      expertise: expertiseResolved.isNotEmpty
          ? expertiseResolved.join(', ')
          : '—',
      serviceAreas: serviceAreasResolved.isNotEmpty
          ? serviceAreasResolved.join(', ')
          : '—',
    );
  }

  bool _hasProfileFields(Map<String, dynamic>? doc) {
    if (doc == null) return false;
    return _firstNonEmpty([
          doc['display_name'] as String?,
          doc['business_name'] as String?,
          doc['bio'] as String?,
          doc['phone'] as String?,
        ]) !=
        null;
  }

  List<String> _stringList(dynamic raw) {
    if (raw is! List) return const [];
    return raw.map((e) => e.toString().trim()).where((e) => e.isNotEmpty).toList();
  }

  String? _primaryCategory(String? occupation) {
    final fromOcc = occupation?.trim();
    if (fromOcc == null || fromOcc.isEmpty) return null;
    return fromOcc.split('·').first.trim();
  }

  String _location({
    String? occupation,
    String? city,
    required List<String> serviceAreas,
  }) {
    final fromCity = city?.trim() ?? '';
    if (fromCity.isNotEmpty) return fromCity;

    final occ = occupation?.trim() ?? '';
    if (occ.contains('·')) {
      final loc = occ.split('·').skip(1).join('·').trim();
      if (loc.isNotEmpty) return loc;
    }

    if (serviceAreas.isNotEmpty) {
      final area = serviceAreas.first.trim();
      if (area.isNotEmpty) return area;
    }
    return '';
  }

  String? _experienceDisplay(String? raw) {
    final value = raw?.trim();
    if (value == null || value.isEmpty) return null;
    if (RegExp(r'^\d+$').hasMatch(value)) {
      return '${value.padLeft(2, '0')} years';
    }
    return value;
  }

  String? _firstNonEmpty(List<String?> values) {
    for (final v in values) {
      final t = v?.trim();
      if (t != null && t.isNotEmpty) return t;
    }
    return null;
  }

  String _initialsFrom(String name) {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '';
    if (parts.length == 1) {
      final w = parts.first;
      return w.substring(0, w.length.clamp(0, 2)).toUpperCase();
    }
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }
}
