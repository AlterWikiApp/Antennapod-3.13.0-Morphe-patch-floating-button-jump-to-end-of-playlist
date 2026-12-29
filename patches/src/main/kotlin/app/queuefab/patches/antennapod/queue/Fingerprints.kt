package app.queuefab.patches.antennapod.queue

import app.morphe.patcher.Fingerprint
import app.morphe.patcher.fieldAccess
import app.morphe.patcher.methodCall
import app.morphe.patcher.opcode
import com.android.tools.smali.dexlib2.Opcode

object QueueFragmentOnCreateViewFingerprint : Fingerprint(
    definingClass = "Lde/danoeh/antennapod/ui/screen/queue/QueueFragment;",
    name = "onCreateView",
    isStatic = false,
    returnType = "Landroid/view/View;",
    parameters = listOf(
        "Landroid/view/LayoutInflater;",
        "Landroid/view/ViewGroup;",
        "Landroid/os/Bundle;",
    ),
    filters = listOf(
        fieldAccess(
            opcode = Opcode.SGET,
            definingClass = "Lde/danoeh/antennapod/R\$layout;",
            name = "queue_fragment",
            type = "I",
        ),
        methodCall(
            definingClass = "Landroid/view/LayoutInflater;",
            name = "inflate",
            parameters = listOf("I", "Landroid/view/ViewGroup;", "Z"),
            returnType = "Landroid/view/View;",
        ),
        opcode(Opcode.RETURN_OBJECT),
    )
)
