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

// AGP 9 / built-in Kotlin (ADR-0004):
// Built-in Kotlin is switched off globally (gradle.properties), because plugins
// such as shared_preferences_android still apply the "kotlin-android" plugin,
// which AGP 9 rejects when built-in Kotlin is on. universal_ble needs built-in
// Kotlin (its build file uses kotlin { } without applying a Kotlin plugin), so
// it is enabled for that module only, right after it applies the Android plugin.
subprojects {
    if (project.name == "universal_ble") {
        pluginManager.withPlugin("com.android.library") {
            apply(plugin = "com.android.built-in-kotlin")
        }
    }
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
