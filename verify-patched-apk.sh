#!/bin/bash
set -u

PATCHED_APK="${1:?Usage: $0 <gepatchte.apk> [apktool.jar]}"
APKTOOL_JAR="${2:-}"
if [ -z "$APKTOOL_JAR" ]; then
    for candidate in tools/apktool.jar apktool.jar; do
        [ -f "$candidate" ] && APKTOOL_JAR="$candidate" && break
    done
fi
if [ -z "$APKTOOL_JAR" ] || [ ! -f "$APKTOOL_JAR" ]; then
    echo "FEHLER: apktool.jar nicht gefunden. Als zweites Argument uebergeben."
    exit 2
fi

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
DECODED="$WORK/decoded"

echo "== Decodiere $PATCHED_APK =="
java -jar "$APKTOOL_JAR" d -f -o "$DECODED" "$PATCHED_APK" > /dev/null 2>&1 \
    || { echo "FEHLER: apktool konnte die APK nicht decodieren."; exit 2; }

FAILURES=0
check() {
    local description="$1"; shift
    if "$@" > /dev/null 2>&1; then
        echo "OK  : $description"
    else
        echo "FAIL : $description"
        FAILURES=$((FAILURES + 1))
    fi
}

LAYOUT="$DECODED/res/layout/queue_fragment.xml"
QUEUE_SMALI=$(find "$DECODED" -path "*de/danoeh/antennapod/ui/screen/queue/QueueFragment.smali" | head -1)
CLICK_SMALI=$(find "$DECODED" -path "*app/queuefab/extension/QueueScrollToEndExtension\$1.smali" | head -1)

echo
echo "== Pruefungen =="
check "FAB mit ID queue_scroll_to_end_fab im Queue-Layout" \
    grep -q 'FloatingActionButton[^>]*@id/queue_scroll_to_end_fab' "$LAYOUT"
check "Content-Beschreibung referenziert den String" \
    grep -q 'FloatingActionButton[^>]*contentDescription="@string/queue_scroll_to_end_description"' "$LAYOUT"
check "String in res/values/strings.xml (deutscher Text)" \
    grep -q '<string name="queue_scroll_to_end_description">An Ende der Playlist springen</string>' "$DECODED/res/values/strings.xml"
check "String in res/values-de/strings.xml (deutscher Text)" \
    grep -q '<string name="queue_scroll_to_end_description">An Ende der Playlist springen</string>' "$DECODED/res/values-de/strings.xml"
check "QueueFragment.smali gefunden" \
    test -n "$QUEUE_SMALI"
check "Hook uebergibt dieselbe Register wie return-object (Root-View)" \
    grep -Pzo '(?s)invoke-static \{(\w+)\}, Lapp/queuefab/extension/QueueScrollToEndExtension;->attachToQueueView\(Landroid/view/View;\)V.{0,120}?return-object \1\b' "$QUEUE_SMALI"
check "Extension-Klasse in der APK gemergt" \
    bash -c "find '$DECODED' -path '*app/queuefab/extension/QueueScrollToEndExtension.smali' | grep -q ."
check "Click-Logik mit Leerlisten-Schutz und smoothScrollToPosition" \
    bash -c "test -n '$CLICK_SMALI' && grep -q 'getItemCount' '$CLICK_SMALI' && grep -q 'if-lez' '$CLICK_SMALI' && grep -q 'smoothScrollToPosition' '$CLICK_SMALI'"

echo
if [ "$FAILURES" -eq 0 ]; then
    echo "ALLE PRUEFUNGEN BESTANDEN."
else
    echo "$FAILURES PRUEFUNG(EN) FEHLGESCHLAGEN."
    exit 1
fi
