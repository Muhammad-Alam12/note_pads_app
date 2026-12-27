# NotePads Pro

An all-in-one, offline notepad for Android built with Flutter. Notes, voice memos,
sketches, Word-style documents, Excel-style sheets, an expense tracker, a digital
khata (credit ledger) and a habit tracker — with print, PDF, Word and Excel export.

![Screenshots](docs/screenshots.png)

## Features

**Notes & checklists**
- Rich text with a formatting toolbar: bold, italic, underline, strikethrough, H1–H3,
  bullet / numbered / checkbox lists, quotes, code, tables, dividers, date stamp
- Live preview mode (tap checkboxes to tick them), undo / redo, find & replace
- Checklists with drag-to-reorder, progress bar, "move checked to bottom", uncheck all
- Convert note ⇄ checklist, duplicate, pin, favourite, colours, labels, archive, trash with restore
- Grid (masonry) or list view, sort by edited / created / title / colour, full-text search
- Photo attachments (camera or gallery), reminders with notifications
- Lock individual notes with a PIN, word / character count and reading time
- Speech-to-text dictation into any note

**Voice notes** — record with live waveform, pause/resume, playback with seek, ±10 s and
0.75×–2× speed, transcript field with speech-to-text, share the audio file.

**Sketch pad** — finger drawing / handwriting with 8 colours, pen width, eraser, undo/redo,
plain / lined / grid / dotted paper, export to PNG, PDF or print.

**Documents (Word)** — 12 professional templates (meeting minutes, Cornell lecture notes,
project plan, journal, weekly planner, invoice, formal letter / application, CV, recipe,
book summary, shopping list), page view, word count, dictation, export to **PDF (A4/Letter)**,
**Word (.doc)**, TXT, Markdown and **print**.

**Sheets (Excel)** — grid with formula bar, formulas (`SUM`, `AVG`, `MIN`, `MAX`, `COUNT`,
`ROUND`, `ABS`, `SQRT`, `IF`, `+ - * / ^ %`, cell refs and ranges), insert / delete rows and
columns, column width, live column stats, starter templates (budget, marks, inventory,
attendance), **export to .xlsx**, CSV, PDF, print, import CSV.

**Expenses** — income & expenses with categories, payment method (Cash, Bank, Card,
JazzCash, Easypaisa), monthly budget with progress, donut chart by category, 6-month bar
chart, swipe to delete with undo, Excel / PDF reports and print.

**Khata book** — customers & suppliers, "You gave / You got" entries, running balance,
total to get / give, payment reminder message, PDF statement, print, Excel export.

**Habit tracker** — daily check-ins, streaks, 7-day row and 5-week heatmap.

**App** — dashboard with quick create, global search across everything, app lock PIN,
light / dark / system theme, 9 accent colours, text size, currency symbol, JSON backup &
restore. All data stays on the device.

## Build

```bash
flutter pub get
flutter analyze && flutter test
flutter build apk --release --split-per-abi
```

GitHub Actions builds the APKs on every push to `main` and attaches them to a GitHub Release.
