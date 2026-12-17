import { readFileSync } from 'node:fs';
import { after, before, beforeEach, describe, it } from 'node:test';
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import {
  Timestamp,
  collection,
  deleteDoc,
  doc,
  getDoc,
  getDocs,
  serverTimestamp,
  setDoc,
  updateDoc,
  writeBatch,
} from 'firebase/firestore';

const PROJECT_ID = 'demo-fitpulse';
const RULES = readFileSync('../../firestore.rules', 'utf8');

let testEnv;

const UID_A = 'user-a';
const UID_B = 'user-b';
const UID_UNVERIFIED = 'user-unverified';
const UID_INCOMPLETE = 'user-incomplete';
const UID_ANON = 'user-anon';

function verifiedCtx(uid, email = `${uid}@example.com`) {
  return testEnv.authenticatedContext(uid, {
    email,
    email_verified: true,
    firebase: { sign_in_provider: 'password' },
  });
}

function unverifiedCtx(uid = UID_UNVERIFIED) {
  return testEnv.authenticatedContext(uid, {
    email: `${uid}@example.com`,
    email_verified: false,
    firebase: { sign_in_provider: 'password' },
  });
}

function anonCtx(uid = UID_ANON) {
  return testEnv.authenticatedContext(uid, {
    firebase: { sign_in_provider: 'anonymous' },
  });
}

function completedProfileData(uid, email = `${uid}@example.com`) {
  return {
    uid,
    fullName: 'Synthetic Test User',
    email,
    dateOfBirth: '2000-05-15',
    gender: 'prefer_not_to_say',
    heightCm: 175,
    profilePhotoPath: null,
    fitnessObjective: 'general_fitness',
    experienceLevel: 'beginner',
    activityLevel: 'moderate',
    workoutLocation: 'home',
    preferredWorkoutDays: ['mon', 'wed', 'fri'],
    preferredWorkoutTime: '07:30',
    profileCompleted: true,
    termsVersion: '1.0',
    termsAcceptedAt: serverTimestamp(),
    createdAt: serverTimestamp(),
    updatedAt: serverTimestamp(),
  };
}

function incompleteProfileData(uid, email = `${uid}@example.com`) {
  return {
    uid,
    fullName: 'Incomplete User',
    email,
    profileCompleted: false,
    termsVersion: '1.0',
    termsAcceptedAt: serverTimestamp(),
    createdAt: serverTimestamp(),
    updatedAt: serverTimestamp(),
  };
}

async function seedCompletedUser(uid) {
  await testEnv.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    await setDoc(doc(db, 'users', uid), {
      ...completedProfileData(uid),
      termsAcceptedAt: Timestamp.now(),
      createdAt: Timestamp.now(),
      updatedAt: Timestamp.now(),
    });
  });
}

async function seedIncompleteUser(uid) {
  await testEnv.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    await setDoc(doc(db, 'users', uid), {
      ...incompleteProfileData(uid),
      termsAcceptedAt: Timestamp.now(),
      createdAt: Timestamp.now(),
      updatedAt: Timestamp.now(),
    });
  });
}

before(async () => {
  testEnv = await initializeTestEnvironment({
    projectId: PROJECT_ID,
    firestore: {
      rules: RULES,
      host: '127.0.0.1',
      port: 8080,
    },
  });
});

after(async () => {
  if (testEnv) await testEnv.cleanup();
});

beforeEach(async () => {
  await testEnv.clearFirestore();
});

