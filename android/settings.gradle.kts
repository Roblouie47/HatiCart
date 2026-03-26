pluginManagement {
    val flutterSdkPath =
        run {
            val properties = java.util.Properties()
            val localPropertiesFile = file("local.properties")
            if (localPropertiesFile.exists()) {
                localPropertiesFile.inputStream().use { properties.load(it) }
            }

            val configuredPaths =
                listOfNotNull(
                    properties.getProperty("flutter.sdk"),
                    System.getenv("FLUTTER_ROOT"),
                    "C:/flutter",
                )

            configuredPaths.firstOrNull { path ->
                file("$path/packages/flutter_tools/gradle").exists()
            } ?: error(
                buildString {
                    appendLine("Unable to resolve a valid Flutter SDK for Gradle.")
                    appendLine("Checked:")
                    configuredPaths.forEach { appendLine(" - $it") }
                    append("Expected to find packages/flutter_tools/gradle inside the SDK path.")
                },
            )
        }

    val flutterGradlePath =
        java.io.File(flutterSdkPath, "packages/flutter_tools/gradle")
            .absolutePath
            .replace("\\", "/")

    includeBuild(flutterGradlePath)

    repositories {
        google()
        mavenCentral()
        gradlePluginPortal()
    }
}

plugins {
    id("dev.flutter.flutter-plugin-loader") version "1.0.0"
    id("com.android.application") version "8.11.1" apply false
    id("org.jetbrains.kotlin.android") version "2.2.20" apply false
}

include(":app")
