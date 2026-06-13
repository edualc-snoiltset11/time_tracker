# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Overview

Time Tracker is a cross-platform Flutter desktop/mobile app (Android, iOS, Windows, macOS, Linux, web) for freelancers and small teams: client/project management, time tracking, to-dos, expenses, PDF invoicing, and reporting. All data lives in a local SQLite database — there is no backend or network layer.

## Commands

```sh
flutter pub get                  # Install dependencies
dart run build_runner build      # Regenerate Drift code (REQUIRED after editing lib/database/database.dart)
dart run build_runner build --delete-conflicting-outputs   # Use when generation fails on stale outputs
flutter run                      # Run the app (add -d <device> to target a platform)
flutter analyze                  # Static analysis / lint (uses flutter_lints)
flutter test                     # Run all tests
flutter test test/widget_test.dart --plain-name "smoke test"   # Run a single test by name
```

After cloning, `flutter pub get` then `dart run build_runner build` must run before the app compiles, because `database.g.dart` is generated and tracked but goes stale whenever the schema changes.

## Architecture

**State & data flow.** There is no repository/service/ViewModel layer. A single `AppDatabase` instance is provided at the root in `lib/main.dart` via `Provider<AppDatabase>`. Screens obtain it with `Provider.of<AppDatabase>(context)` / `context.read<AppDatabase>()` and **build Drift queries inline** against it. Reactive UI is driven by `StreamBuilder` over Drift `.watch()` streams; writes use `.write()`, `.insert()`, `.delete().go()` with generated `*Companion` objects (e.g. `TimeEntriesCompanion(isLogged: Value(true))`). When adding features, follow this pattern rather than introducing an abstraction layer.

**Database (`lib/database/database.dart`).** Drift defines all tables here; `database.g.dart` is the generated companion code (`part 'database.g.dart'`). Tables: `Clients`, `Projects`, `TimeEntries`, `Expenses`, `Invoices`, `Todos`, `CompanySettings`. Foreign keys use `onDelete: KeyAction.cascade`. The DB file `app_tracker.sqlite` lives in the platform's application support directory.

  - **Schema changes require two coordinated edits:** bump `schemaVersion` and add the corresponding step to `MigrationStrategy.onUpgrade`, then rerun `build_runner`. `onCreate` calls `m.createAll()`; `onUpgrade` currently migrates from v1→v2 by adding `timeEntries.isLogged`. Current version is 3.
  - **Invoice line items are denormalized:** `Invoices.lineItemsJson` stores a JSON-encoded `List<LineItem>`. Use `lineItemsToJson` / `lineItemsFromJson` in `lib/models/line_item.dart` to serialize — there is no LineItems table.

**Navigation (`lib/screens/main_screen.dart`).** `MainScreen` is a `StatefulWidget` holding a fixed `BottomNavigationBar` with 8 destinations whose order is hardcoded in parallel `_screens` and `_titles` lists. Adding a screen means updating both lists plus the nav items. Detail/edit screens (e.g. `EditEntryScreen`) are pushed via `Navigator.push(MaterialPageRoute(...))`, not the bottom nav.

**Screens (`lib/screens/`).** Organized by feature folder (`clients/`, `projects/`, `expenses/`, `invoices/`, `time_tracker/`, `todos/`, `reports/`, `settings/`), each typically with a list screen and an `*_edit_screen.dart`. The home screen is the to-do list.

**PDF invoicing (`lib/utils/pdf_generator.dart`).** `generateAndShowInvoice(...)` builds an A4 invoice with the `pdf`/`printing` packages from an `Invoice`, `Client`, `CompanySetting`, and decoded `List<LineItem>`. The letterhead is conditional on `CompanySettings.showLetterhead`.

**Theme.** A single hardcoded dark theme is defined inline in `MyApp` (`lib/main.dart`) — deep purple seed, dark scaffold. There is no light theme or theme switching.

## Conventions

- Import the project's own files using the package path `package:time_tracker/...`, not relative paths (except sibling files within a feature folder, which use relative imports).
- When importing both `drift/drift.dart` and Flutter material, hide the conflicting symbol: `import 'package:drift/drift.dart' hide Column;`.
- Use `intl` (`DateFormat`, `NumberFormat.simpleCurrency`) for all date and currency formatting; currency comes from `Client.currency`.

## Caveats

- `test/widget_test.dart` is the default Flutter counter-app template and does **not** match this app — it will fail if run. Replace it rather than treating it as a real test.
- `database.g.dart` is committed; never edit it by hand — regenerate via `build_runner`.
