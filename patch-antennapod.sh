#!/usr/bin/env bash
set -Eeuo pipefail

trap 'echo "FEHLER in Zeile $LINENO: $BASH_COMMAND" >&2' ERR

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
INPUT_ARG="${1:-$HOME/Apps/antennapod-patch}"
if [[ ! -d "$INPUT_ARG" ]]; then
    echo "Eingabeverzeichnis nicht gefunden: $INPUT_ARG" >&2
    exit 1
fi
INPUT_DIR="$(cd -- "$INPUT_ARG" && pwd)"
WORK_DIR="$INPUT_DIR/.antennapod-patch-work"
TOOLS_DIR="${ANTENNAPOD_TOOLS_DIR:-$WORK_DIR/tools}"
SDK_DIR="$TOOLS_DIR/android-sdk"
PROJECT_DIR="$WORK_DIR/project"
OUTPUT_APK="$INPUT_DIR/AntennaPod-3.13.0-patched.apk"
PROJECT_TARBALL="${ANTENNAPOD_PROJECT_TARBALL:-https://codeload.github.com/AlterWikiApp/Antennapod-3.13.0-Morphe-patch-floating-button-jump-to-end-of-playlist/tar.gz/refs/heads/main}"

for cmd in curl tar gzip unzip grep sed find sort sha256sum mktemp; do
    if ! command -v "$cmd" >/dev/null 2>&1; then
        echo "Benötigtes Basiswerkzeug fehlt: $cmd" >&2
        exit 1
    fi
done

mkdir -p "$WORK_DIR" "$TOOLS_DIR"

download() {
    local url="$1"
    local destination="$2"
    echo "Lade herunter: $url"
    mkdir -p "$(dirname -- "$destination")"
    curl -fL --retry 3 --connect-timeout 20 --output "$destination" "$url"
}

abspath() {
    (cd -- "$(dirname -- "$1")" && printf '%s/%s\n' "$PWD" "$(basename -- "$1")")
}

java_major() {
    "$1" -version 2>&1 | awk -F'"' '/version "/ {print $2; exit}' | awk -F'.' '{print $1}'
}

APK_PATH="${ANTENNAPOD_APK:-$INPUT_DIR/de.danoeh.antennapod_3130095.apk}"
if [[ ! -f "$APK_PATH" ]]; then
    echo "Original-APK nicht gefunden: $APK_PATH" >&2
    echo "Optional: ANTENNAPOD_APK=/pfad/zur/apk setzen." >&2
    exit 1
fi
APK_PATH="$(abspath "$APK_PATH")"

if [[ -n "${ANTENNAPOD_MORPHE_JAR:-}" ]]; then
    MORPHE_JAR="$ANTENNAPOD_MORPHE_JAR"
else
    MORPHE_JAR="$(find "$INPUT_DIR" -maxdepth 1 -type f -name 'morphe-desktop-*-all.jar' | sort -V | tail -1)"
fi
if [[ -z "$MORPHE_JAR" || ! -f "$MORPHE_JAR" ]]; then
    echo "Morphe Desktop JAR nicht gefunden in: $INPUT_DIR" >&2
    echo "Optional: ANTENNAPOD_MORPHE_JAR=/pfad/zur/morphe-desktop.jar setzen." >&2
    exit 1
fi
MORPHE_JAR="$(abspath "$MORPHE_JAR")"

if [[ -n "${JAVA_HOME:-}" && -x "$JAVA_HOME/bin/java" ]]; then
    :
elif command -v java >/dev/null 2>&1 && [[ "$(java_major java)" -ge 21 ]]; then
    unset JAVA_HOME
elif [[ -x "$TOOLS_DIR/jdk-21/bin/java" ]] && [[ "$(java_major "$TOOLS_DIR/jdk-21/bin/java")" -ge 21 ]]; then
    export JAVA_HOME="$TOOLS_DIR/jdk-21"
else
    case "$(uname -m)" in
        x86_64) JDK_ARCH=x64 ;;
        aarch64|arm64) JDK_ARCH=aarch64 ;;
        *) echo "Nicht unterstützte CPU-Architektur: $(uname -m)" >&2; exit 1 ;;
    esac
    download "https://api.adoptium.net/v3/binary/latest/21/ga/linux/$JDK_ARCH/jdk/hotspot/normal/eclipse" "$TOOLS_DIR/jdk21.tar.gz"
    rm -rf "$TOOLS_DIR/jdk-21"
    mkdir -p "$TOOLS_DIR/jdk-21"
    tar -xzf "$TOOLS_DIR/jdk21.tar.gz" -C "$TOOLS_DIR/jdk-21" --strip-components=1
    rm -f "$TOOLS_DIR/jdk21.tar.gz"
    export JAVA_HOME="$TOOLS_DIR/jdk-21"
