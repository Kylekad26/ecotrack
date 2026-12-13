plugins {
    // 1. Use the version it is forcing
    id("com.android.application") version "8.11.1" apply false
    
    // 2. Use the Kotlin version that corresponds to AGP 8.11+
    id("org.jetbrains.kotlin.android") version "2.2.20" apply false
    
    // 3. Keep this as is
    id("dev.flutter.flutter-gradle-plugin") apply false
    
    // 4. Keep Google Services
    id("com.google.gms.google-services") version "4.4.2" apply false
}

allprojects {
    repositories {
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
