# FitPulse project structure

## Application foundation (M04.1)

- `lib/main.dart` restores appearance before starting FitPulseApp.
- `lib/app.dart` owns the MaterialApp title, theme binding and router.
- `test/widget_test.dart` checks the title and guest entry.

## Implemented in M04.2

The [dependency and asset inventory](../development/dependencies_and_assets.md)
tracks the packages available for future integration. Flutter bundles four
Inter weights and their licence from `assets/fonts/`. The asset test checks
the font manifest and files.

## Implemented in M04.3

- `lib/core/theme/app_colors.dart` defines the brand, theme, module and status colours.
- `lib/core/theme/app_typography.dart` maps Inter roles to Material TextTheme.
- `lib/core/constants/app_dimensions.dart` supplies spacing and component sizes.
- Welcome uses theme tokens and Inter. Tests mirror these directories under
  `test/core/`. See the [design system](../development/design_system.md) for
  contrast limits and typography.

## Implemented in M04.4

`lib/core/theme/app_theme.dart` defines Material themes. Under
`lib/features/settings/`, the Appearance view uses the Provider-supplied
ThemeViewModel which delegates to ThemePreferencesRepository. The Appearance
route opens from Welcome or More. See [theme implementation](../development/theme_implementation.md).

## Implemented in M04.5

`lib/core/widgets/` holds the [nine shared presentation components](../development/reusable_components.md).
Their inputs and callbacks keep storage, network state and authorisation
with the caller. Tests live in `test/core/widgets/`. The isolated preview
in `lib/debug/` has no application entry point since the counter was removed.

## Implemented in M04.6

`lib/core/routes/` contains AppRoutes, AppRouter and RouteGuard.
`features/auth/views/welcome_screen.dart` starts guest navigation.
`features/dashboard/views/main_navigation_screen.dart` owns the five tabs,
including `features/settings/views/more_screen.dart`. See the
[navigation flow and policy](navigation_architecture.md).

## Implemented in M04.7

`lib/core/utils/form_validators.dart` holds reusable rules. Under
`lib/features/auth/`, five new views use a shared form layout in widgets
and a route-local feedback model in viewmodels. See the
[authentication UI](../development/authentication_ui.md) for route restrictions.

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

Firebase Auth
will supply identity for user-owned Firestore paths. Enforce ownership with
rules and gate personal access on email verification and profile completion.
Firestore persistence will support offline work with stable IDs. Show pending
writes separately from confirmed server state.

## Implemented in M05.2

- `lib/main.dart` restores appearance and starts Firebase before runApp.
- `lib/core/services/firebase_initialisation_service.dart` owns SDK readiness
  and checks the default Android app against generated `lib/firebase_options.dart`.
- `lib/app.dart` provides readiness to descendants and renders retry above
  the navigator. The router owns access separately.
- `test/core/firebase_startup_test.dart` injects isolated startup operations.

See [Android integration](../development/firebase_sdk_integration.md) for
native files, package versions, startup flow and verification limits.

## Implemented in M05.3

- `firestore.rules` defines deny-by-default rules and field-level contracts for `users/{uid}` and all 13 personal subcollections.
- `firestore.indexes.json` records planned composite indexes (local only, not deployed in M05.3).
- `firebase.json` adds Firestore rules/indexes and local-only (`127.0.0.1`) emulator bindings while preserving FlutterFire Android configuration.
- `test/security/` holds the isolated `@firebase/rules-unit-testing` suite for `demo-fitpulse`.
- See [Firestore data model](firestore_data_model.md) and [security rules](../development/firestore_security_rules.md).

## Planned testing

Mirror features and shared code under test/ as coverage grows. Unit-test
calculations, ViewModels and repositories with controlled dependencies.
Widget-test rendering, navigation and access restrictions. Use integration_test/
and manual Android checks for complete flows, account changes and offline sync.
