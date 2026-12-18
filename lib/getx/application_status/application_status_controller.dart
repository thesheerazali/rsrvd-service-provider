import 'package:get/get.dart';

import '../../core/models/partner_application_status.dart';
import '../../data/repositories/user_repository.dart';
import '../../routes/app_routes.dart';

/// Post-submit gate: Submitted / Approved / Rejected until membership or resubmit.
class ApplicationStatusController extends GetxController {
  ApplicationStatusController({UserRepository? repository})
      : _users = repository ?? Get.find<UserRepository>();

  final UserRepository _users;

  final status = PartnerApplicationStatus.submitted.obs;

  @override
  void onInit() {
    super.onInit();
    _syncFromRepo();
  }

  void _syncFromRepo() {
    final current = _users.applicationStatus;
    status.value = current.locksToStatusScreen
        ? current
        : PartnerApplicationStatus.submitted;
  }

  Future<void> logout() async {
    await _users.signOut();
    Get.offAllNamed(AppRoutes.welcome);
  }

  Future<void> continueToMembership() async {
    Get.toNamed(AppRoutes.membership);
  }

  Future<void> resubmitApplication() async {
    await _users.beginResubmit();
    Get.offAllNamed(AppRoutes.partnerApplication);
  }
}
