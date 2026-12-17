# Navigation and guest access · M04.7

After appearance restoration, FitPulseApp owns one AppRouter for its lifetime.
MaterialApp uses its generator for initial and named routes. Startup always
builds Welcome at / without a splash delay. External initial paths cannot
start a session. Theme changes rebuild MaterialApp without replacing the
router or tab stack.

```mermaid
flowchart TD
  Startup --> Welcome
  Welcome -->|Sign In or Create Account| Forms[Login or registration]
  Forms -->|Forgot Password from Login| Recovery[Recovery form]
  Welcome --> Appearance
  Welcome -->|Continue as Guest| Shell[Guest shell]
  Shell --> Tabs[Home / Workout / Nutrition / Health / More]
  Tabs -->|More| Menu[More menu]
  Menu --> Appearance
  Menu -->|Help or About| Notice[Development notice]
  Menu -->|Restricted choice| Dialog[Guest access dialog]
  Dialog -->|Dismiss or continue| Menu
  Dialog -->|Sign In or Create Account| Forms
  Menu -->|Exit Guest Mode| Welcome
  Tabs -->|Back on Home| Welcome
```

## Routes and policy

AppRoutes holds names and reserved labels. RouteGuard is a pure allowlist.
All arguments are rejected because no current page takes route arguments.
Invalid or unknown paths, including preview paths, get a generic page
without echoing the input. Denials display an access restriction. No personal
screen is registered, even for a policy-eligible user.

| Paths | Allowed by policy | Current destination |
| --- | --- | --- |
| / and /appearance | Public | Welcome and persistent Appearance |
| /main | Guest or eligible | Five tabs, currently entered as a local guest |
| /login, /register, /forgot-password | Public | Local forms only |
| /help, /about | Public | Reserved, development notice |
| /verify-email | Verification required only | Verification UI, isolated tests |
| /profile-setup | Incomplete profile only | Profile UI, isolated tests |
| /profile, /goals, /analytics, /reports, /sync, /reminders | Eligible only | Reserved, guests see a dialog from More |

Unknown states cannot access protected paths. The router creates only visitor
and guest states. Tests exercise the remaining states in isolation. Future
Firebase Auth integration must derive access from the authenticated user,
verification and profile completion. Firestore rules must enforce UID ownership
independently. A navigation check or dialog cannot secure backend data.

## History and accessibility

Guest entry replaces all history. A Material NavigationBar switches a stable
IndexedStack, retaining More's scroll offset without pushing routes. The first
four tabs identify future modules without sample records. More uses scrollable
cards. An account choice in the guest dialog opens the corresponding
[authentication form](../development/authentication_ui.md) without changing access.
Dismissal leaves access unchanged. Appearance saves local preferences.

Back dismisses a dialog or pops a detail screen first. On a secondary tab
it selects Home. On Home it clears guest state and replaces the stack with
Welcome, as does Exit Guest Mode. Back at Welcome follows Android's normal
root behaviour. A cold restart restores appearance only. No guest data,
authentication session or Firebase logout is implemented.

All five labels stay visible. Material supplies selected semantics, tooltips,
focus feedback and a shaped indicator. The bar allows additional height for
enlarged text and retains Flutter's native navigation label scale limit.
Body text follows the system scale. See the design system for contrast.

## M04.6 verification

Analysis was clean and all 69 tests passed. The counter no longer exists,
so five prior cases changed without changing the baseline case count.

- test/widget_test.dart replaces the increment smoke test with Welcome to
  guest Home and checks the initial selection. The startup title test stays.
- test/core/theme/app_typography_test.dart checks Welcome's Inter display
  title and body at 1.0 and 2.0 with guest entry as the 48 dp interaction.
- test/features/settings/theme_test.dart runs the two appearance restoration
  cases through More, verifies the retained tab on back and checks saved
  theme restoration after recreating the app.

Twenty new cases cover the access matrix, route resolution, unknown and
invalid requests, compact navigation, selected semantics, retained scroll,
guest exit, protected paths and all guest choices. The old component preview
has no import, route or button in the application. Release execution, full
keyboard traversal and screen reader testing remain outstanding.

The Android debug build ran on emulator-5554. Screenshots outside Git at
`%USERPROFILE%\Documents\FitPulse-evidence\M04.6\` record Welcome, all
tabs, restriction and cancellation, Appearance, dark restart, Android back,
More scroll retention and explicit exit. At 2.0 scale the labels remained
visible and More could scroll. Light appearance and 1.0 scale were restored.
