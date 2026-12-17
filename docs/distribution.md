# Distribution checklist

1. Repository settings → Pages → Deploy from a branch → main → /docs → Save. This publishes the static site. Alternatively configure Actions Pages deployment.
2. The owner may rename the repository to WiFi-Printer. Update hardcoded links in docs/index.html, README.md and release feed URLs after renaming. GitHub repository redirects generally work but Pages URLs may change.
3. iOS development IPA builds are unsigned. AltStore Classic users still need personal signing and renewal. Publish a stable version and its matching icon, size and actual download URL before populating the AltStore source. The empty source does not advertise an unbuilt release.
4. Android: use a long-lived release keystore and keep a secure offline backup. Configure the signing workflow only after creating these credentials: ANDROID_KEYSTORE_BASE64, ANDROID_STORE_PASSWORD, ANDROID_KEY_ALIAS, ANDROID_KEY_PASSWORD. Never commit them. The standard CI builds are test/unsigned outputs.
5. Confirm test results and physical compatibility before tagging a public release. Apple App Store and Google Play publishing are not enabled by this repository. Review licence terms, store requirements and Android developer verification. Prepare reproducible source-build documentation for F-Droid.
