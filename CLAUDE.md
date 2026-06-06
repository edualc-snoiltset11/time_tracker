# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

Time Tracker is a cross-platform Flutter desktop/mobile app for freelancers and small teams: it manages clients, projects, todos, time entries, and expenses, and generates PDF invoices. A single Dart codebase targets Android, iOS, Windows, macOS, Linux, and web (platform runner directories are committed for each).

## Commands

```sh
flutter pub get                  # Install dependencies
dart run build_runner build      # Generate Drift code (database.g.dart) — REQUIRED after editing database.dart
dart run build_runner build --delete-conflicting-outputs  # Use when codegen complains about stale outputs
dart run build_runner watch      # Regenerate on file changes during active DB development
flutter run                      # Run the app (pass -d <device> to choose target, e.g. -d linux, -d chrome)
flutter analyze                  # Static analysis / lints (config in analysis_options.yaml)
flutter test                     # Run all tests
flutter test test/widget_test.dart --name "smoke test"  # Run a single test by name
```

The app will not compile until `dart run build_runner build` has produced `lib/database/database.g.dart`. This generated file IS committed to the repo, so a fresh checkout builds without codegen, but it must be regenerated whenever `database.dart` changes.

## Architecture

**Single-database, reactive-UI design.** There is no service/repository layer — screens talk to the Drift database directly.

- **`lib/main.dart`** wires up a single `Provider<AppDatabase>` at the app root and disposes it on teardown. Every screen reads the same instance via `Provider.of<AppDatabase>(context)`. The app is dark-themed (deep purple seed) with `MainScreen` as home.

- **`lib/database/database.dart`** is the heart of the app — it defines all 7 Drift tables (`Clients`, `Projects`, `TimeEntries`, `Expenses`, `Invoices`, `Todos`, `CompanySettings`) and the `AppDatabase` class. The SQLite file lives at `app_tracker.sqlite` in the application support directory. Relationships use foreign keys with `onDelete: KeyAction.cascade` (e.g. deleting a Client cascades to its Projects, TimeEntries, etc.).

- **`lib/database/database.g.dart`** is generated — never edit it by hand. Drift produces a data class (e.g. `TimeEntry`) and a `Companion` (e.g. `TimeEntriesCompanion`) for each table.

- **`lib/screens/main_screen.dart`** is the navigation shell: a `BottomNavigationBar` switching between 8 screens by index (Tasks/Home, Tracker, Projects, Clients, Expenses, Invoices, Reports, Settings). Each feature lives in its own `lib/screens/<feature>/` folder, typically a list screen plus an edit screen/dialog.

- **`lib/utils/pdf_generator.dart`** builds invoice PDFs with the `pdf`/`printing` packages (`generateAndShowInvoice`), pulling letterhead/logo from `CompanySettings`.

- **`lib/models/line_item.dart`** is a plain Dart model, NOT a Drift table. Invoice line items are serialized to JSON and stored in the `Invoices.lineItemsJson` text column via `lineItemsToJson` / `lineItemsFromJson`. This is the only place domain data is stored outside a typed column.

### Data access conventions

- **Reactive reads:** UI that should live-update uses `db.select(db.table).watch()` inside a `StreamBuilder` (see `time_tracker_screen.dart`). Build queries with cascade syntax: `db.select(db.timeEntries)..where(...)..orderBy(...)..limit(...)`.
- **Writes:** use Companions — `db.update(db.timeEntries)..where((t) => t.id.equals(id))).write(TimeEntriesCompanion(field: Value(x)))`, `db.into(...).insert(...)`, and `(db.delete(...)..where(...)).go()`.
- **Provider listen flag:** use `Provider.of<AppDatabase>(context)` (listening) in `build` when the widget rebuilds reactively; use `Provider.of<AppDatabase>(context, listen: false)` inside callbacks/event handlers and `initState`.
- **Drift import clash:** Drift's `Column` collides with Flutter's, so DB-using widget files import with `import 'package:drift/drift.dart' hide Column;`.

### Database schema changes (important)

Changing any table requires three coordinated steps:
1. Edit the table in `lib/database/database.dart`.
2. Increment `schemaVersion` in `AppDatabase` and add the corresponding step to the `migration` `onUpgrade` strategy (existing example: adding `timeEntries.isLogged` via `m.addColumn`). Current `schemaVersion` is 3.
3. Run `dart run build_runner build` to regenerate `database.g.dart`.

Skipping the migration step will break existing installs that already have an older SQLite file on disk.

## Testing note

`test/widget_test.dart` is still the default Flutter counter-app template and does **not** match this app (it looks for a counter that doesn't exist), so it will fail if run. Replace or remove it when adding real tests rather than treating it as a baseline.

## Linting

Lints come from `package:flutter_lints/flutter.yaml` (configured in `analysis_options.yaml`); no custom rules are currently enabled. Run `flutter analyze` before committing.
