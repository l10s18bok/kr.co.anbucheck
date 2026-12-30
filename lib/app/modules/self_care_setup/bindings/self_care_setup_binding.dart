import 'package:get/get.dart';
import 'package:anbucheck/app/domain/repositories/self_care_repository.dart';
import 'package:anbucheck/app/domain/usecases/self_care_usecases.dart';
import 'package:anbucheck/app/modules/self_care_setup/controllers/self_care_setup_controller.dart';

class SelfCareSetupBinding implements Bindings {
  @override
  void dependencies() {
    Get.lazyPut<SelfCareSetupController>(() {
      final repository = Get.find<SelfCareRepository>();
      return SelfCareSetupController(
        save: SaveSelfCareUseCase(repository),
        draft: SelfCareDraftUseCase(repository),
        preview: PreviewSelfCareUseCase(repository),
        sendCode: SendEmailCodeUseCase(repository),
        confirmCode: ConfirmEmailCodeUseCase(repository),
        checkEmail: CheckEmailDomainUseCase(repository),
      );
    });
  }
}
