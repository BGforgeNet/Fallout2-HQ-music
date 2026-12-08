#!/bin/bash

set -xeu -o pipefail

ROOT_DIR="$(pwd)"
EXTRA_DIR="$ROOT_DIR/extra"
BIN_DIR="$EXTRA_DIR/bin"
BUILD_DIR="$EXTRA_DIR/build"

IPSDOC_VERSION="v0.4.0"
IPSDOC_URL="https://github.com/BGforgeNet/ipsdoc/releases/download/${IPSDOC_VERSION}/ipsdoc"
# Versioned names, so a version bump never runs a stale download.
IPSDOC="$BIN_DIR/ipsdoc-$IPSDOC_VERSION"

# Download once, through a temporary name, so an interrupted download is never taken for a complete one.
function fetch() {
    local url="$1"
    local path="$2"
    if [[ ! -f "$path" ]]; then
        mkdir -p "$(dirname "$path")"
        wget -nv -O "$path.part" "$url"
        mv "$path.part" "$path"
    fi
}

fetch "$IPSDOC_URL" "$IPSDOC"
chmod +x "$IPSDOC"

rm -rf "$BUILD_DIR"

# Each package holds the tracks under data/sound/music/, the music_path1 that UPU and RPU set, so it unpacks into the
# game folder as it is and ZAX can install it.
for q in hq lossless_acm lossless_wav lossless_wavpack lossless_flac; do
    music_dir="$BUILD_DIR/$q/data/sound/music"
    mkdir -p "$music_dir"
    if [[ "$q" == lossless_acm ]]; then
        # Lossless ACM, built from the wav set: the engine's own decoder plays it, so it needs no DirectShow codec.
        for f in lossless_wav/*.wav; do
            name="$(basename "$f" .wav)"
            "$IPSDOC" convert --to acm "$f" "$music_dir/$name.acm"
        done
    else
        for f in "$q"/*; do
            if [[ "$(basename "$f")" != readme.md ]]; then
                ln "$f" "$music_dir/"
            fi
        done
    fi
    # Fallout 1in2's world map asks for 03world.
    for f in "$music_dir"/03wrldmp.*; do
        cp -- "$f" "$music_dir/03world${f##*/03wrldmp}"
    done

    # Fixed names: f2mod.yml names each package, and is read at the release's tag.
    fname="$ROOT_DIR/fallout_music_${q}.zip"
    rm -f "$fname"
    # Only the wav set is uncompressed: the others are compressed already, though flac and wavpack are named .wav
    # for sfall.
    zip_args=(-0)
    if [[ "$q" == lossless_wav ]]; then
        zip_args=()
    fi
    (cd "$BUILD_DIR/$q" && zip -r "${zip_args[@]}" "$fname" data)
done

# Every lossless ACM must decode.
"$IPSDOC" check "$BUILD_DIR/lossless_acm"
