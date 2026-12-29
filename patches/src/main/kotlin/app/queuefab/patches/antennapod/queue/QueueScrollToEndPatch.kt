package app.queuefab.patches.antennapod.queue

import app.morphe.patcher.extensions.InstructionExtensions.addInstructions
import app.morphe.patcher.patch.patch
import app.morphe.patcher.patch.resourceXml
import app.morphe.patcher.patch.resourceXmlOrNull
import app.queuefab.patches.shared.Constants.COMPATIBILITY_ANTENNAPOD
import com.android.tools.smali.dexlib2.AccessFlags
import com.android.tools.smali.dexlib2.iface.instruction.OneRegisterInstruction

private const val EXTENSION_CLASS = "Lapp/queuefab/extension/QueueScrollToEndExtension;"

private const val FAB_ID_NAME = "queue_scroll_to_end_fab"
private const val DESCRIPTION_STRING_NAME = "queue_scroll_to_end_description"
private const val DESCRIPTION_STRING_TEXT = "An Ende der Playlist springen"

@Suppress("unused")
val queueScrollToEndPatch = patch(
    name = "Scroll to queue end button",
    description = "Adds a floating action button to the queue (playlist) screen that scrolls " +
            "to the last entry. Does nothing when the queue is empty.",
    default = true
) {
    compatibleWith(COMPATIBILITY_ANTENNAPOD)

    extendWith("extensions/extension.mpe")

    execute {
        resourceXml("res/layout/queue_fragment.xml").use { layout ->
            layout.root.appendChild("com.google.android.material.floatingactionbutton.FloatingActionButton") {
                setAttribute("android:id", "@+id/$FAB_ID_NAME")
                setAttribute("android:layout_width", "wrap_content")
                setAttribute("android:layout_height", "wrap_content")
                setAttribute("android:layout_alignParentBottom", "true")
                setAttribute("android:layout_alignParentEnd", "true")
                setAttribute("android:layout_margin", "16dp")
                setAttribute("android:contentDescription", "@string/$DESCRIPTION_STRING_NAME")
                setAttribute("app:srcCompat", "@drawable/ic_arrow_full_down")
                setAttribute("app:backgroundTint", "?attr/colorPrimary")
                setAttribute("app:tint", "?attr/colorOnPrimary")
            }
        }

        resourceXml("res/values/strings.xml").use { strings ->
            strings.root.appendChild("string") {
                setAttribute("name", DESCRIPTION_STRING_NAME)
                text = DESCRIPTION_STRING_TEXT
            }
        }
        resourceXmlOrNull("res/values-de/strings.xml")?.use { strings ->
            strings.root.appendChild("string") {
                setAttribute("name", DESCRIPTION_STRING_NAME)
                text = DESCRIPTION_STRING_TEXT
            }
        }

        val match = QueueFragmentOnCreateViewFingerprint.match()
        val returnMatch = match.instructionMatches.last()
        val returnRegister = returnMatch.getInstruction<OneRegisterInstruction>().registerA

        val method = match.method
        val implementation = method.implementation!!
        val isStatic = AccessFlags.STATIC.isSet(method.accessFlags)
        val parameterRegisterStart = implementation.registerCount -
                method.parameterTypes.size - if (isStatic) 0 else 1
        val registerName = if (returnRegister < parameterRegisterStart) {
            "v$returnRegister"
        } else {
            "p${returnRegister - parameterRegisterStart}"
        }

        method.addInstructions(
            returnMatch.index,
            "invoke-static { $registerName }, $EXTENSION_CLASS->attachToQueueView(Landroid/view/View;)V"
        )
    }
}
