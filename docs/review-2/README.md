# Native review · second pass

The first row in each design comparison is the approved reference. The second row is the emulator or simulator. The sample printer and documents are test data. Nothing was submitted to a printer. The earlier review remains in [the initial comparison](../visual-review/README.md).

## What changed

![Android and iOS print previews](preview.jpg)

The print preview now gives the document its own space, shows the current page with previous and next controls, and pins a blue Print action. The Android job sheet opens the page range editor on demand. The iPhone uses native steppers and an expandable selection list. Both show a three-page document for comparison. The default grayscale iOS preview and sample chart differ from the visual concept.

| Area | Observation |
|---|---|
| Home | The illustrated 2×2 dashboard is retained at normal size. Selected means a printer profile is chosen. The app does not assume online status. |
| Printer management | Edit, test and add actions appear before advanced controls. A real saved list can be empty. The designs contain extra sample printers. |
| Settings | Both systems expose theme, accent and size. Apple's grouped sheet and Android's service status use platform-specific controls. |
| Scan editor | Android's screenshot shows a corner drag. The iOS screenshot shows handles at rest. Neither is evidence of physical edge accuracy. |
| Review scope | These captures are independent launches. Document samples, scanner artwork and printer names are synthetic. Physical output and signed-device handoff remain open. |

## Earlier build above, revised build below

### Android

![Earlier and revised Android screens](android-changes.jpg)

### iPhone

![Earlier and revised iOS screens](ios-changes.jpg)

## Approved reference above, revised build below

### Android light

![Android light](android-light.jpg)

### Android dark

![Android dark](android-dark.jpg)

### iPhone light

![iPhone light](ios-light.jpg)

### iPhone dark

![iPhone dark](ios-dark.jpg)

For test results, workflow links and the hardware hold, see [Mobile review](../MOBILE-REVIEW.md).
