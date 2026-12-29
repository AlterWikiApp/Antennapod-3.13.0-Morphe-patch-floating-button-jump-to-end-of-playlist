package app.queuefab.patches.shared

import app.morphe.patcher.patch.ApkFileType
import app.morphe.patcher.patch.AppTarget
import app.morphe.patcher.patch.Compatibility

object Constants {
    val COMPATIBILITY_ANTENNAPOD = Compatibility(
        name = "AntennaPod",
        packageName = "de.danoeh.antennapod",
        apkFileType = ApkFileType.APK,
        appIconColor = 0x00695C,
        targets = listOf(
            AppTarget(
                version = "3.13.0",
                minSdk = 23,
            )
        )
    )
}
