# Requirements traceability

The table maps functional and nonfunctional acceptance in [software-requirements](software-requirements.md) to implementation and test IDs from [test-plan](test-plan.md). Evidence/status is maintained in [test-results](test-results.md); defect status is maintained in [defect-register](defect-register.md). Source references are repository-relative module/class names within the PR.

| Requirement | Android / iOS implementation | Test IDs and linked defect |
|---|---|---|
| FR-01 | MainActivity discovery / PrinterDiscovery & PrintDesk | T01, T26 |
| FR-02 | MainActivity, Secrets / LocalStore, PrintDesk | T02, T21 |
| FR-03 | Transport, DirectPrinter / IPPClient, SocketPrint | T03, T22, T27, T32 |
| FR-04 | JobOptions, MainActivity / PDFLayout, Sheet, Raster, PrintDesk | T04, T05 |
| FR-05 | Transport, MainActivity, Brother, StandardRaster / Raster, IPPClient, PrintDriver.cpp | T05–T09, T26, T33; QA-01, QA-02 |
| FR-06 | IppJobs, Transport, MainActivity / LivePrinterQueue, IPP, PrintDesk | T07, T08, T24, T25, T33, T35; QA-01, QA-02, QA-04 |
| FR-07 | ScanActivity / DocumentScanner | T10, T29 |
| FR-08 | ScanActivity / DocumentScanner, ScanLibraryView | T11, T29 |
| FR-09 | OCRActivity, TextPdf, ScanActivity / OCRDesk, SearchablePDF, ScanLibraryView | T12, T30 |
| FR-10 | PDFToolsActivity, TextPdf / PDFDesk | T13, T28, T34; QA-03 |
| FR-11 | DocumentToolsActivity, BatchActivity / ConversionDesk, BatchImageDesk | T13, T14, T36 |
| FR-12 | TextPdf, PDFToolsActivity, BatchActivity / PDFCompressionView, BatchImageDesk | T15, T28, T34, T36 |
| FR-13 | MainActivity, ScanActivity, SAF / LocalStore, ScanLibraryView, ShareController | T16, T31 |
| FR-14 | MainActivity, activity controls, pastel.xml / PrintDesk, PastelTheme | T17, T20 |
| FR-15 | MainActivity, Transport / PrintDesk, IPPClient | T18, T27 |
| NFR-01/02 | Secrets, Transport, manifest, OCR assets / LocalStore, IPPClient, project.yml | T17, T18, T27, T33, T37; QA-01 |
| NFR-03/04 | Document activities, JobOptions, RasterPdf, TextPdf / Raster, tool views | T07, T19, T28, T31, T34, T36, T38; QA-02, QA-03 |
| NFR-05 | native layouts / SwiftUI and VisionKit | T20 |
| NFR-06 | tests, ios/Tests, Android instrumentation, workflows | T23, T33–T38 |
| NFR-07 | build.gradle, project.yml, check-ipa.py, workflows | T21, T23 |
| NFR-08 | DriverCatalog, PrintDriver, transport adapters | T03, T05, T09, T22, T26, T32 |

T33–T38 expand the original T01–T32 IDs; see [test plan](test-plan.md) for procedures. A source reference alone is not a Passed test.
