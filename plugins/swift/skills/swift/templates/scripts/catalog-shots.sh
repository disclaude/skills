#!/bin/sh
# Takes a picture of every catalog state in the booted simulator, light and dark. Arguments name the components to
# take, none means all. The app must be built and installed.
set -eu

: "${SIMULATOR:=iPhone 17e}"
: "${BUNDLE_ID:=com.acme.shop.catalog}"
: "${SHOTS:=.build/shots}"

mkdir -p "$SHOTS"
# Without a fixed clock no two runs are the same.
xcrun simctl status_bar "$SIMULATOR" override --time 9:41 --batteryState charged --batteryLevel 100

pictures="$(xcrun simctl launch --console --terminate-running-process "$SIMULATOR" "$BUNDLE_ID" -list YES </dev/null |
    tr -d '\r' | sed -n 's/^picture //p')"
[ -n "$pictures" ] || { echo "the catalog names no picture" >&2; exit 1; }

echo "$pictures" | while read -r component state; do
    case " ${*:-$component} " in *" $component "*) ;; *) continue ;; esac
    for appearance in light dark; do
        # The whole system changes, because a dialog does not follow the appearance of the stage.
        xcrun simctl ui "$SIMULATOR" appearance "$appearance"
        shot="$SHOTS/$component-$state-$appearance.png"
        xcrun simctl launch --terminate-running-process "$SIMULATOR" "$BUNDLE_ID" \
            -component "$component" -state "$state" </dev/null >/dev/null
        # Two equal pictures in a row mean that the view has come to rest.
        previous=""
        tries=0
        while [ "$tries" -lt 20 ]; do
            xcrun simctl io "$SIMULATOR" screenshot "$shot" </dev/null >/dev/null 2>&1
            current="$(shasum "$shot")"
            [ "$current" = "$previous" ] && break
            previous="$current"
            tries=$((tries + 1))
            sleep 1
        done
        [ "$tries" -lt 20 ] || { echo "never came to rest: $shot" >&2; exit 1; }
        echo "$shot"
    done
done
