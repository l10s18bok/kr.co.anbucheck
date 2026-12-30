import 'package:get/get.dart';
import 'package:anbucheck/app/modules/splash/bindings/splash_binding.dart';
import 'package:anbucheck/app/modules/splash/views/splash_page.dart';
import 'package:anbucheck/app/modules/permission/bindings/permission_binding.dart';
import 'package:anbucheck/app/modules/permission/views/permission_page.dart';
import 'package:anbucheck/app/modules/onboarding/bindings/onboarding_binding.dart';
import 'package:anbucheck/app/modules/onboarding/views/onboarding_page.dart';
import 'package:anbucheck/app/modules/safety_home/bindings/safety_home_binding.dart';
import 'package:anbucheck/app/modules/safety_home/views/safety_home_page.dart';
import 'package:anbucheck/app/modules/guardian_dashboard/bindings/guardian_dashboard_binding.dart';
import 'package:anbucheck/app/modules/guardian_dashboard/views/guardian_dashboard_page.dart';
import 'package:anbucheck/app/modules/guardian_add_subject/bindings/guardian_add_subject_binding.dart';
import 'package:anbucheck/app/modules/guardian_add_subject/views/guardian_add_subject_page.dart';
import 'package:anbucheck/app/modules/guardian_notifications/bindings/guardian_notifications_binding.dart';
import 'package:anbucheck/app/modules/guardian_notifications/views/guardian_notifications_page.dart';
import 'package:anbucheck/app/modules/guardian_notification_settings/bindings/guardian_notification_settings_binding.dart';
import 'package:anbucheck/app/modules/guardian_notification_settings/views/guardian_notification_settings_page.dart';
import 'package:anbucheck/app/modules/guardian_settings/bindings/guardian_settings_binding.dart';
import 'package:anbucheck/app/modules/guardian_settings/views/guardian_settings_page.dart';
import 'package:anbucheck/app/modules/guardian_connection_management/bindings/guardian_connection_management_binding.dart';
import 'package:anbucheck/app/modules/guardian_connection_management/views/guardian_connection_management_page.dart';
import 'package:anbucheck/app/modules/guardian_emergency_map/bindings/guardian_emergency_map_binding.dart';
import 'package:anbucheck/app/modules/guardian_emergency_map/views/guardian_emergency_map_page.dart';
import 'package:anbucheck/app/modules/self_care_setup/bindings/self_care_setup_binding.dart';
import 'package:anbucheck/app/modules/self_care_setup/views/self_care_setup_page.dart';
import 'package:anbucheck/app/modules/self_care_edit/bindings/self_care_edit_binding.dart';
import 'package:anbucheck/app/modules/self_care_edit/views/self_care_edit_page.dart';

part 'app_routes.dart';

class AppPages {
  AppPages._();

  static final pages = [
    GetPage(
      name: AppRoutes.splash,
      page: () => const SplashPage(),
      binding: SplashBinding(),
      transition: Transition.noTransition,
      transitionDuration: const Duration(seconds: 0),
    ),
    GetPage(
      name: AppRoutes.permission,
      page: () => const PermissionPage(),
      binding: PermissionBinding(),
    ),
    GetPage(
      name: AppRoutes.onboarding,
      page: () => const OnboardingPage(),
      binding: OnboardingBinding(),
    ),
    GetPage(
      name: AppRoutes.safetyHome,
      page: () => const SafetyHomePage(),
      binding: SafetyHomeBinding(),
    ),
    // 하단 탭 네 화면은 전환 효과 없이 바꾼다 — 메뉴가 제자리에 있어야 알약이 튕겨 가는 것이 보인다.
    GetPage(
      name: AppRoutes.guardianDashboard,
      page: () => const GuardianDashboardPage(),
      binding: GuardianDashboardBinding(),
      transition: Transition.noTransition,
      transitionDuration: Duration.zero,
    ),
    GetPage(
      name: AppRoutes.guardianAddSubject,
      page: () => const GuardianAddSubjectPage(),
      binding: GuardianAddSubjectBinding(),
    ),
    GetPage(
      name: AppRoutes.guardianNotifications,
      page: () => const GuardianNotificationsPage(),
      binding: GuardianNotificationsBinding(),
      transition: Transition.noTransition,
      transitionDuration: Duration.zero,
    ),
    GetPage(
      name: AppRoutes.guardianNotificationSettings,
      page: () => const GuardianNotificationSettingsPage(),
      binding: GuardianNotificationSettingsBinding(),
    ),
    GetPage(
      name: AppRoutes.guardianSettings,
      page: () => const GuardianSettingsPage(),
      binding: GuardianSettingsBinding(),
      transition: Transition.noTransition,
      transitionDuration: Duration.zero,
    ),
    GetPage(
      name: AppRoutes.guardianConnectionManagement,
      page: () => const GuardianConnectionManagementPage(),
      binding: GuardianConnectionManagementBinding(),
      transition: Transition.noTransition,
      transitionDuration: Duration.zero,
    ),
    GetPage(
      name: AppRoutes.guardianEmergencyMap,
      page: () => const GuardianEmergencyMapPage(),
      binding: GuardianEmergencyMapBinding(),
    ),
    GetPage(
      name: AppRoutes.selfCareSetup,
      page: () => const SelfCareSetupPage(),
      binding: SelfCareSetupBinding(),
    ),
    GetPage(
      name: AppRoutes.selfCareEdit,
      page: () => const SelfCareEditPage(),
      binding: SelfCareEditBinding(),
    ),
  ];
}
