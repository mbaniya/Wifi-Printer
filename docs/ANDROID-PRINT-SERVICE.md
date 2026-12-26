# Print from Android apps

The system service lists saved IPP and IPPS profiles you enable individually. It does not broadcast your printer on the network. Existing profiles stay private to the app until you opt in.

1. In **Printers**, select or add the queue. Confirm the path and document language using the working profile. Choose Direct PDF only if the queue accepts PDFs. For a legacy Brother queue use the same tested raster driver as in the app.
2. Choose **Edit**. If the queue needs a login, use Remember password. Enable **Show in Android Print** and save. HTTP also needs explicit approval for future unencrypted jobs. Only enable this on a trusted network.
3. In **Settings → Android print service → Open settings**, enable WiFi Printer. Android 13 and newer display the switch status in the app on return.
4. From another app, choose **Print** and select the saved name. Opening the system preview is enough for virtual review. Cancel before submitting.
5. To withdraw a queue, uncheck Show in Android Print and save, or remove the profile. Turning off the system service disables all its queues.

The service uses Android's PDF spool, the saved driver, the shared encoding pipeline and the same submission lock as in-app printing. Configurable sizes are A4, Letter and A5. Limits are 20 input pages, 10 copies, 100 output pages, 32 MB input and 48 MB encoded output. Availability is checked when connecting. Appearance in the picker does not prove the printer is online.

Cancellation stops unsent work before dispatch. Once transfer starts, check the printer queue directly. Android completion here means the IPP endpoint accepted the job. It cannot verify paper output. If delivery is uncertain, check both the physical printer and queue before clearing the warning in WiFi Printer. Never retry automatically.

Sharing or opening one PDF or image is a separate path. It goes to the app's preview without sending. RAW, LPD, USB and Bluetooth stay in the app.
