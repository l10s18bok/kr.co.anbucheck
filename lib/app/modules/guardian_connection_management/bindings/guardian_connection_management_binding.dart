import 'package:get/get.dart';
import 'package:anbucheck/app/domain/repositories/self_care_repository.dart';
import 'package:anbucheck/app/domain/usecases/self_care_usecases.dart';
import 'package:anbucheck/app/core/services/guardian_subject_service.dart';
import 'package:anbucheck/app/modules/guardian_connection_management/controllers/guardian_connection_management_controller.dart';

class GuardianConnectionManagementBinding implements Bindings {
  @override
  void dependencies() {
    if (!Get.isRegistered<GuardianSubjectService>()) {
      Get.put(GuardianSubjectService(), permanent: true);
    }
    Get.lazyPut<GuardianConnectionManagementController>(
      () => GuardianConnectionManagementController(
        StopSelfCareUseCase(Get.find<SelfCareRepository>()),
      ),
    );
  }
}
