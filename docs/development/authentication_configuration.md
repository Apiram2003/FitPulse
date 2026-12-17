# FitPulse Authentication Configuration · M06.1

## Owner-Completed Firebase Console Configuration (`fitpulse-apiram`)

Recorded as **owner-supplied Console screenshot verification** (not programmatic API verification):

- **Firebase Authentication:** Activated.
- **Sign-in Providers:** Email/Password enabled; passwordless email-link sign-in disabled; Google and Anonymous providers not enabled.
- **Initial Users:** Zero registered users.
- **Email Templates (English):** Verification and Password Reset sender names set to `FitPulse`; default sender domain, message content, and action URLs preserved.
- **Pricing Plan:** Spark (no-cost) maintained.
- **Live Email Delivery:** Not yet tested (scheduled for M06.2+).

## Pending Owner Decisions Before Live Registration

1. Confirm official developer contact details for Terms of Service and Privacy Policy (`v1.0`).
2. Confirm data retention statement / deletion timeline for Privacy Policy (`v1.0`).
3. Review Firebase Authentication server-side password policy in Console (minimum length / complexity).
4. Capture/archive the 4 Console screenshots (`email-password-provider-enabled.png`, `authentication-initial-users.png`, `email-verification-template.png`, `password-reset-template.png`) into `%USERPROFILE%\Documents\FitPulse-evidence\M06.1\`.
