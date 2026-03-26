allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

val localAppData =
    System.getenv("LOCALAPPDATA")
        ?: "${System.getProperty("user.home")}\\AppData\\Local"
val sharedBuildRoot = java.io.File(localAppData, "HatiCart-build")

rootProject.buildDir = java.io.File(sharedBuildRoot, "root")

subprojects {
    project.buildDir = java.io.File(sharedBuildRoot, project.name)
}
subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(sharedBuildRoot)
}
