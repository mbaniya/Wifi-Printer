# WiFi Printer — Activity diagrams
Version 1.0 | 2026-12-17
## Print (FR-04–06)
```mermaid
flowchart TD
 A[Select file] --> B[Select printer]
 B --> C[Check capability and driver]
 C --> D{Validated configuration?}
 D -->|No| E[Show configuration error]
 D -->|Yes| F[Preview and options]
 F --> G[Encode and validate payload]
 G --> H{Valid?}
 H -->|No| E
 H -->|Yes| I[Submit once]
 I --> J{Outcome}
 J -->|Confirmed| K[Record completed]
 J -->|Failed or unknown| L[Show status; no automatic retry]
 J -->|Pending| M[Monitor or request cancel]
 M --> J
```
## Printer management (FR-01–03)
```mermaid
flowchart TD
 A[Printers] --> B{Action}
 B -->|Discover| C[Request LAN permission and scan]
 C --> D[Deduplicate and select]
 B -->|Manual or edit| E[Enter configuration]
 D --> E
 E --> F[Validate and check connection]
 F --> G{Valid?}
 G -->|No| E
 G -->|Yes| H[Save profile and secure credential]
 B -->|Delete| I[Confirm deletion]
 I --> J[Remove profile and credential; update default]
 B -->|Default| K[Set selected profile default]
```
## Scan (FR-07–09)
```mermaid
flowchart TD
 A[Camera or gallery] --> B[Detect edges]
 B --> C{Detected?}
 C -->|Yes| D[Auto or manual capture]
 C -->|No| E[Manual capture or full image]
 D --> F[Adjust corners]
 E --> F
 F --> G[Perspective correction and enhancement]
 G --> H[Manage pages]
 H -->|Add page| A
 H -->|Export| I[Choose PDF JPEG or PNG]
 I --> J[Optional OCR for PDF]
 J --> K[Save locally]
 K --> L[Share or print]
```
## File tools (FR-10–12)
```mermaid
flowchart TD
 A[Choose convert merge split reorder or compress] --> B[Select input files]
 B --> C[Validate input and permissions]
 C --> D[Configure and preview]
 D --> E[Process to temporary file]
 E --> F{Success?}
 F -->|No or cancelled| G[Clean temp and preserve originals]
 F -->|Yes| H[Validate output and show actual size]
 H --> I[Save export or share]
```
## Library and settings (FR-13–15)
```mermaid
flowchart TD
 A[Home] --> B[History and library]
 A --> C[Settings]
 B --> D[Open rename share print or delete]
 D --> E{Delete?}
 E -->|Yes| F[Confirm and remove selected local file]
 E -->|No| G[Perform selected action]
 C --> H[Update local preferences]
 C --> I[Export redacted diagnostics]
```