describe('1. Unauthenticated, Guest, Anonymous, and Cross-User Access', () => {
  it('denies unauthenticated profile read and write', async () => {
    await seedCompletedUser(UID_A);
    const db = testEnv.unauthenticatedContext().firestore();
    await assertFails(getDoc(doc(db, 'users', UID_A)));
    await assertFails(setDoc(doc(db, 'users', UID_A), completedProfileData(UID_A)));
  });

  it('denies Guest / unauthenticated personal record read and write', async () => {
    await seedCompletedUser(UID_A);
    const db = testEnv.unauthenticatedContext().firestore();
    await assertFails(getDoc(doc(db, 'users', UID_A, 'water_records', 'w1')));
    await assertFails(
      setDoc(doc(db, 'users', UID_A, 'water_records', 'w1'), {
        recordId: 'w1',
        quantityMl: 250,
        recordedAt: Timestamp.now(),
        recordDate: '2026-12-17',
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      }),
    );
  });

  it('denies anonymous authentication access', async () => {
    await seedCompletedUser(UID_A);
    const db = anonCtx().firestore();
    await assertFails(getDoc(doc(db, 'users', UID_ANON)));
    await assertFails(
      setDoc(doc(db, 'users', UID_ANON), incompleteProfileData(UID_ANON, '')),
    );
    await assertFails(getDoc(doc(db, 'users', UID_A, 'water_records', 'w1')));
  });

  it('denies cross-user read, write, listing, and delete (User A vs User B)', async () => {
    await seedCompletedUser(UID_A);
    await seedCompletedUser(UID_B);
    await testEnv.withSecurityRulesDisabled(async (ctx) => {
      await setDoc(doc(ctx.firestore(), 'users', UID_B, 'water_records', 'w-b1'), {
        recordId: 'w-b1',
        quantityMl: 300,
        recordedAt: Timestamp.now(),
        recordDate: '2026-12-17',
        createdAt: Timestamp.now(),
        updatedAt: Timestamp.now(),
      });
    });

    const dbA = verifiedCtx(UID_A).firestore();
    await assertFails(getDoc(doc(dbA, 'users', UID_B)));
    await assertFails(getDoc(doc(dbA, 'users', UID_B, 'water_records', 'w-b1')));
    await assertFails(getDocs(collection(dbA, 'users', UID_B, 'water_records')));
    await assertFails(
      setDoc(doc(dbA, 'users', UID_B, 'water_records', 'w-b2'), {
        recordId: 'w-b2',
        quantityMl: 300,
        recordedAt: Timestamp.now(),
        recordDate: '2026-12-17',
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(deleteDoc(doc(dbA, 'users', UID_B, 'water_records', 'w-b1')));
  });

  it('denies unknown collection paths', async () => {
    await seedCompletedUser(UID_A);
    const dbA = verifiedCtx(UID_A).firestore();
    await assertFails(getDoc(doc(dbA, 'unknown_root', 'doc1')));
    await assertFails(setDoc(doc(dbA, 'unknown_root', 'doc1'), { ok: true }));
    await assertFails(getDoc(doc(dbA, 'users', UID_A, 'bmi_cache', 'b1')));
    await assertFails(
      setDoc(doc(dbA, 'users', UID_A, 'bmi_cache', 'b1'), { bmi: 22.5 }),
    );
  });
});

describe('2. Onboarding, Email Verification, Profile Completion & Privilege Protection', () => {
  it('denies unverified user profile creation and personal fitness access', async () => {
    const dbU = unverifiedCtx(UID_UNVERIFIED).firestore();
    await assertFails(
      setDoc(
        doc(dbU, 'users', UID_UNVERIFIED),
        incompleteProfileData(UID_UNVERIFIED),
      ),
    );
    await assertFails(
      setDoc(doc(dbU, 'users', UID_UNVERIFIED, 'water_records', 'w1'), {
        recordId: 'w1',
        quantityMl: 250,
        recordedAt: Timestamp.now(),
        recordDate: '2026-12-17',
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      }),
    );
  });

  it('allows verified owner to create incomplete profile and rejects arbitrary email', async () => {
    const db = verifiedCtx(UID_INCOMPLETE, 'real@example.com').firestore();
    await assertFails(
      setDoc(
        doc(db, 'users', UID_INCOMPLETE),
        incompleteProfileData(UID_INCOMPLETE, 'fake@example.com'),
      ),
    );
    await assertSucceeds(
      setDoc(
        doc(db, 'users', UID_INCOMPLETE),
        incompleteProfileData(UID_INCOMPLETE, 'real@example.com'),
      ),
    );
  });

  it('rejects privilege escalation, unexpected fields, non-null profilePhotoPath, and invalid profile completion', async () => {
    const db = verifiedCtx(UID_INCOMPLETE).firestore();
    await assertFails(
      setDoc(doc(db, 'users', UID_INCOMPLETE), {
        ...incompleteProfileData(UID_INCOMPLETE),
        isAdmin: true,
      }),
    );
    await assertFails(
      setDoc(doc(db, 'users', UID_INCOMPLETE), {
        ...completedProfileData(UID_INCOMPLETE),
        profilePhotoPath: 'avatars/me.jpg',
      }),
    );
    await assertFails(
      setDoc(doc(db, 'users', UID_INCOMPLETE), {
        ...incompleteProfileData(UID_INCOMPLETE),
        profileCompleted: true,
      }),
    );
  });

  it('denies independent personal record creation by incomplete profile', async () => {
    await seedIncompleteUser(UID_INCOMPLETE);
    const db = verifiedCtx(UID_INCOMPLETE).firestore();
    await assertFails(
      setDoc(doc(db, 'users', UID_INCOMPLETE, 'water_records', 'w1'), {
        recordId: 'w1',
        quantityMl: 250,
        recordedAt: Timestamp.now(),
        recordDate: '2026-12-17',
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(
      setDoc(doc(db, 'users', UID_INCOMPLETE, 'weight_records', 'wt1'), {
        recordId: 'wt1',
        weightKg: 70,
        heightCmSnapshot: 175,
        recordedAt: Timestamp.now(),
        recordDate: '2026-12-17',
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      }),
    );
  });

  it('allows atomic profile completion and initial weight creation batch', async () => {
    await seedIncompleteUser(UID_INCOMPLETE);
    const db = verifiedCtx(UID_INCOMPLETE).firestore();
    const batch = writeBatch(db);
    batch.update(doc(db, 'users', UID_INCOMPLETE), {
      dateOfBirth: '2000-05-15',
      heightCm: 175,
      fitnessObjective: 'general_fitness',
      experienceLevel: 'beginner',
      activityLevel: 'moderate',
      workoutLocation: 'home',
      preferredWorkoutDays: ['mon', 'wed'],
      preferredWorkoutTime: null,
      profileCompleted: true,
      updatedAt: serverTimestamp(),
    });
    batch.set(doc(db, 'users', UID_INCOMPLETE, 'weight_records', 'wt-init'), {
      recordId: 'wt-init',
      weightKg: 72.5,
      heightCmSnapshot: 175,
      recordedAt: Timestamp.now(),
      recordDate: '2026-12-17',
      notes: null,
      createdAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    });
    await assertSucceeds(batch.commit());
  });

  it('denies unrestricted user-root deletion and immutable timestamp/uid changes', async () => {
    await seedCompletedUser(UID_A);
    const dbA = verifiedCtx(UID_A).firestore();
    await assertFails(deleteDoc(doc(dbA, 'users', UID_A)));
    await assertFails(
      updateDoc(doc(dbA, 'users', UID_A), {
        uid: 'other-uid',
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(
      updateDoc(doc(dbA, 'users', UID_A), {
        createdAt: Timestamp.fromMillis(1000),
        updatedAt: serverTimestamp(),
      }),
    );
  });
});

describe('3. All 14 Collections: Valid CRUD, Immutables & Collection-Specific Validation', () => {
  beforeEach(async () => {
    await seedCompletedUser(UID_A);
  });

  it('custom_exercises: valid CRUD and invalid trackingType rejected', async () => {
    const db = verifiedCtx(UID_A).firestore();
    const ref = doc(db, 'users', UID_A, 'custom_exercises', 'ex1');
    await assertSucceeds(
      setDoc(ref, {
        exerciseId: 'ex1',
        name: 'Goblet Squat',
        muscleGroup: 'legs',
        trackingType: 'strength',
        equipment: 'dumbbell',
        difficulty: 'beginner',
        description: null,
        notes: 'Keep chest up',
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      }),
    );
    await assertSucceeds(getDoc(ref));
    await assertSucceeds(updateDoc(ref, { name: 'Goblet Squat v2', updatedAt: serverTimestamp() }));
    await assertFails(updateDoc(ref, { exerciseId: 'ex2', updatedAt: serverTimestamp() }));
    await assertFails(
      setDoc(doc(db, 'users', UID_A, 'custom_exercises', 'ex-bad'), {
        exerciseId: 'ex-bad',
        name: 'Bad',
        muscleGroup: 'legs',
        trackingType: 'invalid_type',
        difficulty: 'beginner',
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      }),
    );
    await assertSucceeds(deleteDoc(ref));
  });

  it('workout_plans: valid CRUD and invalid duration/status rejected', async () => {
    const db = verifiedCtx(UID_A).firestore();
    const ref = doc(db, 'users', UID_A, 'workout_plans', 'wp1');
    await assertSucceeds(
      setDoc(ref, {
        planId: 'wp1',
        workoutName: 'Full Body A',
        scheduledDate: '2026-12-18',
        location: 'home',
        difficulty: 'beginner',
        estimatedDurationMinutes: 45,
        exercises: [{ exerciseId: 'ex1', name: 'Push-up', trackingType: 'bodyweight' }],
        notes: null,
        status: 'scheduled',
        sourceTemplateId: null,
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(
      setDoc(doc(db, 'users', UID_A, 'workout_plans', 'wp-bad'), {
        planId: 'wp-bad',
        workoutName: 'Bad',
        scheduledDate: '2026-12-18',
        location: 'home',
        difficulty: 'beginner',
        estimatedDurationMinutes: 0,
        exercises: [],
        status: 'scheduled',
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      }),
    );
    await assertSucceeds(deleteDoc(ref));
  });

  it('workout_sessions: valid CRUD and completedExercises > totalExercises rejected', async () => {
    const db = verifiedCtx(UID_A).firestore();
    const now = Timestamp.now();
    const ref = doc(db, 'users', UID_A, 'workout_sessions', 'ws1');
    await assertSucceeds(
      setDoc(ref, {
        sessionId: 'ws1',
        planId: null,
        workoutName: 'Morning Session',
        startedAt: now,
        completedAt: null,
        durationSeconds: 1800,
        exerciseRecords: [
          {
            exerciseId: 'ex1',
            name: 'Push-up',
            trackingType: 'bodyweight',
            completed: true,
            setRecords: [{ setNumber: 1, reps: 12, weightKg: 0, completed: true }],
          },
        ],
        totalExercises: 1,
        completedExercises: 1,
        status: 'completed',
        notes: null,
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(
      setDoc(doc(db, 'users', UID_A, 'workout_sessions', 'ws-bad'), {
        sessionId: 'ws-bad',
        workoutName: 'Bad Session',
        startedAt: now,
        durationSeconds: 60,
        exerciseRecords: [],
        totalExercises: 2,
        completedExercises: 3,
        status: 'completed',
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      }),
    );
    await assertSucceeds(deleteDoc(ref));
  });

  it('custom_foods: valid CRUD and negative macros rejected', async () => {
    const db = verifiedCtx(UID_A).firestore();
    const ref = doc(db, 'users', UID_A, 'custom_foods', 'cf1');
    await assertSucceeds(
      setDoc(ref, {
        foodId: 'cf1',
        foodName: 'Homemade Oats',
        category: 'grains',
        origin: 'user',
        caloriesPer100g: 380,
        proteinPer100g: 13,
        carbohydratesPer100g: 66,
        fatPer100g: 7,
        fibrePer100g: null,
        servingSizes: [{ label: '1 bowl', grams: 50 }],
        nutritionSource: 'Package label',
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(
      setDoc(doc(db, 'users', UID_A, 'custom_foods', 'cf-bad'), {
        foodId: 'cf-bad',
        foodName: 'Bad',
        category: 'grains',
        origin: 'user',
        caloriesPer100g: -10,
        proteinPer100g: 0,
        carbohydratesPer100g: 0,
        fatPer100g: 0,
        servingSizes: [],
        nutritionSource: 'Package',
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      }),
    );
    await assertSucceeds(deleteDoc(ref));
  });

  it('meal_records: valid CRUD and empty foodItems or invalid category rejected', async () => {
    const db = verifiedCtx(UID_A).firestore();
    const ref = doc(db, 'users', UID_A, 'meal_records', 'mr1');
    await assertSucceeds(
      setDoc(ref, {
        mealId: 'mr1',
        mealCategory: 'breakfast',
        mealDate: '2026-12-17',
        recordedAt: Timestamp.now(),
        foodItems: [{ foodId: 'oat_1', quantityGrams: 50, calories: 190 }],
        totalCalories: 190,
        totalProtein: 6.5,
        totalCarbohydrates: 33,
        totalFat: 3.5,
        totalFibre: null,
        sourceMealPlanId: null,
        notes: null,
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(
      setDoc(doc(db, 'users', UID_A, 'meal_records', 'mr-bad'), {
        mealId: 'mr-bad',
        mealCategory: 'brunch',
        mealDate: '2026-12-17',
        recordedAt: Timestamp.now(),
        foodItems: [],
        totalCalories: 0,
        totalProtein: 0,
        totalCarbohydrates: 0,
        totalFat: 0,
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      }),
    );
    await assertSucceeds(deleteDoc(ref));
  });

  it('meal_plans: valid CRUD and invalid time format rejected', async () => {
    const db = verifiedCtx(UID_A).firestore();
    const ref = doc(db, 'users', UID_A, 'meal_plans', 'mp1');
    await assertSucceeds(
      setDoc(ref, {
        mealPlanId: 'mp1',
        mealCategory: 'lunch',
        plannedDate: '2026-12-18',
        plannedTime: '12:30',
        foodItems: [{ foodId: 'rice_1', quantityGrams: 150 }],
        estimatedCalories: 450,
        status: 'planned',
        consumedMealId: null,
        notes: null,
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(
      setDoc(doc(db, 'users', UID_A, 'meal_plans', 'mp-bad'), {
        mealPlanId: 'mp-bad',
        mealCategory: 'lunch',
        plannedDate: '2026-12-18',
        plannedTime: '25:99',
        foodItems: [{ foodId: 'rice_1', quantityGrams: 150 }],
        estimatedCalories: 450,
        status: 'planned',
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      }),
    );
    await assertSucceeds(deleteDoc(ref));
  });

  it('favourite_foods: composite ID with underscores allowed, mismatch/update denied', async () => {
    const db = verifiedCtx(UID_A).firestore();
    const ref = doc(db, 'users', UID_A, 'favourite_foods', 'bundled_brown_rice_100g');
    await assertSucceeds(
      setDoc(ref, {
        foodId: 'brown_rice_100g',
        foodSource: 'bundled',
        createdAt: serverTimestamp(),
      }),
    );
    await assertFails(updateDoc(ref, { foodId: 'other' }));
    await assertFails(
      setDoc(doc(db, 'users', UID_A, 'favourite_foods', 'wrong_id'), {
        foodId: 'brown_rice_100g',
        foodSource: 'bundled',
        createdAt: serverTimestamp(),
      }),
    );
    await assertSucceeds(deleteDoc(ref));
  });

  it('weight_records: valid CRUD and non-positive weight rejected', async () => {
    const db = verifiedCtx(UID_A).firestore();
    const ref = doc(db, 'users', UID_A, 'weight_records', 'wt1');
    await assertSucceeds(
      setDoc(ref, {
        recordId: 'wt1',
        weightKg: 70.5,
        heightCmSnapshot: 175,
        recordedAt: Timestamp.now(),
        recordDate: '2026-12-17',
        notes: null,
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(
      setDoc(doc(db, 'users', UID_A, 'weight_records', 'wt-bad'), {
        recordId: 'wt-bad',
        weightKg: 0,
        heightCmSnapshot: 175,
        recordedAt: Timestamp.now(),
        recordDate: '2026-12-17',
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      }),
    );
    await assertSucceeds(deleteDoc(ref));
  });

  it('water_records: valid CRUD and float/non-positive quantityMl rejected', async () => {
    const db = verifiedCtx(UID_A).firestore();
    const ref = doc(db, 'users', UID_A, 'water_records', 'wa1');
    await assertSucceeds(
      setDoc(ref, {
        recordId: 'wa1',
        quantityMl: 500,
        recordedAt: Timestamp.now(),
        recordDate: '2026-12-17',
        notes: null,
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(
      setDoc(doc(db, 'users', UID_A, 'water_records', 'wa-bad1'), {
        recordId: 'wa-bad1',
        quantityMl: 250.5,
        recordedAt: Timestamp.now(),
        recordDate: '2026-12-17',
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(
      setDoc(doc(db, 'users', UID_A, 'water_records', 'wa-bad2'), {
        recordId: 'wa-bad2',
        quantityMl: -100,
        recordedAt: Timestamp.now(),
        recordDate: '2026-12-17',
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      }),
    );
    await assertSucceeds(deleteDoc(ref));
  });

  it('sleep_records: valid CRUD and wakeUpTime <= bedtime or invalid awake/sleep duration rejected', async () => {
    const db = verifiedCtx(UID_A).firestore();
    const bedtime = Timestamp.fromMillis(1700000000000);
    const wakeUpTime = Timestamp.fromMillis(1700000000000 + 8 * 60 * 60 * 1000);
    const ref = doc(db, 'users', UID_A, 'sleep_records', 'sl1');
    await assertSucceeds(
      setDoc(ref, {
        recordId: 'sl1',
        bedtime,
        wakeUpTime,
        sleepDate: '2026-12-17',
        awakeDurationMinutes: 15,
        sleepDurationMinutes: 465,
        sleepQuality: 4,
        notes: null,
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(
      setDoc(doc(db, 'users', UID_A, 'sleep_records', 'sl-bad1'), {
        recordId: 'sl-bad1',
        bedtime: wakeUpTime,
        wakeUpTime: bedtime,
        sleepDate: '2026-12-17',
        awakeDurationMinutes: 0,
        sleepDurationMinutes: 480,
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(
      setDoc(doc(db, 'users', UID_A, 'sleep_records', 'sl-bad2'), {
        recordId: 'sl-bad2',
        bedtime,
        wakeUpTime,
        sleepDate: '2026-12-17',
        awakeDurationMinutes: 500,
        sleepDurationMinutes: 480,
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      }),
    );
    await assertSucceeds(deleteDoc(ref));
  });

  it('fitness_goals: valid CRUD and invalid metric/category/unit or range rejected', async () => {
    const db = verifiedCtx(UID_A).firestore();
    const ref = doc(db, 'users', UID_A, 'fitness_goals', 'g1');
    await assertSucceeds(
      setDoc(ref, {
        goalId: 'g1',
        goalName: 'Daily Hydration',
        category: 'hydration',
        metricType: 'water_ml',
        comparisonType: 'minimum',
        targetValue: 2500,
        minimumTarget: null,
        maximumTarget: null,
        startingValue: null,
        unit: 'ml',
        frequency: 'daily',
        startDate: '2026-12-17',
        endDate: null,
        status: 'active',
        reminderEnabled: true,
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(
      setDoc(doc(db, 'users', UID_A, 'fitness_goals', 'g-bad-combo'), {
        goalId: 'g-bad-combo',
        goalName: 'Mismatch',
        category: 'hydration',
        metricType: 'water_ml',
        comparisonType: 'minimum',
        targetValue: 2500,
        unit: 'kcal',
        frequency: 'daily',
        startDate: '2026-12-17',
        status: 'active',
        reminderEnabled: false,
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(
      setDoc(doc(db, 'users', UID_A, 'fitness_goals', 'g-bad-range'), {
        goalId: 'g-bad-range',
        goalName: 'Bad Range',
        category: 'nutrition',
        metricType: 'calories',
        comparisonType: 'range',
        minimumTarget: 2200,
        maximumTarget: 1800,
        unit: 'kcal',
        frequency: 'daily',
        startDate: '2026-12-17',
        status: 'active',
        reminderEnabled: false,
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      }),
    );
    await assertSucceeds(deleteDoc(ref));
  });

  it('goal_history: create, recalculation update allowed; targetSnapshot mutation and delete denied', async () => {
    const db = verifiedCtx(UID_A).firestore();
    const ref = doc(db, 'users', UID_A, 'goal_history', 'g1_2026-12-17');
    const targetSnapshot = {
      metricType: 'water_ml',
      comparisonType: 'minimum',
      targetValue: 2500,
      minimumTarget: null,
      maximumTarget: null,
      startingValue: null,
      unit: 'ml',
      frequency: 'daily',
    };
    await assertSucceeds(
      setDoc(ref, {
        historyId: 'g1_2026-12-17',
        goalId: 'g1',
        recordDate: '2026-12-17',
        targetSnapshot,
        actualValue: null,
        achievementStatus: 'not_applicable',
        progressPercentage: null,
        calculatedAt: serverTimestamp(),
      }),
    );
    await assertSucceeds(
      updateDoc(ref, {
        actualValue: 2500,
        achievementStatus: 'achieved',
        progressPercentage: 100,
        calculatedAt: serverTimestamp(),
      }),
    );
    await assertFails(
      updateDoc(ref, {
        targetSnapshot: { ...targetSnapshot, targetValue: 3000 },
        calculatedAt: serverTimestamp(),
      }),
    );
    await assertFails(deleteDoc(ref));
  });

  it('settings/preferences: valid create/update allowed; invalid theme/language/privacy/delete denied', async () => {
    const db = verifiedCtx(UID_A).firestore();
    const ref = doc(db, 'users', UID_A, 'settings', 'preferences');
    const validSettings = {
      themeMode: 'dark',
      languageCode: 'en',
      measurementSystem: 'metric',
      dateFormat: 'yyyy-MM-dd',
      timeFormat: '24h',
      firstDayOfWeek: 'monday',
      defaultAnalyticsPeriod: '30d',
      notificationPreferences: {
        enabled: true,
        workoutReminders: true,
        mealReminders: false,
        waterReminders: true,
        sleepReminders: false,
        goalReminders: true,
        dailySummaryReminders: true,
      },
      quietHours: {
        enabled: true,
        startTime: '22:00',
        endTime: '06:30',
      },
      notificationPrivacy: 'private',
      updatedAt: serverTimestamp(),
    };
    await assertSucceeds(setDoc(ref, validSettings));
    await assertSucceeds(updateDoc(ref, { themeMode: 'light', updatedAt: serverTimestamp() }));
    await assertFails(updateDoc(ref, { notificationPrivacy: 'public', updatedAt: serverTimestamp() }));
    await assertFails(updateDoc(ref, { languageCode: 'fr', updatedAt: serverTimestamp() }));
    await assertFails(deleteDoc(ref));
  });
});

describe('4. Complete Coverage: All-Collection Read/Update/Immutables/Unexpected/Timestamps & New Corrections', () => {
  beforeEach(async () => {
    await seedCompletedUser(UID_A);
  });

  function validDocFactories(now) {
    const bedtime = Timestamp.fromMillis(1700000000000);
    const wakeUpTime = Timestamp.fromMillis(1700000000000 + 8 * 60 * 60 * 1000);
    return [
      {
        name: 'custom_exercises',
        path: ['users', UID_A, 'custom_exercises', 'ex-cov'],
        idField: 'exerciseId',
        hasCreatedAt: true,
        validUpdate: { notes: 'Updated note', updatedAt: serverTimestamp() },
        data: () => ({
          exerciseId: 'ex-cov',
          name: 'Plank',
          muscleGroup: 'core',
          trackingType: 'time_based',
          difficulty: 'beginner',
          createdAt: serverTimestamp(),
          updatedAt: serverTimestamp(),
        }),
      },
      {
        name: 'workout_plans',
        path: ['users', UID_A, 'workout_plans', 'wp-cov'],
        idField: 'planId',
        hasCreatedAt: true,
        validUpdate: { status: 'completed', updatedAt: serverTimestamp() },
        data: () => ({
          planId: 'wp-cov',
          workoutName: 'Core Day',
          scheduledDate: '2026-12-18',
          location: 'home',
          difficulty: 'beginner',
          estimatedDurationMinutes: 20,
          exercises: [],
          status: 'scheduled',
          createdAt: serverTimestamp(),
          updatedAt: serverTimestamp(),
        }),
      },
      {
        name: 'workout_sessions',
        path: ['users', UID_A, 'workout_sessions', 'ws-cov'],
        idField: 'sessionId',
        hasCreatedAt: true,
        validUpdate: { status: 'completed', completedAt: now, updatedAt: serverTimestamp() },
        data: () => ({
          sessionId: 'ws-cov',
          workoutName: 'Core Session',
          startedAt: now,
          completedAt: null,
          durationSeconds: 600,
          exerciseRecords: [],
          totalExercises: 1,
          completedExercises: 1,
          status: 'in_progress',
          createdAt: serverTimestamp(),
          updatedAt: serverTimestamp(),
        }),
      },
      {
        name: 'custom_foods',
        path: ['users', UID_A, 'custom_foods', 'cf-cov'],
        idField: 'foodId',
        hasCreatedAt: true,
        validUpdate: { caloriesPer100g: 390, updatedAt: serverTimestamp() },
        data: () => ({
          foodId: 'cf-cov',
          foodName: 'Oats',
          category: 'grains',
          origin: 'user',
          caloriesPer100g: 380,
          proteinPer100g: 13,
          carbohydratesPer100g: 66,
          fatPer100g: 7,
          servingSizes: [],
          nutritionSource: 'Label',
          createdAt: serverTimestamp(),
          updatedAt: serverTimestamp(),
        }),
      },
      {
        name: 'meal_records',
        path: ['users', UID_A, 'meal_records', 'mr-cov'],
        idField: 'mealId',
        hasCreatedAt: true,
        validUpdate: { notes: 'Tasty', updatedAt: serverTimestamp() },
        data: () => ({
          mealId: 'mr-cov',
          mealCategory: 'dinner',
          mealDate: '2026-12-17',
          recordedAt: now,
          foodItems: [{ foodId: 'oats', quantityGrams: 50 }],
          totalCalories: 190,
          totalProtein: 6.5,
          totalCarbohydrates: 33,
          totalFat: 3.5,
          createdAt: serverTimestamp(),
          updatedAt: serverTimestamp(),
        }),
      },
      {
        name: 'meal_plans',
        path: ['users', UID_A, 'meal_plans', 'mp-cov'],
        idField: 'mealPlanId',
        hasCreatedAt: true,
        validUpdate: { status: 'consumed', consumedMealId: 'mr-cov', updatedAt: serverTimestamp() },
        data: () => ({
          mealPlanId: 'mp-cov',
          mealCategory: 'snacks',
          plannedDate: '2026-12-18',
          plannedTime: '16:00',
          foodItems: [{ foodId: 'apple', quantityGrams: 100 }],
          estimatedCalories: 52,
          status: 'planned',
          createdAt: serverTimestamp(),
          updatedAt: serverTimestamp(),
        }),
      },
      {
        name: 'favourite_foods',
        path: ['users', UID_A, 'favourite_foods', 'bundled_apple_100g'],
        idField: null,
        hasCreatedAt: true,
        validUpdate: null,
        data: () => ({
          foodId: 'apple_100g',
          foodSource: 'bundled',
          createdAt: serverTimestamp(),
        }),
      },
      {
        name: 'weight_records',
        path: ['users', UID_A, 'weight_records', 'wt-cov'],
        idField: 'recordId',
        hasCreatedAt: true,
        validUpdate: { weightKg: 71.2, updatedAt: serverTimestamp() },
        data: () => ({
          recordId: 'wt-cov',
          weightKg: 72,
          heightCmSnapshot: 175,
          recordedAt: now,
          recordDate: '2026-12-17',
          createdAt: serverTimestamp(),
          updatedAt: serverTimestamp(),
        }),
      },
      {
        name: 'water_records',
        path: ['users', UID_A, 'water_records', 'wa-cov'],
        idField: 'recordId',
        hasCreatedAt: true,
        validUpdate: { quantityMl: 350, updatedAt: serverTimestamp() },
        data: () => ({
          recordId: 'wa-cov',
          quantityMl: 250,
          recordedAt: now,
          recordDate: '2026-12-17',
          createdAt: serverTimestamp(),
          updatedAt: serverTimestamp(),
        }),
      },
      {
        name: 'sleep_records',
        path: ['users', UID_A, 'sleep_records', 'sl-cov'],
        idField: 'recordId',
        hasCreatedAt: true,
        validUpdate: { sleepQuality: 5, updatedAt: serverTimestamp() },
        data: () => ({
          recordId: 'sl-cov',
          bedtime,
          wakeUpTime,
          sleepDate: '2026-12-17',
          awakeDurationMinutes: 0,
          sleepDurationMinutes: 480,
          sleepQuality: 4,
          createdAt: serverTimestamp(),
          updatedAt: serverTimestamp(),
        }),
      },
      {
        name: 'fitness_goals',
        path: ['users', UID_A, 'fitness_goals', 'g-cov'],
        idField: 'goalId',
        hasCreatedAt: true,
        validUpdate: { status: 'paused', updatedAt: serverTimestamp() },
        data: () => ({
          goalId: 'g-cov',
          goalName: 'Sleep 8h',
          category: 'sleep',
          metricType: 'sleep_minutes',
          comparisonType: 'minimum',
          targetValue: 480,
          unit: 'min',
          frequency: 'daily',
          startDate: '2026-12-17',
          status: 'active',
          reminderEnabled: false,
          createdAt: serverTimestamp(),
          updatedAt: serverTimestamp(),
        }),
      },
      {
        name: 'goal_history',
        path: ['users', UID_A, 'goal_history', 'g-cov_2026-12-17'],
        idField: 'goalId',
        hasCreatedAt: false,
        validUpdate: { actualValue: 480, achievementStatus: 'achieved', progressPercentage: 100, calculatedAt: serverTimestamp() },
        data: () => ({
          historyId: 'g-cov_2026-12-17',
          goalId: 'g-cov',
          recordDate: '2026-12-17',
          targetSnapshot: {
            metricType: 'sleep_minutes',
            comparisonType: 'minimum',
            targetValue: 480,
            unit: 'min',
            frequency: 'daily',
          },
          actualValue: null,
          achievementStatus: 'not_applicable',
          progressPercentage: null,
          calculatedAt: serverTimestamp(),
        }),
      },
      {
        name: 'settings/preferences',
        path: ['users', UID_A, 'settings', 'preferences'],
        idField: null,
        hasCreatedAt: false,
        validUpdate: { notificationPrivacy: 'full', updatedAt: serverTimestamp() },
        data: () => ({
          themeMode: 'light',
          languageCode: 'en',
          measurementSystem: 'metric',
          dateFormat: 'dd/MM/yyyy',
          timeFormat: '12h',
          firstDayOfWeek: 'sunday',
          defaultAnalyticsPeriod: '7d',
          notificationPreferences: {
            enabled: true,
            workoutReminders: true,
            mealReminders: true,
            waterReminders: true,
            sleepReminders: true,
            goalReminders: true,
            dailySummaryReminders: false,
          },
          quietHours: { enabled: false, startTime: '22:00', endTime: '06:00' },
          notificationPrivacy: 'private',
          updatedAt: serverTimestamp(),
        }),
      },
    ];
  }

  it('allows owner read & valid field-level update across all 14 collections, and rejects unexpected fields, immutable ID/createdAt changes, and bad server timestamps', async () => {
    const db = verifiedCtx(UID_A).firestore();
    const now = Timestamp.now();

    // Also verify users/{uid} read, valid update, unexpected field
    await assertSucceeds(getDoc(doc(db, 'users', UID_A)));
    await assertSucceeds(updateDoc(doc(db, 'users', UID_A), { fullName: 'Updated Name', updatedAt: serverTimestamp() }));
    await assertFails(updateDoc(doc(db, 'users', UID_A), { unexpectedFlag: 1, updatedAt: serverTimestamp() }));

    for (const spec of validDocFactories(now)) {
      const ref = doc(db, ...spec.path);
      // Unexpected field on create
      await assertFails(setDoc(ref, { ...spec.data(), unexpectedField: 'bad' }));
      // Invalid server-managed timestamp on create
      const tsKey = spec.name === 'goal_history' ? 'calculatedAt' : spec.name === 'settings/preferences' ? 'updatedAt' : 'createdAt';
      await assertFails(setDoc(ref, { ...spec.data(), [tsKey]: Timestamp.fromMillis(1000) }));

      // Valid create + read
      await assertSucceeds(setDoc(ref, spec.data()));
      await assertSucceeds(getDoc(ref));

      // Valid update (if updatable)
      if (spec.validUpdate) {
        await assertSucceeds(updateDoc(ref, spec.validUpdate));
      }
      // Immutable ID check
      if (spec.idField) {
        const tsUpdate = spec.name === 'goal_history' ? { calculatedAt: serverTimestamp() } : { updatedAt: serverTimestamp() };
        await assertFails(updateDoc(ref, { [spec.idField]: 'mutated-id', ...tsUpdate }));
      }
      // Immutable createdAt check
      if (spec.hasCreatedAt && spec.name !== 'favourite_foods') {
        await assertFails(updateDoc(ref, { createdAt: Timestamp.fromMillis(1000), updatedAt: serverTimestamp() }));
      }
    }
  });

  it('rejects missing required fields and NaN / +/-Infinity numeric values', async () => {
    const db = verifiedCtx(UID_A).firestore();
    await assertFails(
      setDoc(doc(db, 'users', UID_A, 'water_records', 'wa-missing'), {
        recordId: 'wa-missing',
        recordedAt: Timestamp.now(),
        recordDate: '2026-12-17',
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      }),
    );
    for (const badNum of [Number.NaN, Number.POSITIVE_INFINITY, Number.NEGATIVE_INFINITY]) {
      await assertFails(
        setDoc(doc(db, 'users', UID_A, 'weight_records', 'wt-nan'), {
          recordId: 'wt-nan',
          weightKg: badNum,
          heightCmSnapshot: 175,
          recordedAt: Timestamp.now(),
          recordDate: '2026-12-17',
          createdAt: serverTimestamp(),
          updatedAt: serverTimestamp(),
        }),
      );
    }
  });

  it('validates preferredWorkoutDays (empty allowed, invalid/duplicate/non-string rejected)', async () => {
    const db = verifiedCtx(UID_A).firestore();
    await assertSucceeds(
      updateDoc(doc(db, 'users', UID_A), {
        preferredWorkoutDays: [],
        updatedAt: serverTimestamp(),
      }),
    );
    for (const badDays of [['monday'], ['mon', 'mon'], [123]]) {
      await assertFails(
        updateDoc(doc(db, 'users', UID_A), {
          preferredWorkoutDays: badDays,
          updatedAt: serverTimestamp(),
        }),
      );
    }
  });

  it('validates goal_history.targetSnapshot metric/unit, numeric types, conditional targets, and ranges', async () => {
    const db = verifiedCtx(UID_A).firestore();
    const base = {
      historyId: 'g-bad_2026-12-17',
      goalId: 'g-bad',
      recordDate: '2026-12-17',
      actualValue: null,
      achievementStatus: 'not_applicable',
      progressPercentage: null,
      calculatedAt: serverTimestamp(),
    };
    const badSnapshots = [
      { metricType: 'water_ml', comparisonType: 'minimum', targetValue: 2000, unit: 'kcal', frequency: 'daily' },
      { metricType: 'water_ml', comparisonType: 'minimum', targetValue: '2000', unit: 'ml', frequency: 'daily' },
      { metricType: 'water_ml', comparisonType: 'minimum', unit: 'ml', frequency: 'daily' },
      { metricType: 'calories', comparisonType: 'range', minimumTarget: 2200, maximumTarget: 1800, unit: 'kcal', frequency: 'daily' },
    ];
    for (let i = 0; i < badSnapshots.length; i++) {
      await assertFails(
        setDoc(doc(db, 'users', UID_A, 'goal_history', `g-bad-${i}_2026-12-17`), {
          ...base,
          historyId: `g-bad-${i}_2026-12-17`,
          goalId: `g-bad-${i}`,
          targetSnapshot: badSnapshots[i],
        }),
      );
    }
  });

  it('enforces nearest-minute sleep rounding (<30s, ==30s, >30s) and strict 1..5 sleepQuality', async () => {
    const db = verifiedCtx(UID_A).firestore();
    const bedtimeMs = 1700000000000;
    const bedtime = Timestamp.fromMillis(bedtimeMs);

    // 480m + 29s => rounds to 480; 480m + 30s => rounds to 481; 480m + 31s => rounds to 481
    await assertSucceeds(
      setDoc(doc(db, 'users', UID_A, 'sleep_records', 'sl-29s'), {
        recordId: 'sl-29s',
        bedtime,
        wakeUpTime: Timestamp.fromMillis(bedtimeMs + 480 * 60000 + 29000),
        sleepDate: '2026-12-17',
        awakeDurationMinutes: 0,
        sleepDurationMinutes: 480,
        sleepQuality: 1,
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      }),
    );
    await assertSucceeds(
      setDoc(doc(db, 'users', UID_A, 'sleep_records', 'sl-30s'), {
        recordId: 'sl-30s',
        bedtime,
        wakeUpTime: Timestamp.fromMillis(bedtimeMs + 480 * 60000 + 30000),
        sleepDate: '2026-12-17',
        awakeDurationMinutes: 0,
        sleepDurationMinutes: 481,
        sleepQuality: 5,
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      }),
    );
    await assertSucceeds(
      setDoc(doc(db, 'users', UID_A, 'sleep_records', 'sl-31s'), {
        recordId: 'sl-31s',
        bedtime,
        wakeUpTime: Timestamp.fromMillis(bedtimeMs + 480 * 60000 + 31000),
        sleepDate: '2026-12-17',
        awakeDurationMinutes: 0,
        sleepDurationMinutes: 481,
        sleepQuality: null,
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      }),
    );
    // Reject wrong rounding (480 for +30s)
    await assertFails(
      setDoc(doc(db, 'users', UID_A, 'sleep_records', 'sl-30s-bad'), {
        recordId: 'sl-30s-bad',
        bedtime,
        wakeUpTime: Timestamp.fromMillis(bedtimeMs + 480 * 60000 + 30000),
        sleepDate: '2026-12-17',
        awakeDurationMinutes: 0,
        sleepDurationMinutes: 480,
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      }),
    );
    // Reject invalid sleepQuality (string, float, 0, 6)
    for (const badQ of ['good', 3.5, 0, 6]) {
      await assertFails(
        setDoc(doc(db, 'users', UID_A, 'sleep_records', 'sl-q-bad'), {
          recordId: 'sl-q-bad',
          bedtime,
          wakeUpTime: Timestamp.fromMillis(bedtimeMs + 480 * 60000),
          sleepDate: '2026-12-17',
          awakeDurationMinutes: 0,
          sleepDurationMinutes: 480,
          sleepQuality: badQ,
          createdAt: serverTimestamp(),
          updatedAt: serverTimestamp(),
        }),
      );
    }
  });
});
