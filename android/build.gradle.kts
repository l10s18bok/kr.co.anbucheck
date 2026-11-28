allprojects {
    repositories {
        // [Phase 0 스파이크] FCM AndroidConfigV2 EAP SDK(firebase-messaging:26.1.0-eap01)는
        // 공개 Maven에 없고 zip으로만 배포된다 → android/m2repository (git 미추적).
        // google()보다 먼저 둬야 EAP 버전이 해석된다. 상세: .ref/Android-FCM-v2-정시트리거-체크리스트.md
        maven { url = uri("${rootDir}/m2repository") }
        google()
        mavenCentral()
    }
}

val newBuildDir: Directory =
    rootProject.layout.buildDirectory
        .dir("../../build")
        .get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)
}
subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
