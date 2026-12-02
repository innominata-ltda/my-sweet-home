# Changelog

All notable changes to this project are documented here. Format: [Keep a Changelog](https://keepachangelog.com), versioning: [SemVer](https://semver.org).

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
