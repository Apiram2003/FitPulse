# FitPulse Privacy Policy

**Version:** 1.0

**Developer:** R. Apiram (`apiram0905@gmail.com`)

This Privacy Policy describes how FitPulse handles information across currently implemented features and planned cloud integrations.

## 1. Information We Collect (Planned for Live Accounts)
When authentication and personal tracking are enabled in future milestones, FitPulse is designed to store:
- **Account details:** Name, email address, Firebase UID, terms acceptance version (`1.0`), and server-generated acceptance timestamp.
- **Profile details:** Date of birth, optional gender, height (cm), and fitness preferences.
- **Personal fitness records:** User-entered workout, nutrition, weight, hydration, sleep, and fitness goal records.

Plaintext passwords are never stored in Cloud Firestore.

## 2. Purpose of Processing
Information is used solely to authenticate your account, enforce access controls, display your personal fitness and nutrition records, and calculate informational summaries such as BMI and Daily Goal Progress.

## 3. Current vs. Planned Functionality
Currently, FitPulse stores only your selected Light/Dark theme preference locally on your device and initialises the Firebase SDK. Live registration, sign-in, personal Firestore CRUD, offline personal record sync, profile photo storage, Google Sign-In, AI services, and analytics are not currently active.

## 4. Firebase Services & Local Storage
FitPulse uses Google Firebase Authentication (planned) and Cloud Firestore (provisioned in `asia-south1`, Mumbai). Cloud Firestore uses local device caching for planned offline support. Non-sensitive app preferences (such as theme mode) are stored locally via `SharedPreferences`.

## 5. Guest Mode
Guest Mode operates locally without Firebase Anonymous Authentication and does not read from or write to Cloud Firestore. Any Guest Mode demonstration data remains temporary and local.

## 6. Data Ownership, Security & Limitations
Firestore Security Rules restrict personal collections to the authenticated, email-verified owner with a completed profile. However, no software system guarantees absolute security, and FitPulse does not claim regulatory medical or legal compliance certification. Complete multi-user cache isolation on shared devices and full account deletion remain planned for future milestones.

## 7. Data Retention & Deletion Limitations
When live accounts are enabled, personal data will be retained while your account remains active. Automated in-app account deletion is not yet implemented; you may request deletion of your account and associated personal data via `apiram0905@gmail.com`, and requests will be handled manually until secure automated deletion is implemented. No immediate deletion or fixed timeframe is guaranteed.

## 8. Your Choices
You may use Guest Mode without creating an account or change your Light/Dark appearance preference at any time. Once live accounts are enabled, you may update your profile and fitness records.

## 9. Children's Privacy
FitPulse is intended only for adults aged 18 and older and is not directed at children under 18.

## 10. Policy Updates & Developer Contact
Updates to this Privacy Policy will be published in-app with an updated version number. Developer: R. Apiram. Contact email: `apiram0905@gmail.com`.
