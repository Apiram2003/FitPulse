# Authentication UI · M04.7

## Current flow

AUTH01 restores appearance before runApp. AUTH02 Welcome retains the existing
guest and appearance actions. No additional splash or delay is needed.
Solid arrows describe current UI. Dashed arrows require future services.

```mermaid
flowchart TD
  Welcome --> Login
  Welcome --> Registration
  Welcome --> Guest
  Guest --> Restricted[Guest access dialog]
  Restricted --> Login
  Restricted --> Registration
  Login --> Registration
  Login --> Recovery
  Recovery -->|Back| Login
  Login -->|Valid input| Notice[Service disconnected]
  Registration -->|Valid input| Notice
  Recovery -->|Valid input| Notice
  Registration -.-> Auth[Future Firebase Auth]
  Login -.-> Auth
  Auth -.-> Verification[Verification required]
  Verification -.-> Profile[Profile incomplete]
  Profile -.-> Eligible[Eligible account]
  Recovery -.-> Reset[Future neutral recovery response]
```

## Screens and state

- AUTH03 Login uses email and a required unmodified password with a reveal
  toggle. Short existing passwords are allowed. Continue as Guest starts
  the shell or returns to the existing guest session.
- AUTH04 Registration requires nonblank full name, email, eight or more
  password code points, exact confirmation and checkbox acceptance.
  Terms of Service and Privacy Policy (`v1.0`) are bundled offline in
  `lib/features/legal/` and linked from Registration and Guest `More`,
  while live consent persistence remains pending M06.2.
  Back returns to the initiating page.
- AUTH05 Profile Setup derives age from the calendar date picked by the user.
  The eighteenth birthday qualifies. A leap-day birthday advances on March 1
  in non-leap years. Height (cm) and current weight (kg) must be positive
  finite numbers. No medical bounds were added. Gender is optional. Objective,
  experience, activity level, location, workout days and time are required.
  Dropdown choices are provisional UI labels, independent of database fields.
- AUTH06 Email Verification accepts a nullable address through its constructor.
  Only a trusted session should supply the address. Check and resend cannot
  send or verify anything. The verified feedback state is reserved for an
  actual result. No current action selects it.
- AUTH07 Forgot Password validates email and returns to Login. Future recovery
  must avoid disclosing whether an address is registered.

FormValidators handles shared rules including trimmed email format checks.
Passwords are never trimmed. AppTextField and AppButton use Material themes,
Inter, 12 dp corners and 48 dp action targets. AuthForm scrolls with keyboard
insets and brings the first invalid field into view. AuthFormViewModel holds
only presentation feedback through a route-local ChangeNotifierProvider.
LoadingStateWidget and ErrorStateWidget support future pending and error
responses. Valid actions today only present the disconnected message.

Form state lives in the route. The registration password controller is disposed
with the screen. Passwords are obscured initially with suggestions and
autocorrection disabled. No credentials or profile data are logged, persisted
or passed through named route arguments.

## Integration boundary

RouteGuard still denies visitors and guests both protected stages and
personal destinations. Production creates only visitor and guest states.
No authenticated repository or preview bypass exists. Firebase Authentication
must establish identity, supply verified session data and update access after
verification and profile completion. Navigation cannot replace UID ownership
and Firestore Security Rules. Follow approved contracts before persistence.
Store the submitted weight as an initial weight record without duplicating
the authoritative value in the profile.

## Verification

Analysis clean and 83 tests passed. The two visitor route cases for login
and registration now assert Welcome back and Full name. The Sign In and
Create Account cases in more_test.dart check the same real screens because
development notices were removed. They still verify denial after returning.
Added two visitor stage denial cases, five validator tests and seven UI tests.
Isolated widgets cover verification and profile setup without a session.
All five forms were exercised at 320 × 568, 2× text and 200 logical pixels
of simulated keyboard inset in light and dark themes.

The debug APK cold-started on emulator-5554. Android checks covered Welcome,
empty and malformed login, the soft keyboard, password reveal, disconnected
login and recovery, malformed recovery input, short and mismatched registration
passwords, missing consent, guest navigation to both forms, Android Back,
Dark Mode and enlarged login. Light Mode and 1.0 scaling were restored.
The protected stages were exercised only in isolated tests. No Firebase
operations or real policy acceptance were tested. The 18 synthetic evidence
PNGs are outside Git under `%USERPROFILE%\Documents\FitPulse-evidence\M04.7\`.