fi
if [[ -n "${JAVA_HOME:-}" ]]; then
    export PATH="$JAVA_HOME/bin:$PATH"
fi

java -version

if [[ -f "$SCRIPT_DIR/patches/build.gradle.kts" && -f "$SCRIPT_DIR/settings.gradle.kts" ]]; then
    PROJECT_DIR="$SCRIPT_DIR"
elif [[ ! -f "$PROJECT_DIR/patches/build.gradle.kts" ]]; then
    download "$PROJECT_TARBALL" "$WORK_DIR/project.tar.gz"
    rm -rf "$PROJECT_DIR"
    mkdir -p "$PROJECT_DIR"
    tar -xzf "$WORK_DIR/project.tar.gz" -C "$PROJECT_DIR" --strip-components=1
    rm -f "$WORK_DIR/project.tar.gz"
fi

SDKMANAGER="$SDK_DIR/cmdline-tools/latest/bin/sdkmanager"
if [[ ! -x "$SDKMANAGER" ]]; then
    download "https://dl.google.com/android/repository/commandlinetools-linux-11076708_latest.zip" "$TOOLS_DIR/commandlinetools.zip"
    rm -rf "$SDK_DIR/cmdline-tools"
    mkdir -p "$SDK_DIR/cmdline-tools"
    unzip -q "$TOOLS_DIR/commandlinetools.zip" -d "$SDK_DIR/cmdline-tools"
    mv "$SDK_DIR/cmdline-tools/cmdline-tools" "$SDK_DIR/cmdline-tools/latest"
    rm -f "$TOOLS_DIR/commandlinetools.zip"
fi

export ANDROID_HOME="$SDK_DIR"
export ANDROID_SDK_ROOT="$SDK_DIR"
export GRADLE_USER_HOME="$TOOLS_DIR/gradle"

if [[ ! -f "$SDK_DIR/platforms/android-36/android.jar" || ! -x "$SDK_DIR/build-tools/36.0.0/apksigner" ]]; then
    yes | "$SDKMANAGER" --sdk_root="$SDK_DIR" --licenses >/dev/null 2>&1 || true
    "$SDKMANAGER" --sdk_root="$SDK_DIR" "platform-tools" "platforms;android-36" "build-tools;36.0.0"
fi

APKTOOL_JAR="$TOOLS_DIR/apktool-3.0.3.jar"
if [[ ! -f "$APKTOOL_JAR" ]]; then
    download "https://github.com/iBotPeaches/Apktool/releases/download/v3.0.3/apktool_3.0.3.jar" "$APKTOOL_JAR"
fi

ORIGINAL_DECODED="$WORK_DIR/original-decoded"
rm -rf "$ORIGINAL_DECODED"
java -jar "$APKTOOL_JAR" d -f -o "$ORIGINAL_DECODED" "$APK_PATH" >/dev/null
if ! grep -q 'versionName: 3.13.0' "$ORIGINAL_DECODED/apktool.yml" || ! grep -q 'versionCode: 3130095' "$ORIGINAL_DECODED/apktool.yml"; then
    echo "Die APK ist nicht die unterstützte AntennaPod-Version 3.13.0 (3130095)." >&2
    exit 1
fi
sha256sum "$APK_PATH"

(
    cd "$PROJECT_DIR"
    bash ./gradlew buildAndroid --console=plain
)

MPP="$(find "$PROJECT_DIR/patches/build/libs" -maxdepth 1 -type f -name 'patches-*.mpp' | sort -V | tail -1)"
if [[ -z "$MPP" ]]; then
    echo "Patch-Bundle wurde nicht gebaut." >&2
    exit 1
fi

rm -f "$OUTPUT_APK"
MORPHE_DATA_DIR="$WORK_DIR/morphe-data" java -jar "$MORPHE_JAR" patch \
    -p "$MPP" \
    -o "$OUTPUT_APK" \
    --validate \
    "$APK_PATH"

bash "$PROJECT_DIR/verify-patched-apk.sh" "$OUTPUT_APK" "$APKTOOL_JAR"

APKSIGNER="$SDK_DIR/build-tools/36.0.0/apksigner"
if [[ -x "$APKSIGNER" ]]; then
    "$APKSIGNER" verify --min-sdk-version 24 --verbose "$OUTPUT_APK" | grep 'Verified using'
fi

cat <<EOF

Fertig: $OUTPUT_APK
Werkzeuge und Cache: $WORK_DIR

Vor der Installation:
1. AntennaPod-Daten sichern.
2. Die Original-App deinstallieren, da Morphe mit einem anderen Schlüssel signiert.
3. Die gepatchte APK auf Android 7/API 24 oder neuer installieren.
EOF
