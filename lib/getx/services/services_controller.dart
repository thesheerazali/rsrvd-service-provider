import 'package:get/get.dart';

import '../../core/models/app_filter_config.dart';
import '../../core/models/partner_service.dart';
import '../../core/services/app_flash.dart';
import '../../core/services/app_log.dart';
import '../../data/repositories/services_repository.dart';
import '../../presentation/widgets/app_confirm_dialog.dart';
import '../../presentation/widgets/app_filter_dialog.dart';
import '../../routes/app_routes.dart';

/// My Services tab — loads from Firestore `services`.
class ServicesController extends GetxController {
  ServicesController({ServicesRepository? repository})
      : _repository = repository ?? Get.find<ServicesRepository>();

  final ServicesRepository _repository;
  static const String _tag = 'SERVICES';

  final services = <PartnerService>[].obs;
  final isLoading = true.obs;
  final filterSelection = Rxn<AppFilterSelection>();

  bool get showEmpty => !isLoading.value && services.isEmpty;

  List<PartnerService> get visibleServices {
    final sel = filterSelection.value;
    var list = services.toList();
    if (sel != null) {
      final status = sel['status'] ?? {};
      if (status.isNotEmpty && !status.contains('all')) {
        list = list.where((s) {
          if (status.contains('approved') &&
              s.reviewStatus == PartnerServiceReviewStatus.approved) {
            return true;
          }
          if (status.contains('pending') &&
              s.reviewStatus == PartnerServiceReviewStatus.pending) {
            return true;
          }
          if (status.contains('rejected') &&
              s.reviewStatus == PartnerServiceReviewStatus.rejected) {
            return true;
          }
          return false;
        }).toList();
      }
      final sort = sel['sort'] ?? {};
      if (sort.contains('boosted')) {
        list.sort((a, b) {
          if (a.isBoosted == b.isBoosted) return 0;
          return a.isBoosted ? -1 : 1;
        });
      }
    }
    return list;
  }

  @override
  void onInit() {
    super.onInit();
    loadServices();
  }

  Future<void> loadServices() async {
    isLoading.value = true;
    try {
      final items = await _repository.fetchMyServices();
      services.assignAll(items);
    } catch (e, st) {
      AppLog.e('loadServices failed', error: e, stackTrace: st, tag: _tag);
      AppFlash.error('Could not load services');
    } finally {
      isLoading.value = false;
    }
  }

  void onAddService() => Get.toNamed(AppRoutes.createService);

  Future<void> onFilterTap() async {
    final result = await AppFilterDialog.show(
      config: AppFilterConfig.partnersServices,
      initial: filterSelection.value,
    );
    if (result != null) {
      filterSelection.value = result;
    }
  }

  void onEditService(PartnerService service) {
    Get.toNamed(
      AppRoutes.createService,
      arguments: {'service_id': service.id},
    );
  }

  Future<void> onDeleteService(PartnerService service) async {
    final confirmed = await AppConfirmDialog.show(
      eyebrow: 'Delete',
      title: 'Delete this service?',
      message:
          '“${service.title}” will be removed from your catalog. This can’t be undone.',
      confirmLabel: 'Delete',
      cancelLabel: 'Cancel',
    );
    if (confirmed != true) return;
    try {
      await _repository.delete(service.id);
      services.removeWhere((s) => s.id == service.id);
      AppFlash.success('Service deleted');
    } catch (e, st) {
      AppLog.e('delete failed', error: e, stackTrace: st, tag: _tag);
      AppFlash.error('Could not delete service');
    }
  }

  void onBoostService(PartnerService service) {
    Get.toNamed(
      AppRoutes.boostService,
      arguments: {'service_id': service.id},
    );
  }

  Future<void> applyBoost(String serviceId) async {
    final i = services.indexWhere((s) => s.id == serviceId);
    if (i < 0) return;
    try {
      await _repository.setBoosted(serviceId, boosted: true);
      services[i] = services[i].copyWith(isBoosted: true);
    } catch (e, st) {
      AppLog.e('boost failed', error: e, stackTrace: st, tag: _tag);
      AppFlash.error('Could not boost service');
    }
  }

  Future<void> addService(PartnerService service) async {
    try {
      await _repository.upsert(service);
      await loadServices();
    } catch (e, st) {
      AppLog.e('addService failed', error: e, stackTrace: st, tag: _tag);
      rethrow;
    }
  }

  Future<void> upsertService(PartnerService service) async {
    try {
      await _repository.upsert(service);
      await loadServices();
    } catch (e, st) {
      AppLog.e('upsertService failed', error: e, stackTrace: st, tag: _tag);
      rethrow;
    }
  }

  void openServiceStatus(PartnerService service) {
    Get.toNamed(AppRoutes.serviceReviewStatus, arguments: service.id);
  }
}
