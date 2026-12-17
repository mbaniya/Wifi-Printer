# WiFi Printer privacy policy (development preview)

WiFi Printer requires no application account, advertising identifier, analytics or cloud processing. Documents are read and rendered on the user's device and transmitted to the selected local printer or print server. The operating system's system printing service may have its own privacy behavior.

Printer addresses, usernames, settings and job metadata (file name, date, sheet count and status where available) may be stored locally. Documents are not retained as job history. Temporary rendering files are created locally; Android's cache may retain a selected file until replaced or cleared. Password saving is optional: iOS uses device-only Keychain storage; Android uses an Android Keystore AES-GCM key with local encrypted preferences. Never post credentials or documents in public GitHub issues. Clear history and delete saved printer profiles when necessary.

Plain IPP, RAW and LPD are unencrypted; use only on a trusted private network and enable explicit consent. IPPS uses normal certificate verification (iOS can optionally pin an independently verified certificate). Printer discovery uses local network service advertisements. There is no remote telemetry endpoint.

GitHub hosts the public code and release files. Its own privacy terms apply when browsing the website or downloading software. No app account is needed for printing; platform signing or distribution may require an Apple or Google account.

Camera access is optional. The iOS scanner converts the selected pages into a local PDF. Android requests a photo from the chosen camera app and deletes the temporary capture after import. A camera app can have its own retention settings. The iOS Share extension has separate saved printers, credentials and job history. Remove profiles in both places if you use both. Direct Android printing can request access to a selected USB printer or to paired Bluetooth devices. These permissions are not required for Wi-Fi printing.
