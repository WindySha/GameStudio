# Source this file to choose the key that signs the Android packages. One key signs every
# game, on GitHub and on your own computer, so a new package always installs over an old one.
#
# The key is the first of these that is there:
#   1. GODOT_ANDROID_KEYSTORE_RELEASE_PATH / _USER / _PASSWORD   (a keystore file)
#   2. ANDROID_KEYSTORE_BASE64 / ANDROID_KEYSTORE_USER / ANDROID_KEYSTORE_PASSWORD
#      (the same, with the file base64-encoded: this is how the GitHub secrets arrive)
#   3. ~/.gamestudio/release.keystore, with user and password in ~/.gamestudio/signing.env
#
# Without a key this fails. It never falls back to a debug key: a package signed with
# another key cannot update an installed game, the player would have to uninstall it and
# lose the saved progress.
#
# shellcheck shell=bash

if [ -z "${GODOT_ANDROID_KEYSTORE_RELEASE_PATH:-}" ]; then
	gamestudio_keys="${GAMESTUDIO_KEYS:-$HOME/.gamestudio}"
	if [ -n "${ANDROID_KEYSTORE_BASE64:-}" ]; then
		: "${ANDROID_KEYSTORE_USER:?set ANDROID_KEYSTORE_USER}"
		: "${ANDROID_KEYSTORE_PASSWORD:?set ANDROID_KEYSTORE_PASSWORD}"
		# The caller deletes this folder.
		SIGNING_TMP="$(mktemp -d)"
		printf '%s' "$ANDROID_KEYSTORE_BASE64" | base64 --decode >"$SIGNING_TMP/release.keystore"
		GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$SIGNING_TMP/release.keystore"
	elif [ -f "$gamestudio_keys/release.keystore" ] && [ -f "$gamestudio_keys/signing.env" ]; then
		# shellcheck source=/dev/null
		. "$gamestudio_keys/signing.env"
		GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$gamestudio_keys/release.keystore"
	else
		echo "No Android signing key: see 'Android 签名' in README.md" >&2
		exit 1
	fi
	GODOT_ANDROID_KEYSTORE_RELEASE_USER="$ANDROID_KEYSTORE_USER"
	GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD="$ANDROID_KEYSTORE_PASSWORD"
	unset gamestudio_keys
fi
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH
export GODOT_ANDROID_KEYSTORE_RELEASE_USER
export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD
