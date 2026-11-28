#!/bin/zsh
# Builds Morphe Unlimited signed with the fork's key (app/keystore.jks) and installs it over adb.
#
#   scripts/unlimited-build.sh                 build and install
#   scripts/unlimited-build.sh --set-secrets   also store the key and its passwords as GitHub
#                                              Actions secrets of the fork, for the auto-update workflow
#
# The passwords are asked for here and never written to disk. Set ANDROID_SERIAL to pick a device
# when more than one is connected.
set -euo pipefail

cd "$(dirname "$0")/.."
REPO=sftsang/morphe-manager
KEYSTORE=app/keystore.jks
export JAVA_HOME=${JAVA_HOME_21:-/opt/homebrew/opt/openjdk@21/libexec/openjdk.jdk/Contents/Home}
export ANDROID_HOME=${ANDROID_HOME:-/opt/homebrew/share/android-commandlinetools}
ADB=$ANDROID_HOME/platform-tools/adb
APKSIGNER=$(ls -d $ANDROID_HOME/build-tools/* | sort -V | tail -1)/apksigner

[[ -f $KEYSTORE ]] || { echo "Missing $KEYSTORE"; exit 1; }

read -rs "KEYSTORE_PASSWORD?Keystore password: "; echo
ALIASES=$($JAVA_HOME/bin/keytool -list -keystore $KEYSTORE -storepass "$KEYSTORE_PASSWORD" 2>/dev/null \
    | awk -F, '/PrivateKeyEntry/ {print $1}') || true
[[ -n $ALIASES ]] || { echo "Wrong keystore password, or no key in $KEYSTORE"; exit 1; }
KEYSTORE_ENTRY_ALIAS=${ALIASES%%$'\n'*}  # the first key's name
echo "Key: $KEYSTORE_ENTRY_ALIAS"
read -rs "KEYSTORE_ENTRY_PASSWORD?Key password (Enter if the same as the keystore's): "; echo
KEYSTORE_ENTRY_PASSWORD=${KEYSTORE_ENTRY_PASSWORD:-$KEYSTORE_PASSWORD}
export KEYSTORE_PASSWORD KEYSTORE_ENTRY_ALIAS KEYSTORE_ENTRY_PASSWORD

if [[ ${1:-} == --set-secrets ]]; then
    echo "Storing the signing secrets on $REPO…"
    base64 -i $KEYSTORE | gh secret set KEYSTORE_B64 -R $REPO
    gh secret set KEYSTORE_PASSWORD -R $REPO --body "$KEYSTORE_PASSWORD"
    gh secret set KEYSTORE_ENTRY_ALIAS -R $REPO --body "$KEYSTORE_ENTRY_ALIAS"
    gh secret set KEYSTORE_ENTRY_PASSWORD -R $REPO --body "$KEYSTORE_ENTRY_PASSWORD"
    echo "Paste a fine-grained token for $REPO only, with Contents and Workflows read and write"
    read -rs "PUSH_TOKEN?(Enter to skip): "; echo
    [[ -z $PUSH_TOKEN ]] || gh secret set PUSH_TOKEN -R $REPO --body "$PUSH_TOKEN"
    unset PUSH_TOKEN
fi

export GITHUB_ACTOR=${GITHUB_ACTOR:-$(gh api user -q .login)}
export GITHUB_TOKEN=${GITHUB_TOKEN:-$(gh auth token)}
./gradlew :app:assembleRelease --console=plain -q </dev/null

APK=$(ls app/build/outputs/apk/release/*-release.apk | head -1)
# Refuse an APK not signed with the fork's key, which could not install over Morphe Unlimited
$APKSIGNER verify --print-certs "$APK" | grep -q "CN=Morphe Unlimited" \
    || { echo "$APK is not signed with the Morphe Unlimited key"; exit 1; }
echo "Built $APK"

if ! $ADB get-state >/dev/null 2>&1; then
    echo "No single device connected over adb. Connect one, or set ANDROID_SERIAL, and run:"
    echo "  $ADB install -r $APK"
    exit 0
fi
$ADB install -r "$APK" </dev/null
echo "Installed on $($ADB shell getprop ro.product.model </dev/null)"
