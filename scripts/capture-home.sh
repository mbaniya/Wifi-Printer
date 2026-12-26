#!/usr/bin/env bash
set -euo pipefail
mkdir -p previews
# A resumed Activity can be obscured by a launcher error. Require window focus too.
capture_android() {
  local out=$1 focus i
  for i in {1..12}; do
    focus=$(adb shell dumpsys window windows | grep -m1 'mCurrentFocus=' || true)
    if [[ -z $focus ]]; then
      adb shell dumpsys window > "$RUNNER_TEMP/window.txt"
      focus=$(grep -m1 'mCurrentFocus=' "$RUNNER_TEMP/window.txt" || true)
    fi
    echo "Window: $focus"
    case "$focus" in
      *"ANR in com.google.android.apps.nexuslauncher"*|*"ANR in com.android.launcher3"*)
        adb shell am force-stop com.google.android.apps.nexuslauncher || true
        adb shell am force-stop com.android.launcher3 || true
        ;;
      *"Application Not Responding"*|*"Application Error"*|*"ANR in "*) ;;
      *org.wifiprinter.mobile*)
        adb exec-out screencap -p > "$out"
        test -s "$out"
        return
        ;;
    esac
    sleep 2
  done
  adb exec-out screencap -p > previews/rejected-window.png
  echo "App window is obscured, rejecting $out" >&2
  exit 1
}
if [[ $1 == android ]]; then
  adb shell wm size 320x640
  adb shell wm density 160
  adb shell am start -S -W -n org.wifiprinter.mobile/.MainActivity
  sleep 3
  capture_android previews/android-compact.png
  adb shell wm size 1080x2340
  adb shell wm density 420
fi
for mode in light dark large; do
  if [[ $1 == android ]]; then
    night=no
    [[ $mode == dark ]] && night=yes
    adb shell cmd uimode night "$night"
    scale=1.0
    [[ $mode == large ]] && scale=1.5
    adb shell settings put system font_scale "$scale"
    adb shell am start -S -W -n org.wifiprinter.mobile/.MainActivity
    sleep 4
    adb shell dumpsys activity activities > "$RUNNER_TEMP/activity.txt"
    grep -E 'ResumedActivity.*org.wifiprinter.mobile' "$RUNNER_TEMP/activity.txt"
    capture_android "previews/android-$mode.png"
    if [[ $mode != large ]]; then
      for screen in Office Printers Settings Preview Crop History Setup Scanner; do
        adb shell am start -S -W -n org.wifiprinter.mobile/.MainActivity --es review "$screen"
        sleep 2
        capture_android "previews/android-$mode-$screen.png"
        if [[ $screen == Crop ]]; then
          adb shell input swipe 168 540 212 610 3600 &
          drag=$!
          sleep 1
          capture_android "previews/android-$mode-Magnifier.png"
          wait "$drag"
        fi
      done
    fi
  elif [[ $1 == ios ]]; then
    appearance=light
    [[ $mode == dark ]] && appearance=dark
    xcrun simctl ui "$2" appearance "$appearance"
    if [[ $mode == large ]]; then
      xcrun simctl ui "$2" content_size accessibility-large
    fi
    xcrun simctl launch --terminate-running-process "$2" com.mbaniya.PrintConf
    sleep 4
    xcrun simctl spawn "$2" launchctl list | grep -E '^[0-9]+[[:space:]].*com[.]mbaniya[.]PrintConf'
    xcrun simctl io "$2" screenshot "previews/ios-$mode.png"
    if [[ $mode != large ]]; then
      for screen in Office Printers Settings Preview Crop History Setup Scanner; do
        if [[ $screen == Office || $screen == Printers || $screen == Preview ]]; then
          xcrun simctl launch --terminate-running-process "$2" com.mbaniya.PrintConf "Review$screen" -host office.invalid
        else
          xcrun simctl launch --terminate-running-process "$2" com.mbaniya.PrintConf "Review$screen"
        fi
        sleep 3
        xcrun simctl io "$2" screenshot "previews/ios-$mode-$screen.png"
      done
    fi
  else
    exit 2
  fi
  test -s "previews/$1-$mode.png"
done

