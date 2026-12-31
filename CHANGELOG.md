# Changelog

All notable changes to this project are documented here. Format: [Keep a Changelog](https://keepachangelog.com), versioning: [SemVer](https://semver.org).

## [0.14.0](https://github.com/innominata-ltda/my-sweet-home/compare/v0.12.0...v0.14.0) - 2026-12-31

### Added
- **ds:** expand Momo mascot presence in empty states [#446] (ff11969)
- **app:** add gentle haptics to FAB and celebration overlay [#445] (7d1fe69)
- **app:** apply gentle fade transitions to shell tabs [#444] (d826fbe)
- **app:** add PopScope discard guards to bill and task forms [#438] (c4b046f)
- **app:** migrate last MaterialPageRoute calls to GoRouter [#437] (c343b70)

### Fixed
- **sync:** stop background Google Sign-In prompts and retry loops [#436] (228f95f)

## [0.12.0](https://github.com/innominata-ltda/my-sweet-home/compare/v0.11.0...v0.12.0) - 2026-12-31

### Fixed
- **tasks:** remove hardcoded pt locale fallbacks in week_view [#359] (4c930eb)
- **app:** remove FittedBox scaleDown from text headers [#358] (19a2968)
- **app:** exclude collapsed FAB semantics and 48dp checkbox [#357] (18bd617)
- **app:** improve form IME, decimals, and search ergonomics [#356] (17117cb)
- **app:** pop nested tabs to root and use GoRouter for OCR [#355] (df48703)
- **app:** standardize AppErrorState retry views [#354] (cbfcf5a)
- **app:** add PopScope guards to onboarding and wipe screen [#353] (d486acb)
- **app:** add delete confirmation and fix destructive labels [#352] (4f7f959)

## [0.11.0](https://github.com/innominata-ltda/my-sweet-home/compare/v0.10.0...v0.11.0) - 2026-12-31

### Added
- **core:** add locale-aware money and date formatters [#349] (a3eec52)
- **ds:** add AppSemanticColors theme extension [#344] (22dba1f)

### Fixed
- **app:** fix single-point chart, overspend %, and affordances [#351] (af6cc61)
- **l10n:** move hardcoded strings and DueBillsWidget branch [#348] (c32da54)
- **prices:** remove hardcoded pt locale fallbacks in prices and products [#347] (03ad6a1)
- **l10n:** add activeAppLocalizationsProvider (476bbd0)
- **app:** use ErrorBoundaryScreen in main catch block [#346] (987b7a5)
- **app:** eliminate double padding in stock AppCard [#345] (59913f7)
- **ocr:** use semantic colors in OCR benchmark page [#344] (5c8c385)

### Changed
- **core:** share foldAccents and fix recipe diacritic search [#350] (22e49ca)
- **ds:** adopt AppLoading SoftProgressBar and fix extras cards [#346] (3c73c2a)
- **expenses:** remove double padding in budget AppCard [#345] (72effdf)

## [0.10.0](https://github.com/innominata-ltda/my-sweet-home/compare/v0.9.1...v0.10.0) - 2026-12-30

### Fixed
- **app:** read settings repository before awaiting write queue [#342] (0f38366)
- **app:** gate /ocr/benchmark route out of release builds [#341] (134324d)
- **extras:** pass fields map to ValidationFailure [#340] (5bc3282)
- **app:** eliminate build side effects and EconomyController race [#339] (3ecce92)
- **app:** dispose FocusNode, BillHistoryController, and Bonsoir stream [#338] (8fc83c5)
- **tasks:** use CalendarSyncCoordinator.status getter [#337] (101cc7c)
- **app:** add autoDispose to transient providers and update tests [#336] (1864f85)
- **app:** import ShoppingItem in StockScreenContainer [#334] (f2b9d62)

### Performance
- **app:** wire background exporter and optimize product lookup [#343] (0091a81)

### Changed
- **tasks:** move calendar bills Drift query to app root [#335] (5a826d7)
- **app:** delegate purchase and stock routes to containers [#334] (95ee936)

## [0.9.1](https://github.com/innominata-ltda/my-sweet-home/compare/v0.9.0...v0.9.1) - 2026-12-30

### Changed
- **infra:** raise RNF-004 split-APK size limit from 60 MB to 85 MB and validate `android-x64` alongside `android-arm64` in CI [#396] (701fd5b)

## [0.9.0](https://github.com/innominata-ltda/my-sweet-home/compare/v0.8.0...v0.9.0) - 2026-12-30

### Added
- **db:** add bills.recurrence_rule column in schema v9 [#324] (9f6e308)

### Fixed
- **app:** complete onboarding on Customize Momo and reset presets [#333] (c0513d6)
- **core:** implement consistent value equality and hashCode [#332] (670ffca)
- **extras:** avoid duplicate semantics on mascot placeholder [#330] (4433096)
- **tasks:** wire preset reminder hook at app root [#331] (985083d)
- **prices:** fix PricePoint import in sync rebuilder [#329] (a3ffe82)
- **shopping:** wire Market Mode maps and inline quick-add [#328] (b22c33d)
- **ocr:** use AppIcons.camera in LiveCameraPreview [#327] (0c4aa47)
- **recipes:** wire photo store and live stock matching [#326] (5fa2b6a)
- **sync:** null-check l10n in bundle share text [#325] (30694db)
- **core:** preserve RecurrenceRule toString and update v9 test [#324] (d78582a)
- **expenses:** wire forecast and budget alert policies in dashboard [#323] (068f7d7)
- **repo:** run build_runner via flutter pub in make gen [#380] (4a1420c)
- **extras:** convert compatible units and fail on incompatible merge [#322] (6c0a1c0)
- **app:** inject clockProvider and extend Clock in test fakes [#321] (04be6ac)

### Changed
- **tasks:** remove dead task_presets re-export shims [#331] (dbae0a8)

## [0.8.0](https://github.com/innominata-ltda/my-sweet-home/compare/v0.7.1...v0.8.0) - 2026-12-30

### Added
- **ds:** add AppMaskedMoney privacy masking helper [#316] (4fb6505)
- **sync:** add HouseholdKeyDistributor port on member removal [#308] (aef1e8c)
- **backup:** add restore path and SQL identifier guards [#306] (3d8afba)
- **shopping:** wire Market Mode toggle and grouping [#275] (3656fcd)
- **recipes:** wire stock badges and send missing only [#274] (fb896bf)
- **prices:** wire opt-in purchase stock sync toggle [#273] (43d65ed)
- **l10n:** add expensesMoreOptionsTooltip key [#272] (6bbf918)
- **l10n:** add stock quick control strings and errors [#271] (1287467)
- **l10n:** add mascot greeting urgent bills templates [#270] (a363cf6)
- **extras:** add quick stock controls and list shortcut [#241] (70c6f6b)
- **app:** streamline onboarding flow to four interactive steps [#240] (87d7f79)
- **app:** make Momo Dashboard greeting reactive to due bills [#239] (e82b6a2)
- **recipes:** add RecipeStockMatcher domain helper [#243] (e9a4e19)
- **prices:** add SyncPurchaseToStockUseCase [#242] (f77c576)
- **shopping:** add category grouping helper for Market Mode [#244] (eb373da)
- **app:** add Your Home modules hub trigger in Dashboard [#237] (7bf21ba)
- **expenses:** group AppBar actions into labeled overflow menu [#238] (3a1c335)
- **extras:** add one-tap pay with undo on due bills card [#234] (f6f85fa)
- **app:** wire QuickActionFab into MainShellPage [#233] (a3389f6)
- **app:** add explicit light, dark, and system theme mode selector [#236] (ffd8b74)

### Fixed
- **tasks:** enforce transitive sort and dispose celebration overlays [#320] (f930387)
- **app:** remove unused result import in onboarding routine step [#319] (47ab590)
- **recipes:** enforce path containment and isolate photo encoding [#318] (aa4b463)
- **bills:** guard ValueNotifier controllers after dispose [#317] (fc08022)
- **app:** enforce hideValues on dashboard cards and home widgets [#316] (e585ebf)
- **sync:** stop leaking raw errors in sync, tasks, and OCR UI [#315] (f0e7191)
- **tasks:** flatten createBatch transaction to preserve failures [#314] (cbde615)
- **db:** add limit(1) to non-unique getSingleOrNull queries [#313] (54d82c1)
- **tasks:** soft-delete undo batch via TrashPolicy [#312] (f557c4e)
- **products:** filter soft-deletes, archived rows, and alias match [#311] (f119c88)
- **tasks:** paginate calendar pull and harden adapter lifecycle [#310] (ccdba4a)
- **sync:** filter fallback tombstones and propagate transport errors [#309] (61ef2ba)
- **sync:** derive pairing key from real X25519 ECDH secret [#308] (df85dea)
- **backup:** reset Riverpod state after wipe completes [#307] (ef9c108)
- **backup:** check file size pre-read and offload envelope check [#306] (5c7a64b)
- **products:** remove unused imports in dao helpers [#301] (c10067c)
- **ocr:** remove duplicate column_detector import [#289] (53461b4)
- **db:** remove unused trash_policy import in sweep [#285] (66c51b2)
- **shopping:** use distinct icon for Market Mode toggle [#275] (e9f3f85)
- **app:** remove duplicate imports in router.dart [#273] (e888904)
- **app:** add speed dial scrim and Back dismissal in shell [#269] (6ec844b)
- **extras:** localize StockScreen controls and handle errors [#271] (6c8d730)
- **app:** replace dueLabel check with isDueToday flag [#270] (831bbbc)
- **extras:** use clockProvider instead of DateTime.now in StockScreen [#241] (dcdaf86)
- **extras:** localize widget errors and distinct settings icons [#235] (0a21196)

### Changed
- **backup:** share databaseVaultProvider and wire wipe clearers [#307] (eefb072)
- **products:** wire ProductDao to extracted helpers [#301] (14379dd)
- **app:** wire StockScreen callbacks in router.dart [#300] (467529d)
- **repo:** move stock tests to test/features/stock [#299] (b8052a3)
- **repo:** move last 4 fakes to test/fakes and guard lib [#298] (bbb06db)
- **ocr:** wire ItemsParser to extracted helpers [#289] (330a50f)
- **app:** move 3 cross-feature containers to lib/app [#288] (17fe67a)
- **app:** update imports for stock and dashboard moves [#287] (e7d681b)
- **app:** import pure providers from core_providers [#286] (12a84cc)
- **app:** update imports for pure core layer [#285] (cb0d28d)
- **expenses:** import YearMonth from core/time [#284] (5afc966)
- **extras:** move fake repositories to test/fakes [#283] (0e1f0de)
- **extras:** extract _runPaymentAction guard helper [#272] (6f2f6c9)
- **recipes:** remove cross-feature import via PantryStockSnapshot [#243] (757f135)
- **extras:** move SyncPurchaseToStockUseCase to extras domain [#242] (4469916)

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
