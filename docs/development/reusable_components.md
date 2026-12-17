# Shared presentation components · M04.5

The nine components in lib/core/widgets take explicit inputs and callbacks.
They use the current Material 3 theme, Inter and AppDimensions. They own no
application data and start no network operations.

## Controls

- AppButton takes label and nullable onPressed. Choose variant (primary,
  outlined, text or destructive), icon, fullWidth and loading. The caller
  owns progress. Loading retains the label and disables taps. Buttons use
  16 sp semibold text, a 48 dp minimum and 12 dp themed corners.
- AppTextField wraps TextFormField. Supply label and optionally hint,
  controller or initialValue (never both), keyboardType, textInputAction,
  validator, onChanged, onSubmitted, prefixIcon, suffixIcon, unit, maxLength,
  maxLines, readOnly and enabled. Password fields use one line and reserve
  the suffix for the visibility toggle. The caller disposes its controller
  and supplies domain rules and safe validation messages. Errors wrap.
- AppCard takes child and optional title, subtitle and onTap. Only interactive
  cards add InkWell and button semantics. Use descriptive child text.
  Theme corners and internal padding are both 16 dp.

```dart
AppButton(label: 'Save', onPressed: save, loading: saving, fullWidth: true)
AppTextField(label: 'Name', validator: validateName, onChanged: updateDraft)
AppCard(title: 'Preferences', onTap: openAppearance, child: const Text('Appearance'))
```

## States

- LoadingStateWidget accepts an optional message and exposes progress.
- EmptyStateWidget requires icon and title. Optional description and paired
  actionLabel/onAction provide context and a next step.
- ErrorStateWidget takes title, optional message and onRetry. Supply friendly
  copy only. Never pass exceptions, secrets or personal information. Retry
  occurs only on user action. Use a scrollable parent for constrained content.
- SyncStatusIndicator requires status. Supply pendingCount only for pending
  changes when known. Online, offline, syncing, pending, synchronised, error
  and unknown each have text and an icon. Online never implies synchronised.
  The caller must provide verified state. Connectivity and Firestore are pending.

```dart
const LoadingStateWidget(message: 'Loading preferences')
const EmptyStateWidget(icon: Icons.history, title: 'No history')
ErrorStateWidget(title: 'Could not load', onRetry: retry)
const SyncStatusIndicator(status: SyncStatus.unknown)
```

## Decisions

ConfirmationDialog takes title, message, confirmLabel, cancelLabel and
destructive. Only explicit confirmation returns true. Cancel, back and barrier
dismissal return false. GuestAccessDialog.show returns GuestChoice.createAccount,
signIn or continueAsGuest. Dismissal keeps the guest choice. The dialog does
not authenticate or enforce access. Callers must enforce future guards.

```dart
final confirmed = await const ConfirmationDialog(
  title: 'Discard changes?', message: 'Unsaved changes will be lost.',
  confirmLabel: 'Discard', destructive: true,
).show(context);
if (confirmed) discardDraft();
```

Both dialogs scroll including actions. Destructive confirmation uses explicit
wording and a warning icon. Light error fill with white gives 4.83:1 and dark
amber with charcoal 8.26:1. Field boundaries use the existing high-contrast
outlines. Material controls retain focus feedback. See design_system.md.

## Verification

Only the kDebugMode branch of the counter opens lib/debug/component_preview.dart.
Next cycles between controls, states/dialogs and labelled sample statuses.
There is no registered gallery route. The demo string is a local literal.
Feature-specific progress, timer, chart and summary widgets remain planned.

Analysis passed and all 49 tests passed, including 27 existing tests.
Widget tests cover actions, field focus, validation, visibility, semantics,
dialog results and dismissal, plus compact 320 × 480 layouts at 2× in both
themes. Screen reader traversal and release execution were not tested.

On emulator-5554 the debug APK showed light and dark controls, ignored
disabled and loading taps, displayed a validation error and revealed the
demo string. Cancel and Discard returned distinct outcomes. All three guest
choices returned their respective results. Loading, empty, error and seven
sample statuses rendered. Both themes survived cold starts. Enlarged dark
controls and states remained readable. Light mode and 1.0 scaling were restored.

The 19 PNGs under `%USERPROFILE%\Documents\FitPulse-evidence\M04.5\`
include controls-light.png, validation.png, confirmation.png, guest.png,
samples.png, controls-dark.png, large-states.png and restored-light.png.
