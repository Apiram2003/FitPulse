# Dependencies and assets · M04.2

| Package | Declared | Resolved | Intended use |
| --- | --- | --- | --- |
| provider | ^6.1.6 | 6.1.6 | Supply repositories and expose ChangeNotifier ViewModels |
| shared_preferences | ^2.5.6 | 2.5.6 | Persist non-sensitive settings such as theme preference |
| intl | ^0.20.3 | 0.20.3 | Format dates and numbers for display |

Flutter 3.47.6 and Dart 3.13.5 resolved these together with `flutter pub add`
and `flutter pub get`. The compact dependency tree confirmed the versions.
The lockfile adds 21 indirect packages and requires Flutter 3.44.0 or later.
No overrides or existing package upgrades were needed. Six packages in the
graph have newer releases outside current constraints. App integration is pending.

## Bundled offline

[Inter 4.1](https://github.com/rsms/inter/releases/tag/v4.1) from the Inter
project supplies the static faces in `extras/ttf/` of
[Inter-4.1.zip](https://github.com/rsms/inter/releases/download/v4.1/Inter-4.1.zip).
The archive's LICENSE.txt is included as `assets/fonts/OFL.txt` under the
SIL Open Font License 1.1. Keep it with the fonts when redistributing.

| File under assets/fonts/ | Inter weight |
| --- | --- |
| Inter-Regular.ttf | 400 |
| Inter-Medium.ttf | 500 |
| Inter-SemiBold.ttf | 600 |
| Inter-Bold.ttf | 700 |

Flutter packages the four files through the fonts section of pubspec.yaml
and the licence through assets. No network request is needed. The bundle test
checks manifest mappings, TrueType headers and internal static weights.
Visual typography verification belongs to M04.3.

## Planned

Add images under `assets/images/` and approved reference JSON under
`assets/data/` only when available. Planned data files are
`exercise_library.json`, `food_library.json`, `workout_templates.json` and
`guest_demo_data.json`. Register real files as they arrive.

Firebase Core, Authentication and Cloud Firestore are planned for Firebase
integration. Add charts, notifications, PDF, printing and Google Sign-In
only if required in later authorised milestones.
