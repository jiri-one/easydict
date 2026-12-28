#!/bin/sh
set -eu
# Xcode's own build does not see the shell's PATH.
export PATH="$PATH:/opt/homebrew/bin:/usr/local/bin"
frameworks="$TARGET_BUILD_DIR/$FRAMEWORKS_FOLDER_PATH"
mkdir -p "$frameworks"

build() {
  cmake -S "$PROJECT_DIR/../$1" -B "$PROJECT_TEMP_DIR/$1" \
    -DCMAKE_BUILD_TYPE=Release -DCMAKE_OSX_ARCHITECTURES="$(echo "$ARCHS" | tr ' ' ';')" \
    -DCMAKE_OSX_DEPLOYMENT_TARGET="$MACOSX_DEPLOYMENT_TARGET"
  cmake --build "$PROJECT_TEMP_DIR/$1" --config Release --parallel
  cp "$PROJECT_TEMP_DIR/$1/$2" "$frameworks/"
  if [ "$CODE_SIGNING_ALLOWED" = YES ]; then
    codesign --force --sign "${EXPANDED_CODE_SIGN_IDENTITY:--}" "$frameworks/$2"
  fi
}

build native libeasydict_speech.dylib
build translator libeasydict_translate.dylib
