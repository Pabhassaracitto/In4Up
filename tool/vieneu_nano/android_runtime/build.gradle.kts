plugins { kotlin("jvm") version "2.0.21" }
repositories { mavenCentral() }
dependencies {
    implementation("com.microsoft.onnxruntime:onnxruntime:1.20.0")
    implementation("org.json:json:20240303")
    testImplementation(kotlin("test"))
    testImplementation("junit:junit:4.13.2")
}
kotlin { jvmToolchain(17) }
tasks.test { useJUnit() }
