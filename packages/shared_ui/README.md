# `shared_ui`

Cross-feature presentation widgets, scopes, and unified document workflows for the Flutter starter template.

## Key Exports

- **Scopes & Gating**: `SessionScope`, `EntitlementsScope`, `QuotaUsageBanner`, `QuotaActionGate`
- **Security & Account**: `AppLockScreen`, `AccountSwitcherSheet`
- **Unified Print, Preview & Export**:
  - `UnifiedPrintHelper.openPreview(context, config: UnifiedPrintConfig(...))`
  - `UnifiedReportPreviewScreen` (adaptive preview stage, layout/paper/font customization sheet, background isolate rendering, bounded preview rows, print/share/thermal/export action bar)
  - `ReportPreviewActionBar`
- **Unified Import**:
  - `UnifiedImportHelper.openImport(context, config: UnifiedImportConfig(...))`
  - `UnifiedImportScreen` (3-step indicator, Excel-style table layout guide with copyable headers, streaming CSV/JSON support, duplicate policy selector, progress & summary report)

## Documentation & Rules

See [docs/document-workflows.md](../../docs/document-workflows.md) for complete integration examples and coding rules.
