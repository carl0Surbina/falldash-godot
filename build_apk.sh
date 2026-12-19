#!/bin/bash
set -euo pipefail
source /home/box/toolchain/env.sh
set -a
source /home/box/drop-run-keystore/keystore.env
set +a

export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$DROPRUN_KEYSTORE"
export GODOT_ANDROID_KEYSTORE_RELEASE_USER="$DROPRUN_KEY_ALIAS"
export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD="$DROPRUN_KEYSTORE_PASSWORD"

cd /workspace/falldash-godot
/workspace/godot-tools/Godot_v4.4.1-stable_linux.x86_64 --headless --export-release "Android" /workspace/falldash-godot/falldash-godot-v0.10.1.apk

# Verify signature with apksigner
apksigner verify --verbose /workspace/falldash-godot/falldash-godot-v0.10.1.apk | head -n 12
ls -lh /workspace/falldash-godot/falldash-godot-v0.10.1.apk
