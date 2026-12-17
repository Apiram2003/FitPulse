# FitPulse project structure

## Application foundation (M04.1)

- `lib/main.dart` restores appearance before starting FitPulseApp.
- `lib/app.dart` owns the MaterialApp title, theme binding and private counter
  page. The counter uses local widget state and is temporary.
- `test/widget_test.dart` checks the title and counter increment.

## Implemented in M04.2

The [dependency and asset inventory](../development/dependencies_and_assets.md)
tracks the packages available for future integration. Flutter bundles four
Inter weights and their licence from `assets/fonts/`. The asset test checks
the font manifest and files.

## Implemented in M04.3

- `lib/core/theme/app_colors.dart` defines the brand, theme, module and status colours.
- `lib/core/theme/app_typography.dart` maps Inter roles to Material TextTheme.
- `lib/core/constants/app_dimensions.dart` supplies spacing and component sizes.
- The counter uses theme tokens and Inter. Tests mirror these directories under
  `test/core/`. See the [design system](../development/design_system.md) for
  contrast limits and typography.

## Implemented in M04.4

`lib/core/theme/app_theme.dart` defines Material themes. Under
`lib/features/settings/`, the Appearance view uses the Provider-supplied
ThemeViewModel which delegates to ThemePreferencesRepository. The standalone
route is temporary until More is implemented. See [theme implementation](../development/theme_implementation.md).

## Implemented in M04.5

`lib/core/widgets/` holds the [nine shared presentation components](../development/reusable_components.md).
Their inputs and callbacks keep storage, network state and authorisation
with the caller. Tests live in `test/core/widgets/`. The isolated preview
in `lib/debug/` is reachable only from the debug counter.

## Planned layout

The target layout includes the implemented constants and theme directories.
Add remaining directories only as real code needs them.

```text
lib/
  core/
    constants/
    theme/
    routes/
    services/
    utils/
    widgets/
  features/
    auth/
    dashboard/
    workout/
    nutrition/
    health/
    goals/
    analytics/
    profile/
    settings/
    sync/
    guest/
```

Within each feature, add views, widgets, viewmodels, models and repositories
as needed. Keep feature-specific widgets beside their views. Put genuinely
shared controls such as confirmation dialogs in core/widgets. Use core/routes
for centralised Navigator routes and access guards.

## Planned dependencies

Views → ViewModels → repository contracts → data through repository implementations.

- Views render state and forward actions. They have no Firebase calls.
- ChangeNotifier ViewModels validate actions and expose loading, result and
  error states. They depend on repository contracts and feature models.
- Repository implementations use data sources, map records to models and
  expose cache and pending-write status. They do not depend on Flutter views.
- Data sources handle SDK calls or local asset reads. Shared infrastructure
  belongs in core/services. Keep models independent of presentation.

At the app root, Provider will supply shared services and repositories.
Scope ViewModels to their consumers and recreate user-scoped state when
accounts change. Bind guest views to local demo data only.

M05 will introduce Firebase according to approved contracts. Firebase Auth
will supply identity for user-owned Firestore paths. Enforce ownership with
rules and gate personal access on email verification and profile completion.
Firestore persistence will support offline work with stable IDs. Show pending
writes separately from confirmed server state.

## Planned testing

Mirror features and shared code under test/ as coverage grows. Unit-test
calculations, ViewModels and repositories with controlled dependencies.
Widget-test rendering, navigation and access restrictions. Use integration_test/
and manual Android checks for complete flows, account changes and offline sync.
