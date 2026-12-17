# PrintConf

An experimental iOS 17+ client for a Brother DCP-1510 connected to a router's USB print server. It renders documents on the phone using Core Graphics and brlaser and sends them to a CUPS queue over IPP 1.1. A desktop print service is unnecessary during printing. Android and scanning are outside this release.

## Install a development build

Open [Build PrintConf](https://github.com/mbaniya/Print-conf/actions/workflows/ios.yml). A successful app build publishes the PrintConf-unsigned artifact. Sign in to GitHub, download the artifact and extract the ZIP. The IPA requires your own signing and provisioning before iOS can launch it. For Windows, see [AltStore Classic setup](https://faq.altstore.io/altstore-classic/how-to-install-altstore-windows) and [refreshing apps](https://faq.altstore.io/altstore-classic/your-altstore). Free personal signing needs regular renewal. Never send Apple credentials to this repository or its maintainers.

Alternatively, on macOS install Xcode and XcodeGen, run `cd ios && xcodegen generate`, open PrintConf.xcodeproj, select your signing team and a unique bundle ID and run on your phone.

## First sheet

1. Connect to your private Wi-Fi and grant local network access. Check the host, port 631 and complete /printers/queue-name path. Edit the protocol before entering credentials. Changing the endpoint clears credentials and trust settings.
2. Use IPPS when available. By default iOS verifies the certificate. Only use a certificate pin when you independently verified the full SHA-256 fingerprint for that server. A matching explicit pin replaces system trust checks. A displayed fingerprint alone cannot establish identity.
3. For older routers with only plain IPP, select IPP and explicitly accept the risk on a trusted private LAN. Anyone able to observe that traffic could read the document and Basic credentials. Use a unique printer-only password. The app keeps login details in memory. The endpoint and preferences persist locally.
4. Enter the printer-sharing login. Start with automatic Basic/Digest. Preemptive Basic sends credentials with the first request and is intended for servers that omit an authentication challenge.
5. Check connection to read the queue attributes. Validate print settings checks a separate IPP operation. Some embedded servers lack validation. A successful query alone does not establish permission to print.
6. Send one built-in test sheet at 300 dpi. If the server reports unsupported format, try CUPS raw instead of Binary. If it supplies a job ID, refresh job status. Check the actual output before resubmitting an uncertain job.
7. Choose a PDF or still image from Files. The app prints all pages, one copy, single-sided, in monochrome. Limits are 20 pages, 32 MB input and approximately 48 MB encoded. Choose A4 or US Letter and 300 or 600 dpi. Use 300 dpi for lower memory use.

## Validation and source

Run `bash tests/test-driver.sh` with C++14 and Python 3. It compares two decoded pages byte-for-byte with the input raster. Run `swift test --package-path ios` on macOS for protocol tests. These checks cannot establish physical printer or router compatibility. Real device verification is pending. Do not post passwords, personal documents or signing material in issues.

GPL-2.0-or-later. See LICENSE. The encoder under ios/Driver/brlaser, tests/brdecode.cc and docs/brlaser.drv.in are from [Peter De Wachter’s brlaser](https://github.com/pdewacht/brlaser/tree/2a49e3287c70c254e7e3ac9dabe9d6a07218c3fa). PrintConf adapted job.h to accept a capturing row callback. The driver can be reused in the later Android client.
