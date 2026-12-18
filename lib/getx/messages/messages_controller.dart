import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import '../../core/models/app_filter_config.dart';
import '../../core/models/conversation_thread.dart';
import '../../core/services/app_log.dart';
import '../../data/repositories/messages_repository.dart';
import '../../presentation/widgets/app_filter_dialog.dart';
import '../../routes/app_routes.dart';
import '../main_shell/main_shell_controller.dart';

enum MessagesFilter { all, unread }

/// Messages / Chats tab — inbox from Firestore.
class MessagesController extends GetxController {
  MessagesController({MessagesRepository? repository})
      : _repository = repository ?? Get.find<MessagesRepository>();

  final MessagesRepository _repository;
  static const String _tag = 'MESSAGES';

  late final TextEditingController searchFieldController;

  final searchQuery = ''.obs;
  final filter = MessagesFilter.all.obs;
  final threads = <ConversationThread>[].obs;
  final isLoading = true.obs;
  final filterSelection = Rxn<AppFilterSelection>();

  bool get showEmpty => !isLoading.value && threads.isEmpty;

  List<ConversationThread> get visibleThreads {
    final q = searchQuery.value.trim().toLowerCase();
    return threads.where((t) {
      if (filter.value == MessagesFilter.unread && !t.hasUnread) {
        return false;
      }
      if (q.isEmpty) return true;
      return t.counterpartName.toLowerCase().contains(q) ||
          t.subject.categoryLabel.toLowerCase().contains(q) ||
          t.subject.title.toLowerCase().contains(q) ||
          t.preview.toLowerCase().contains(q);
    }).toList();
  }

  @override
  void onInit() {
    super.onInit();
    searchFieldController = TextEditingController();
    searchFieldController.addListener(() {
      searchQuery.value = searchFieldController.text;
    });
    loadInbox();
  }

  @override
  void onClose() {
    searchFieldController.dispose();
    super.onClose();
  }

  Future<void> loadInbox() async {
    isLoading.value = true;
    try {
      final feed = await _repository.fetchInbox();
      threads.assignAll(feed.threads);
    } catch (e, st) {
      AppLog.e('loadInbox failed', error: e, stackTrace: st, tag: _tag);
      threads.clear();
    } finally {
      isLoading.value = false;
    }
  }

  void setFilter(MessagesFilter value) => filter.value = value;

  Future<void> onFilterTap() async {
    final result = await AppFilterDialog.show(
      config: AppFilterConfig.partnersMessages,
      initial: filterSelection.value,
    );
    if (result == null) return;
    filterSelection.value = result;
    final status = result['status'] ?? {};
    if (status.contains('unread')) {
      filter.value = MessagesFilter.unread;
    } else {
      filter.value = MessagesFilter.all;
    }
  }

  void onThreadTap(ConversationThread thread) {
    Get.toNamed(AppRoutes.chatDetail, arguments: thread.id);
  }

  void onAddMoreServices() {
    if (Get.isRegistered<MainShellController>()) {
      Get.find<MainShellController>().selectTab(MainTab.services.index);
    }
  }
}
