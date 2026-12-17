# Testing and distribution

## Update a phone

Keep the old app installed. Note the working printer settings first, with the password hidden. Sign in to GitHub in the browser for Actions downloads. Pick the newest successful run for the desired platform.

- On iPhone, extract the PrintConf-unsigned ZIP in Files. Connect to AltServer using Wi-Fi sync or USB. Open AltStore Classic, select My Apps, tap + and choose the IPA using the same Apple ID. Refresh renews the old signature. Keep the Share extension if you have a spare App ID and want its separate print screen. Otherwise use Open In or choose the file inside the main app. Look under Jobs → About to check the version.
- On Android, open [Android Actions](https://github.com/mbaniya/Wifi-Printer/actions/workflows/android.yml), select a successful run, scroll to **Artifacts**, extract **WiFi-Printer-Android-development** and tap **app-debug.apk**. Development signing keys may change across runs. A mismatched key prevents upgrading in place. Do not uninstall without recording the settings you need.
- Open the saved printer, confirm any unencrypted connection on trusted Wi-Fi, check the driver and try one page. No password is bundled with the app.

## Maintainers

The default GitHub Pages branch setup uses the repository root and redirects to docs/. Publishing directly from docs/ also works. The manual Pages workflow for an Actions-based site generates the AltStore feed from actual IPA release assets. For branch publishing, generate the feed locally using the GitHub CLI and commit the result under docs/ after publication. Set GITHUB_REPOSITORY to mbaniya/Wifi-Printer and adjust the generated icon URLs for the docs/ directory when using root hosting. Include the camera and local network usage descriptions in the feed.

For stable Android upgrades, create and back up one long-lived release keystore offline. Configure ANDROID_KEYSTORE_BASE64, ANDROID_STORE_PASSWORD, ANDROID_KEY_ALIAS and ANDROID_KEY_PASSWORD in GitHub Actions secrets. Never commit the keystore or secrets. The signed release workflow is manual.

Before a store submission, test physical output on representative printers, review the privacy disclosures, permissions and licensing, and sign with the publisher’s own accounts. An unsigned IPA requires personal signing. App Store, Play Store and F-Droid submissions remain separate steps.
