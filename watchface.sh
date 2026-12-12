#!/usr/bin/env nix-shell
#!nix-shell -i bash ./build/default.nix

set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")"

MODE=${1:-test}

garmin() {
    local sdk
    sdk=$(cat "$HOME/.Garmin/ConnectIQ/current-sdk.cfg")

    garmin-run "${sdk%/}/bin/$1" "${@:2}"
}

prepare() {
    [[ -f "$1" && -r "$1" ]] || {
        echo "Missing developer key: $1" >&2
        exit 1
    }

    cp -R --no-preserve=mode "$WATCHFACE_RESOURCES"/. .
    mkdir -p bin
}

case "$MODE" in

    setup|update)
        if [[ "$MODE" == setup ]]; then
            connect-iq-sdk-manager agreement view

            read -rp "Accept Garmin agreement? [y/N] " ACCEPT
            [[ "$ACCEPT" == y ]] || exit 1

            connect-iq-sdk-manager agreement accept
            connect-iq-sdk-manager login
        fi

        connect-iq-sdk-manager sdk set "${2:-*}"
        connect-iq-sdk-manager device download --manifest=manifest.xml --include-fonts
        ;;

    simulator)
        garmin connectiq
        ;;

    test)
        DEVICE=${2:-d2mach1}
        PRG="bin/$DEVICE.prg"

        [[ -f "$PRG" ]] || {
            echo "Missing application: $PRG" >&2
            exit 1
        }

        if ! pgrep -x simulator >/dev/null; then
            garmin connectiq &
        fi

        garmin monkeydo "$PRG" "$DEVICE"
        ;;

    build)
        DEVICE=${2:?Usage: ./watchface.sh build DEVICE KEY}
        KEY=${3:?Usage: ./watchface.sh build DEVICE KEY}

        prepare "$KEY"

        garmin monkeyc -f monkey.jungle -y "$KEY" \
            -d "$DEVICE" -o "bin/$DEVICE.prg"
        ;;

    release)
        KEY=${2:?Usage: ./watchface.sh release KEY}

        prepare "$KEY"

        garmin monkeyc -f monkey.jungle -y "$KEY" \
            -e -r -o bin/WatchFace.iq
        ;;

    *)
        printf '%s\n' \
            "Usage:" \
            "  $0 setup [VERSION]" \
            "  $0 update [VERSION]" \
            "  $0 simulator" \
            "  $0 test [DEVICE]" \
            "  $0 build DEVICE KEY" \
            "  $0 release KEY"
        exit 1
        ;;

esac