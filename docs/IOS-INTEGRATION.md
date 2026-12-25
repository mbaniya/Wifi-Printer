# iPhone and iPad file handoff

Use Files or Photos → Share → WiFi Printer for one PDF or image up to 32 MB. The share extension opens its own preview and has separate saved printers, history and credentials. Save a queue inside the extension once. Signing must include the extension for this route to appear. Check More in the share sheet.

Files can also open a PDF or image in the main app. This route uses the main app's saved queues. Selecting a document does not submit it.

Apple's Print sheet is a separate route for AirPrint devices. The app cannot register a legacy USB router queue as a global iOS printer. For an unadvertised Brother queue use the app or share extension. A simulator can inspect the app UI but cannot establish that a signed installation has the correct extension entitlements.

For a virtual review, use a Mac with Xcode and one clean booted iPhone Simulator. Extract iPhone-preview and leave Simulator.zip intact. From the checkout run `bash scripts/review-iphone.sh /path/to/iPhone-preview Preview`. Choose Home to explore without a selected profile. A simulator application cannot install on an iPhone.
