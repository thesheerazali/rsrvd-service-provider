import 'package:get/get.dart';

import '../../core/models/project_item.dart';
import '../../core/services/app_log.dart';
import '../../data/repositories/projects_repository.dart';
import '../../data/repositories/user_repository.dart';
import '../../routes/app_routes.dart';
import '../services/services_controller.dart';

class HomeController extends GetxController {
  HomeController({
    UserRepository? repository,
    ProjectsRepository? projects,
  })  : _users = repository ?? Get.find<UserRepository>(),
        _projects = projects ?? Get.find<ProjectsRepository>();

  final UserRepository _users;
  final ProjectsRepository _projects;
  static const String _tag = 'HOME';

  String get businessName =>
      _users.currentUser?.displayName.trim().isNotEmpty == true
          ? _users.currentUser!.displayName
          : 'Partner';

  String get businessSubtitle {
    final occupation = _users.currentUser?.occupation.trim() ?? '';
    if (occupation.isNotEmpty) return occupation;
    return 'Service Provider';
  }

  String get businessLogoUrl => _users.currentUser?.logoUrl.trim() ?? '';

  String get businessInitials {
    final fromUser = _users.currentUser?.initials ?? '';
    if (fromUser.isNotEmpty) return fromUser;
    return 'SP';
  }

  String get membershipLabel =>
      _users.currentUser?.membership.homeLabel ?? 'Membership';

  String get membershipStatus =>
      _users.currentUser?.membership.statusLabel ?? '—';

  String get membershipRenews {
    final label = _users.currentUser?.membership.renewsLabel ?? '';
    return label;
  }

  final isLoading = true.obs;
  final newMessages = 0.obs;
  final activeProjects = 0.obs;
  final pendingContracts = 0.obs;
  final completedProjects = 0.obs;

  final averageRating = '—'.obs;
  final reviewCount = 0.obs;

  final needsAttention = <ProjectItem>[].obs;

  bool get showPopulated {
    if (!Get.isRegistered<ServicesController>()) return false;
    return Get.find<ServicesController>().services.isNotEmpty;
  }

  String get reviewsLinkLabel =>
      'home_reviews_link'.trParams({'count': '${reviewCount.value}'});

  @override
  void onInit() {
    super.onInit();
    loadHome();
  }

  Future<void> loadHome() async {
    isLoading.value = true;
    try {
      if (Get.isRegistered<ServicesController>()) {
        await Get.find<ServicesController>().loadServices();
      }
      final feed = await _projects.fetchProjectsFeed();
      final active =
          feed.projects.where((p) => p.stage == ProjectStage.active).toList();
      final completed = feed.projects
          .where((p) => p.stage == ProjectStage.completed)
          .length;
      activeProjects.value = active.length;
      completedProjects.value = completed;
      needsAttention.assignAll(active.take(3).toList());
    } catch (e, st) {
      AppLog.e('loadHome failed', error: e, stackTrace: st, tag: _tag);
      needsAttention.clear();
    } finally {
      isLoading.value = false;
    }
  }

  void onNotifications() => Get.toNamed(AppRoutes.notifications);

  void onManageMembership() => Get.toNamed(AppRoutes.membershipManage);

  void onAddFirstService() => Get.toNamed(AppRoutes.createService);

  void openReviews() => Get.toNamed(AppRoutes.reviews);

  void openProject(ProjectItem item) {
    Get.toNamed(AppRoutes.projectDetail, arguments: {'id': item.id});
  }
}
