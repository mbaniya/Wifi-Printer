# WiFi Printer — Additional wireframes
Soft Pastel | screens 17–22 | Proposed
Each screen uses compact typography, accessible scaling, lavender primary actions, white cards on #F7F8FC.
| Screen | Header | Content | Primary action |
|---|---|---|---|
| 17 Library | Your files | Search; file cards with name, size, pages; menu open/rename/share/delete | Import files |
| 18 PDF tools | Choose action | Pastel cards merge, split, reorder, compress | Select PDF |
| 19 Merge | Selected documents | Ordered list, drag handles, remove, add more; total pages | Merge and save |
| 20 Split | Filename and pages | Extract range, split by ranges, every page; validate range | Split and save |
| 21 Reorder | Drag pages | Thumbnail grid with page numbers, drag, remove, undo | Save new PDF |
| 22 Export | File ready | Actual size, page count, save to library, share, print | Done |
Original files unchanged; errors inline; processing progress and cancellation; no network required.
```mermaid
flowchart LR
 H[Home] --> T[PDF tools]
 H --> L[Library]
 T --> M[Merge]
 T --> S[Split]
 T --> R[Reorder]
 M --> E[Export]
 S --> E
 R --> E
 E --> L
```
