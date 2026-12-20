# Changelog

All notable changes to this project are documented here. Format: [Keep a Changelog](https://keepachangelog.com), versioning: [SemVer](https://semver.org).

## [0.7.1](https://github.com/innominata-ltda/my-sweet-home/compare/v0.7.0...v0.7.1) - 2026-12-20

### Fixed
- **shopping:** use granular item mutations to avoid tombstones [#247] (7cfc3df)
- **shopping:** listen to table updates without cross-feature import [#246] (e479b50)
- **sync:** record LAN and remote sync failures in diagnostic log [#248] (83f172c)
- **sync:** use opaque instance id for mDNS self-filtering [#245] (ad5caf9)

## [0.7.0](https://github.com/innominata-ltda/my-sweet-home/compare/v0.6.0...v0.7.0) - 2026-12-19

### Added
- **app:** apply dynamic theme across all Android widget providers [#226] (13c2035)
- **app:** wire household sync notifications into app lifecycle [#224] (8fb3450)
- **core:** localize notification copy and channel metadata [#214] (d433a0b)
- **app:** wire notification tap payloads to router and planners [#213] (76de3a6)
- **sync:** render seven granular domain toggles in areas card [#195] (07698f8)
- **l10n:** add settingsSaveError localization string [#199] (b92ecff)

### Fixed
- **app:** deduplicate widget theme sync and align contract tests [#226] (37c836e)
- **app:** stop sync notification coordinator in provider dispose [#224] (cd15391)
- **core:** use deterministic FNV-1a hash for notification IDs [#210] (415c60d)
- **core:** handle UTC and local time in task reminders [#209] (d28ec13)
- **core:** reschedule task and bill reminders on boot [#212] (c4f45a0)
- **core:** replace debugPrint with FlutterError.reportError [#211] (ca34e54)
- **tasks:** sync task reminders and check permission state [#215] (f1f18b8)
- **core:** check iOS notification permission without prompting [#208] (b716cb0)
- **core:** propagate errors and guard races in settings notifiers [#206] (386cf97)
- **sync:** revert and alert when household switches fail [#198] (2821491)
- **sync:** surface leave household errors in snackbar [#194] (2a5893f)
- **app:** revert and alert on settings save failure [#199] (d6ca56f)
- **sync:** fail closed on pairing and post-join sync errors [#197] (25d2a4f)
- **sync:** surface errors when removing a household member [#196] (48a674c)

### Changed
- **app:** remove unused sync notification coordinator field [#224] (c3ea3a8)

### Documentation
- **repo:** point README workflow badges to main and update test count [#230] (eaa2068)

## [0.6.0](https://github.com/innominata-ltda/my-sweet-home/compare/v0.5.0...v0.6.0) - 2026-12-18

### Added
- **sync:** show live sync status card in household screen [#175] (8b95ba4)
- **app:** add AppLifecycleCoordinator with error isolation [#178] (ad3159c)
- **app:** add secureStorageProvider and wire key stores [#177] (ad7a389)

### Fixed
- **sync:** type error result in concurrent download helper [#175] (731c657)
- **ocr:** avoid platform storage probe when fixture dirs set [#179] (55c7567)
- **sync:** discover members and announce presence in transports [#173] (1009e24)
- **repo:** avoid spurious deletes in recipe and bill upserts [#172] (f1cb288)
- **sync:** make household quick actions responsive below 320dp [#174] (3383241)

### Changed
- **sync:** remove unused app providers import [#179] (5f591d7)
- **app:** delegate MySweetHomeApp lifecycle to coordinator [#178] (dbbca86)
- **tasks:** delegate Calendar auth to GoogleAuthSessionManager [#177] (d75f249)

## [0.5.0](https://github.com/innominata-ltda/my-sweet-home/compare/v0.4.2...v0.5.0) - 2026-12-18

### Added
- **app:** mount CalendarSyncCoordinator and status indicator [#163] (c181d86)
- **sync:** add debounced triggers, echo suppression, and backoff [#162] (b500b92)

### Fixed
- **sync:** use local syncDiagnosticLogProvider [#164] (89305e1)
- **tasks:** persist and reuse calendar_last_sync_at_utc [#163] (5c01aa1)
- **sync:** remove data layer import from HouseholdScreen [#162] (738e995)
- **app:** read app version dynamically via package_info_plus [#161] (a99683e)

### Changed
- **sync:** extract _buildOutboundBatch in LanSyncTransport [#162] (815af79)

## [0.4.2](https://github.com/innominata-ltda/my-sweet-home/compare/v0.4.1...v0.4.2) - 2026-12-06

### Added
- **app:** replace sub-12px font sizes in bills, mascot, sync, and ocr [#153] (e356ea1)
- **app:** raise layout and list item textSize to 13sp-15sp (#152) [#152] (891e5e7)

### Fixed
- **app:** notify ListView data changes after updateAppWidget [#151] (7bb405f)

## [0.4.1](https://github.com/innominata-ltda/my-sweet-home/compare/v0.4.0...v0.4.1) - 2026-12-04

### Added
- **app:** add quick add header buttons to high-use widgets [#137] (d2fbca1)
- **app:** add checklist preview and contract test [#136] (c644e74)
- **app:** add resize breakpoints to summary and recipes widgets [#135] (419bfd7)
- **app:** update stock alert widget layout to ListView [#134] (6c02f94)
- **app:** wire checklist check-off and 40dp widget touch targets [#133] (08c3eb0)

### Fixed
- **app:** bootstrap database and dispatcher in widget background isolate [#132] (1d09505)

## [0.4.0](https://github.com/innominata-ltda/my-sweet-home/compare/v0.3.0...v0.4.0) - 2026-12-02

### Added
- **infra:** add batched flutter test runner [#125] (2ee5d39)

### Performance
- **infra:** wire batched tests, check-fast, and lean deploy check [#125] (742ce16)

## [0.3.0](https://github.com/innominata-ltda/my-sweet-home/compare/v0.2.0...v0.3.0) - 2026-12-02

### Added
- **infra:** add FirstHomeChecklistWidgetProvider and manifest entry [#102] (17d5826)
- **infra:** add FavoriteRecipesWidgetProvider and manifest registration [#101] (5cb043b)
- **infra:** register economy goal Android widget provider [#100] (5b9a1ad)
- **infra:** add StockAlertWidgetProvider and manifest registration [#99] (225d577)
- **infra:** implement MascotMomoWidgetProvider [#98] (cbb2394)
- **infra:** register android shopping list widget provider [#97] (b7c20f6)
- **infra:** register android today tasks widget provider [#96] (a277d21)
- **infra:** add android due bills widget provider [#95] (e5885f9)
- **infra:** register android month balance widget provider [#94] (51c8ced)
- **infra:** register android quick actions widget provider [#93] (202551e)
- **core:** wire post-action widget refresh and dispatcher [#92] (e89d061)

### Fixed
- **infra:** guard GoogleSignInException in Calendar and Drive adapters [#120] (8d8f0ca)
- **infra:** bind recipes tap intent on widget root and overflow [#101] (38e6fec)
- **infra:** bind dashboard tap intent on Mascot Momo root container [#98] (58564c8)
- **infra:** harden quick actions widget layout and contract [#93] (fa16429)
- **expenses:** align fake repository ofMonth calendar bounds [#104] (62089aa)

### Changed
- **app:** expose background handler setter for runtime [#92] (dfaf8f2)

### Documentation
- **repo:** document home screen widget terms in glossary [#92] (2871d66)

## [0.2.0](https://github.com/innominata-ltda/my-sweet-home/compare/v0.1.0...v0.2.0) - 2026-12-02

### Added
- **tasks:** migrate GoogleCalendarAdapter to google_sign_in v7 [#79] (f4aa0e7)

## [Unreleased]

## [0.1.0] - 2026-11-16

### Added
- Personal finance tracking, monthly budgets, fixed bills, and CSV/PDF expense export.
- Shopping lists, pantry stock, price comparison, and on-device receipt OCR.
- Recurring household tasks, local reminders, and Fibonacci retention notifications.
- Encrypted local backup export/restore and peer-to-peer LAN household sync via `mshsync://invite`.
- Clean Architecture foundation with Drift encrypted storage and `make check` quality gate.
- Full English (`app_en.arb`) and Portuguese (`app_pt.arb`) localization parity across presentation screens.

### Fixed
- Backup import file picker accepting `.mshbak` backup files alongside onboarding copy cleanup.
- Distinct icons across economy mode, expenses, and budget screens, plus responsive header layout without button overlap.
