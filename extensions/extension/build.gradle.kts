extension {
    name = "extensions/extension.mpe"
}

android {
    namespace = "app.queuefab.extension"
    compileSdk = 36
}

dependencies {
    compileOnly("androidx.recyclerview:recyclerview:1.4.0")
}

configurations.configureEach {
    exclude(group = "androidx.annotation")
    exclude(group = "org.jetbrains", module = "annotations")
}
