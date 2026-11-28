import java.util.Properties
import java.io.FileInputStream

plugins {
    id("com.android.application")
    // START: FlutterFire Configuration
    id("com.google.gms.google-services")
    // END: FlutterFire Configuration
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val keystoreProperties = Properties().apply {
    val keystorePropertiesFile = rootProject.file("key.properties")
    if (keystorePropertiesFile.exists()) {
        load(FileInputStream(keystorePropertiesFile))
    }
}

// local.properties의 MAPS_API_KEY를 AndroidManifest의 ${MAPS_API_KEY} 치환에 사용
val localProperties = Properties().apply {
    val localPropertiesFile = rootProject.file("local.properties")
    if (localPropertiesFile.exists()) {
        load(FileInputStream(localPropertiesFile))
    }
}
val mapsApiKey: String = (localProperties["MAPS_API_KEY"] as String?) ?: ""

// pedometer_2가 Google Fit Local Recording API(Android 10+)를 사용해
// 플러그인 최소 SDK가 29다. 프로젝트 minSdk를 이에 맞춰 상향한다.
val pluginRequiredMinSdk = 29

android {
    namespace = "kr.co.anbucheck.live"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = "28.2.13676358"

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "kr.co.anbucheck.live"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = pluginRequiredMinSdk
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        manifestPlaceholders["MAPS_API_KEY"] = mapsApiKey
    }

    signingConfigs {
        create("release") {
            val storeFilePath = keystoreProperties["storeFile"] as String?
            if (storeFilePath != null) {
                storeFile = file(storeFilePath)
                storePassword = keystoreProperties["storePassword"] as String?
                keyAlias = keystoreProperties["keyAlias"] as String?
                keyPassword = keystoreProperties["keyPassword"] as String?
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("release")
            // release는 이미 R8 코드 셰이커가 적용된다(빌드 산출물 mapping.txt로 확인).
            // 검증된 기존 R8 구성은 그대로 두고, flutter_local_notifications가 Gson
            // TypeToken 시그니처 제거로 깨지는 것만 막는 keep 규칙을 추가한다.
            // (없으면 LocalAlarmService 안전망 로컬 알림이 release에서 cancel/예약로드 실패)
            proguardFiles("proguard-rules.pro")
        }
    }
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
    // [실험] Doze 관통 프로브가 expedited job을 직접 enqueue하기 위해 필요.
    // 버전은 workmanager_android 플러그인과 동일하게 맞춘다(중복 클래스 회피).
    implementation("androidx.work:work-runtime:2.10.2")
    // [Phase 0 스파이크] FCM AndroidConfigV2 — onNotificationReceived()가 이 EAP 버전에만 있다.
    // firebase_messaging 플러그인은 BoM(35.0.0 → 26.0.0)을 쓰므로 아래 force로 앱 전체를 EAP로 맞춘다.
    // BoM 35.0.0의 firebase-common 23.0.0 / installations 20.0.0이 EAP pom의 의존성과 같다(2026-11-28 확인).
    implementation("com.google.firebase:firebase-messaging:26.1.0-eap01")
    // V2HeartbeatSender가 Kotlin에서 직접 걸음수를 읽는다 — pedometer_2 플러그인과 같은 버전.
    implementation("com.google.android.gms:play-services-fitness:21.2.0")
}

configurations.all {
    resolutionStrategy.force("com.google.firebase:firebase-messaging:26.1.0-eap01")
}

flutter {
    source = "../.."
}
