import assert from 'node:assert/strict';
import { after, before, describe, it } from 'node:test';
import { initializeApp, deleteApp } from 'firebase/app';
import {
  applyActionCode,
  connectAuthEmulator,
  createUserWithEmailAndPassword,
  getAuth,
  reload,
  sendEmailVerification,
  sendPasswordResetEmail,
  signInWithEmailAndPassword,
  signOut,
  updateProfile,
} from 'firebase/auth';
import {
  connectFirestoreEmulator,
  doc,
  getDoc,
  getFirestore,
  serverTimestamp,
  setDoc,
  writeBatch,
} from 'firebase/firestore';

const PROJECT_ID = 'demo-fitpulse';
const AUTH_HOST = 'http://127.0.0.1:9099';

let app;
let auth;
let db;

before(() => {
  app = initializeApp({ apiKey: 'demo-api-key', projectId: PROJECT_ID });
  auth = getAuth(app);
  db = getFirestore(app);
  connectAuthEmulator(auth, AUTH_HOST, { disableWarnings: true });
  connectFirestoreEmulator(db, '127.0.0.1', 8080);
});

after(async () => {
  if (app) await deleteApp(app);
});

describe('Auth Emulator + Firestore Rules Integration (demo-fitpulse)', () => {
  it('registers user, updates displayName, denies unverified Firestore profile write, verifies via emulator OOB, and allows verified incomplete profile', async () => {
    const email = `m062-${Date.now()}@example.com`;
    const cred = await createUserWithEmailAndPassword(auth, email, 'password123');
    await updateProfile(cred.user, { displayName: 'Emulator User' });
    assert.equal(cred.user.emailVerified, false);

    // Unverified user must be denied creating users/{uid}
    await assert.rejects(
      setDoc(doc(db, 'users', cred.user.uid), {
        uid: cred.user.uid,
        fullName: 'Emulator User',
        email,
        profileCompleted: false,
        termsVersion: '1.0',
        termsAcceptedAt: serverTimestamp(),
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      }),
    );

    // Send real verification email to Auth Emulator and apply OOB code
    await sendEmailVerification(cred.user);
    const oobRes = await fetch(
      `${AUTH_HOST}/emulator/v1/projects/${PROJECT_ID}/oobCodes`,
    );
    const oobJson = await oobRes.json();
    const record = oobJson.oobCodes?.findLast((c) => c.email === email && c.requestType === 'VERIFY_EMAIL');
    assert.ok(record?.oobCode, 'Expected VERIFY_EMAIL oobCode from Auth Emulator');
    await applyActionCode(auth, record.oobCode);

    await reload(cred.user);
    await cred.user.getIdToken(true);
    assert.equal(cred.user.emailVerified, true);

    // Verified user can now create incomplete profile
    await setDoc(doc(db, 'users', cred.user.uid), {
      uid: cred.user.uid,
      fullName: 'Emulator User',
      email,
      profileCompleted: false,
      termsVersion: '1.0',
      termsAcceptedAt: serverTimestamp(),
      createdAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    });

    await signOut(auth);
    assert.equal(auth.currentUser, null);

    // Reject wrong password on sign-in
    await assert.rejects(
      signInWithEmailAndPassword(auth, email, 'wrong-password'),
    );

    // Sign in with valid password and verified account
    const signedIn = await signInWithEmailAndPassword(auth, email, 'password123');
    assert.equal(signedIn.user.uid, cred.user.uid);
    assert.equal(signedIn.user.emailVerified, true);

    // Trigger password reset email in Auth Emulator
    await sendPasswordResetEmail(auth, email);
    const resetOobRes = await fetch(
      `${AUTH_HOST}/emulator/v1/projects/${PROJECT_ID}/oobCodes`,
    );
    const resetOobJson = await resetOobRes.json();
    const resetRecord = resetOobJson.oobCodes?.findLast(
      (c) => c.email === email && c.requestType === 'PASSWORD_RESET',
    );
    assert.ok(resetRecord?.oobCode, 'Expected PASSWORD_RESET oobCode from Auth Emulator');

    await signOut(auth);
    assert.equal(auth.currentUser, null);
  });

  it('performs atomic profile completion + initial weight batch and rolls back on invalid weight', async () => {
    const email = `m064-${Date.now()}@example.com`;
    const cred = await createUserWithEmailAndPassword(auth, email, 'password123');
    await sendEmailVerification(cred.user);
    const oobRes = await fetch(
      `${AUTH_HOST}/emulator/v1/projects/${PROJECT_ID}/oobCodes`,
    );
    const oobJson = await oobRes.json();
    const record = oobJson.oobCodes?.findLast(
      (c) => c.email === email && c.requestType === 'VERIFY_EMAIL',
    );
    await applyActionCode(auth, record.oobCode);
    await reload(cred.user);
    await cred.user.getIdToken(true);

    const uid = cred.user.uid;
    const userRef = doc(db, 'users', uid);
    const weightRef = doc(db, 'users', uid, 'weight_records', `initial_${uid}`);

    const profilePayload = {
      uid,
      fullName: 'Onboarding User',
      email,
      dateOfBirth: '2000-05-15',
      gender: 'prefer_not_to_say',
      heightCm: 175,
      profilePhotoPath: null,
      fitnessObjective: 'general_fitness',
      experienceLevel: 'beginner',
      activityLevel: 'moderate',
      workoutLocation: 'home',
      preferredWorkoutDays: ['mon', 'wed'],
      preferredWorkoutTime: '07:30',
      profileCompleted: true,
      termsVersion: '1.0',
      termsAcceptedAt: serverTimestamp(),
      createdAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    };

    // 1. Atomic rollback when weight_records write fails (weightKg: 0)
    const badBatch = writeBatch(db);
    badBatch.set(userRef, profilePayload);
    badBatch.set(weightRef, {
      recordId: `initial_${uid}`,
      weightKg: 0,
      heightCmSnapshot: 175,
      recordedAt: serverTimestamp(),
      recordDate: '2026-12-17',
      notes: null,
      createdAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    });
    await assert.rejects(badBatch.commit());
    const afterRollback = await getDoc(userRef);
    assert.equal(afterRollback.exists(), false);

    // 2. Valid atomic batch succeeds
    const goodBatch = writeBatch(db);
    goodBatch.set(userRef, profilePayload);
    goodBatch.set(weightRef, {
      recordId: `initial_${uid}`,
      weightKg: 70.5,
      heightCmSnapshot: 175,
      recordedAt: serverTimestamp(),
      recordDate: '2026-12-17',
      notes: null,
      createdAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    });
    await goodBatch.commit();

    const savedProfile = await getDoc(userRef);
    const savedWeight = await getDoc(weightRef);
    assert.equal(savedProfile.exists(), true);
    assert.equal(savedProfile.data().profileCompleted, true);
    assert.equal(savedWeight.exists(), true);
    assert.equal(savedWeight.data().weightKg, 70.5);

    // 3. Cross-user access denial
    await signOut(auth);
    const otherEmail = `m064-other-${Date.now()}@example.com`;
    await createUserWithEmailAndPassword(auth, otherEmail, 'password123');
    await assert.rejects(getDoc(userRef));
    await assert.rejects(getDoc(weightRef));

    await signOut(auth);
  });
});
