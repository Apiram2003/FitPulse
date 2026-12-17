class LegalSection {
  const LegalSection({required this.heading, required this.body});
  final String heading;
  final String body;
}

class LegalDocument {
  const LegalDocument({
    required this.title,
    required this.version,
    required this.summary,
    required this.sections,
  });

  final String title;
  final String version;
  final String summary;
  final List<LegalSection> sections;
}

abstract final class LegalDocuments {
  static const version = '1.0';

  static const termsOfService = LegalDocument(
    title: 'Terms of Service',
    version: version,
    summary:
        'These Terms of Service govern your use of FitPulse, an individual '
        'university Mobile Application Development coursework project.',
    sections: [
      LegalSection(
        heading: '1. Application Purpose',
        body:
            'FitPulse is an educational Android fitness and nutrition tracking '
            'application created as an individual university coursework project. '
            'It is provided for personal tracking and coursework demonstration.',
      ),
      LegalSection(
        heading: '2. Eligibility and Minimum Age',
        body:
            'You must be at least 18 years old to create an account or use '
            'personal tracking features in FitPulse. Guest Mode is intended '
            'only for viewing local demonstration screens and sample data.',
      ),
      LegalSection(
        heading: '3. Account Responsibilities',
        body:
            'When account registration is enabled, you are responsible for '
            'providing accurate account details, verifying your email address, '
            'and keeping your login credentials confidential. You must not '
            'share your account or attempt to access another user\'s data.',
      ),
      LegalSection(
        heading: '4. Acceptable Use',
        body:
            'You agree to use FitPulse lawfully and only for personal fitness, '
            'nutrition, hydration, sleep, and goal tracking. You must not '
            'attempt to bypass security rules, probe unauthorised paths, '
            'disrupt backend services, or submit harmful or misleading data.',
      ),
      LegalSection(
        heading: '5. Personal Tracking & Health Disclaimer',
        body:
            'FitPulse is not a medical device and does not provide medical '
            'advice, diagnosis, or treatment. Body Mass Index (BMI), Daily '
            'Goal Progress, calorie calculations, and nutritional estimates '
            'are informational only. Always consult a qualified healthcare or '
            'fitness professional before making exercise or dietary changes. '
            'You remain solely responsible for your exercise and dietary decisions.',
      ),
      LegalSection(
        heading: '6. Service Availability & Offline Limitations',
        body:
            'FitPulse is provided on a best-effort coursework basis without '
            'uptime guarantees. Some features rely on local device storage '
            'and planned offline synchronisation; network outages or service '
            'maintenance may delay cloud updates.',
      ),
      LegalSection(
        heading: '7. Account and Data Management',
        body:
            'Personal fitness records are planned to be stored under your '
            'account identifier in Cloud Firestore while your account remains '
            'active. Automated in-app account deletion is not yet implemented; '
            'once live accounts are enabled, you may request account and '
            'associated personal data deletion by contacting apiram0905@gmail.com, '
            'and requests will be handled manually until automated deletion is '
            'implemented.',
      ),
      LegalSection(
        heading: '8. Changes to These Terms',
        body:
            'These Terms may be updated as FitPulse evolves. Material changes '
            'will carry a new version identifier and require renewed acceptance '
            'where applicable.',
      ),
      LegalSection(
        heading: '9. Developer Contact',
        body:
            'FitPulse is developed by R. Apiram as an individual university '
            'coursework project. For questions or account/data requests, '
            'contact: apiram0905@gmail.com.',
      ),
    ],
  );

  static const privacyPolicy = LegalDocument(
    title: 'Privacy Policy',
    version: version,
    summary:
        'This Privacy Policy describes how FitPulse handles information across '
        'currently implemented features and planned cloud integrations.',
    sections: [
      LegalSection(
        heading: '1. Information We Collect (Planned for Live Accounts)',
        body:
            'When authentication and personal tracking are enabled in future '
            'milestones, FitPulse is designed to store: (a) account details '
            '(name, email address, Firebase UID, terms acceptance version and '
            'timestamp); (b) profile details (date of birth, optional gender, '
            'height, fitness preferences); and (c) user-entered workout, '
            'nutrition, weight, hydration, sleep, and fitness goal records. '
            'Plaintext passwords are never stored in Cloud Firestore.',
      ),
      LegalSection(
        heading: '2. Purpose of Processing',
        body:
            'Information is used solely to authenticate your account, enforce '
            'access controls, display your personal fitness and nutrition '
            'records, and calculate informational summaries such as BMI and '
            'Daily Goal Progress.',
      ),
      LegalSection(
        heading: '3. Current vs. Planned Functionality',
        body:
            'Currently, FitPulse stores only your selected Light/Dark theme '
            'preference locally on your device and initialises the Firebase SDK. '
            'Live registration, sign-in, personal Firestore CRUD, offline '
            'personal record sync, profile photo storage, Google Sign-In, AI '
            'services, and analytics are not currently active.',
      ),
      LegalSection(
        heading: '4. Firebase Services & Local Storage',
        body:
            'FitPulse uses Google Firebase Authentication (planned) and Cloud '
            'Firestore (provisioned in asia-south1, Mumbai). Cloud Firestore '
            'uses local device caching for planned offline support. Non-sensitive '
            'app preferences (such as theme mode) are stored locally via '
            'SharedPreferences.',
      ),
      LegalSection(
        heading: '5. Guest Mode',
        body:
            'Guest Mode operates locally without Firebase Anonymous '
            'Authentication and does not read from or write to Cloud Firestore. '
            'Any Guest Mode demonstration data remains temporary and local.',
      ),
      LegalSection(
        heading: '6. Data Ownership, Security & Limitations',
        body:
            'Firestore Security Rules restrict personal collections to the '
            'authenticated, email-verified owner with a completed profile. '
            'However, no software system guarantees absolute security, and '
            'FitPulse does not claim regulatory medical or legal compliance '
            'certification. Complete multi-user cache isolation on shared '
            'devices and full account deletion remain planned for future milestones.',
      ),
      LegalSection(
        heading: '7. Data Retention & Deletion Limitations',
        body:
            'When live accounts are enabled, personal data will be retained '
            'while your account remains active. Automated in-app account '
            'deletion is not yet implemented; you may request deletion of your '
            'account and associated personal data via apiram0905@gmail.com, and '
            'requests will be handled manually until secure automated deletion '
            'is implemented. No immediate deletion or fixed timeframe is '
            'guaranteed.',
      ),
      LegalSection(
        heading: '8. Your Choices',
        body:
            'You may use Guest Mode without creating an account or change your '
            'Light/Dark appearance preference at any time. Once live accounts '
            'are enabled, you may update your profile and fitness records.',
      ),
      LegalSection(
        heading: '9. Children\'s Privacy',
        body:
            'FitPulse is intended only for adults aged 18 and older and is not '
            'directed at children under 18.',
      ),
      LegalSection(
        heading: '10. Policy Updates & Developer Contact',
        body:
            'Updates to this Privacy Policy will be published in-app with an '
            'updated version number. Developer: R. Apiram. Contact email: '
            'apiram0905@gmail.com.',
      ),
    ],
  );
}
