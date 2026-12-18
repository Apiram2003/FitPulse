# M08.3 PDF Progress Reports Architecture and Export

## 1. Overview
FitPulse generates local A4 Progress Report PDFs on-device using `pdf` (`3.13.1`), `printing` (`5.15.1`), and `path_provider` (`2.1.7`) with zero external report APIs, zero runtime font downloads, and no new Firestore collections.

## 2. Architecture & Data Flow
- **Data Aggregation**: Reuses `AnalyticsEngine.buildReportData(...)` and `ProgressReportData` from M08.1 (`lib/features/analytics/models/analytics_models.dart`), sourcing records from `WorkoutViewModel`, `NutritionViewModel`, `WeightViewModel`, `WaterViewModel`, `SleepViewModel`, `GoalsViewModel`, and `AuthSessionController`.
- **PDF Generation** ([pdf_report_generator.dart](file:///d:/Projects/FitPulse/lib/features/reports/services/pdf_report_generator.dart)):
  - Loads bundled `assets/fonts/Inter-Regular.ttf`, `Inter-Medium.ttf`, and `Inter-Bold.ttf` via `rootBundle` for offline compatibility.
  - Formats A4 multi-page layout with FitPulse emerald/amber branding, page numbers (`Page X of Y`), account name, selected date range, generation timestamp, data completeness summary, cached-data warning banner (when offline or pending writes exist), workout/nutrition/weight+BMI/water/sleep/goal tables, period comparisons, and health/nutrition/BMI disclaimers.
  - Uses safe filenames (`fitpulse_progress_report_<start>_to_<end>.pdf`) with no email addresses or UIDs.
- **UI & Export** ([progress_reports_screen.dart](file:///d:/Projects/FitPulse/lib/features/reports/views/progress_reports_screen.dart)):
  - Replaces `/reports` placeholder and links from `MoreScreen` and `AnalyticsScreen` AppBar.
  - Supports `7D`, `30D`, `90D`, and validated `Custom` date ranges.
  - Distinguishes `"PDF generated successfully"`, `"PDF saved successfully"` (app documents directory without broad storage permissions), `"Share interface opened"`, and `"Print interface opened"`.
  - Clears temporary in-memory PDF bytes on `dispose` and UID change.

## 3. Guest & Offline Behaviour
- **Guest Mode**: Restricted via `RouteGuard` (`/reports` requires `AccessState.eligible`) and `GuestAccessDialog`.
- **Offline**: Generates PDFs locally from available cached/ViewModel records and embeds an explicit offline/cached-data notice when `isCachedIncomplete` is true.
