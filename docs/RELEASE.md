# Virtual review before signing

Download the two preview artifacts linked in [the review record](MOBILE-REVIEW.md). Sign into GitHub if required. Extract the outer archives separately. No physical device is needed.

## Windows and Android Studio

1. In Device Manager start a fresh Android 15 virtual phone. Keep the existing phone installation untouched.
2. Drag app-debug.apk from the extracted Android-preview folder onto the emulator. Launch WiFi Printer.
3. To open the sample review directly, run the following from the repository in PowerShell. The script targets an emulator only. It uses the existing app if one is installed.

```powershell
.\scripts\review-android.ps1 -Folder "$HOME\Downloads\Android-preview" -Screen Preview
```

## Mac and Xcode

Boot one fresh iPhone in Simulator. With the outer iPhone-preview archive extracted, run the following from the repository.

```bash
bash scripts/review-iphone.sh "$HOME/Downloads/iPhone-preview" Preview
```

Both helpers support Home, Office, Preview, Printers, Settings, History, Setup, Scanner and Crop. Use a fresh virtual device when switching builds. Office and Preview use a demo target. Do not send prints during review. Both helpers start a new app session, so finish unsaved work first.

## Release hold

There is no release version bump. Debug Android packages and Simulator.zip are for isolated testing. They cannot validate a signed in-place upgrade. Only use the matching application identifier, signing identity and a higher build number for later upgrade testing. Verify profile retention and external sharing on signed test devices before distribution.
