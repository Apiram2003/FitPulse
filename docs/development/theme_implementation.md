# Light and Dark appearance · M04.4

## Theme configuration

AppTheme builds two Material 3 themes using AppColors, the bundled Inter
AppTypography text roles and AppDimensions. The seed supplies remaining
Material roles. Explicit overrides set primary actions, surfaces, foregrounds,
outlines and errors. The scaffold uses the appropriate background. App bars
and the temporary counter header request contrasting Android system icons.

The shared builder configures cards, elevated, filled, outlined, text and icon
buttons, fields, floating actions, navigation bars, dialogs, sheets, dividers,
checkboxes, radios, switches, snack bars, chips and progress indicators.
Standard density, padded touch targets and 48 dp button minimums leave room
for touch and scaling. Card corners use 16 dp, buttons 12, fields and chips
8, dialogs and top sheet corners 24.

## Local preference lifecycle

After binding initialization, main awaits ThemeViewModel.load before runApp.
FitPulseApp provides the model through ChangeNotifierProvider. Consumer binds
MaterialApp.themeMode while preserving the counter child. Screen changes use
the active theme immediately. The temporary palette button opens Appearance
through Navigator and will move to More with central navigation later.

ThemePreferencesRepository uses SharedPreferencesAsync to read and write
only light or dark at fitpulse.theme_mode. The preference is local to this
installation. There is no system option, account dependency or network call.
Missing, invalid or unreadable preferences fall back to Light. Changes notify
once, repeated choices avoid duplicate writes, and writes queue in selection
order. A late initial read cannot replace a user selection. A failed write
keeps the in-memory choice and reports a warning on the open Appearance screen.
An interrupted or failed write may leave the previous choice on disk.

## Accessibility

See [contrast calculations](design_system.md). Input boundaries use secondary
text colours against surfaces (7.58 light, 5.72 dark). Focus uses a 2 dp
primary outline (5.48 light, 5.79 dark). Outlined buttons also strengthen
their focus border. Other controls retain Material focus feedback.
Light error text uses red (4.83 on surface, 4.62 on background). Dark error
text uses existing amber (6.83 on surface, 8.26 on background). Keep error
messages explicit. The original red token remains available. Decorative
dividers cannot identify essential boundaries alone. Appearance uses labels,
sun/moon icons, a check mark and selected semantics. This is a targeted
review, with keyboard traversal, screen reader testing and full WCAG review
still outstanding.

## Verification on 17 December 2026

Analysis clean, 27 tests passed including all 13 prior tests. Added four
theme checks and ten settings tests covering storage, failure, ordering,
notification, recreation, navigation, selection and 1.0/2.0 scaling.
The missing preference case used isolated storage. No emulator data was cleared.

Debug APK built with a Java native-access warning. On emulator-5554 the app
opened light. Android reported no active default network during the offline
checks. Dark selection updated immediately, back returned to the counter
and a tap changed zero to one. Dark survived a forced cold start. At 2.0
scale the counter and Appearance stayed readable. Light was reselected and
survived a second forced cold start. No visible error or overflow. Wi-Fi,
mobile data and 1.0 scaling were restored. Other themed controls await
visual checks when their feature screens are built.

Evidence outside Git in `%USERPROFILE%\Documents\FitPulse-evidence\M04.4\`

- light-mode.png, appearance-light-selected.png, appearance-dark-selected.png
- dark-mode.png, counter-dark.png, dark-mode-after-restart.png
- enlarged-text-dark-mode.png, enlarged-appearance.png
- light-reselected.png, light-mode-after-restart.png
