import 'package:get/get.dart';
import 'package:anbucheck/app/domain/repositories/self_care_repository.dart';
import 'package:anbucheck/app/domain/usecases/self_care_usecases.dart';
import 'package:anbucheck/app/modules/self_care_edit/controllers/self_care_edit_controller.dart';

class SelfCareEditBinding implements Bindings {
  @override
  void dependencies() {
    Get.lazyPut<SelfCareEditController>(() {
      final repository = Get.find<SelfCareRepository>();
      return SelfCareEditController(
        load: GetSelfCareUseCase(repository),
        save: SaveSelfCareUseCase(repository),
        preview: PreviewSelfCareUseCase(repository),
        testEmail: SendTestEmailUseCase(repository),
        pause: PauseSelfCareUseCase(repository),
        resume: ResumeSelfCareUseCase(repository),
        stop: StopSelfCareUseCase(repository),
        sendCode: SendEmailCodeUseCase(repository),
        confirmCode: ConfirmEmailCodeUseCase(repository),
        checkEmail: CheckEmailDomainUseCase(repository),
      );
    });
  }
}
