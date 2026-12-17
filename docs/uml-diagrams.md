# WiFi Printer — UML diagrams
Version 1.0 | Proposed
## Use cases
```mermaid
flowchart LR
 U((User)) --> P[Discover and manage printers]
 U --> J[Preview print monitor cancel]
 U --> S[Scan crop enhance export]
 U --> F[Convert compress merge split reorder]
 U --> L[Library and settings]
```
## Class model
```mermaid
classDiagram
 class PrinterProfile {
 UUID id
 String driver
 String credentialRef
 }
 class PrintJob {
 UUID id
 String status
 String remoteJobId
 }
 class Document {
 UUID id
 String localURI
 String mimeType
 }
 class ScanSession
 class ScanPage
 class PrintCoordinator {
 validate()
 encode()
 submitOnce()
 cancel()
 }
 class DocumentTools {
 convert()
 compress()
 merge()
 split()
 reorder()
 }
 PrinterProfile "1" --> "*" PrintJob
 PrintCoordinator --> PrinterProfile
 PrintCoordinator --> PrintJob
 PrintCoordinator --> Document
 ScanSession "1" *-- "*" ScanPage
 ScanSession --> Document
 DocumentTools --> Document
```
## Print sequence
```mermaid
sequenceDiagram
 actor User
 participant UI
 participant Coordinator
 participant Driver
 participant Printer
 User->>UI: Select file and printer
 UI->>Coordinator: Validate configuration
 Coordinator->>Printer: Query capabilities
 Printer-->>Coordinator: Attributes
 Coordinator->>Driver: Encode and validate
 Driver-->>Coordinator: Payload
 Coordinator-->>UI: Preview and confirmation
 User->>UI: Confirm
 UI->>Coordinator: Submit once
 Coordinator->>Printer: Print request
 Printer-->>Coordinator: Job ID or error
 Coordinator-->>UI: Report outcome
 opt Cancellation supported
 User->>UI: Cancel
 Coordinator->>Printer: Cancel request
 end
```
