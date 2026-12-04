import { readFileSync } from 'node:fs';
import { test, before, after, beforeEach } from 'node:test';
import {
  initializeTestEnvironment,
  assertFails,
  assertSucceeds,
} from '@firebase/rules-unit-testing';
import {
  doc,
  getDoc,
  setDoc,
  updateDoc,
  deleteDoc,
  runTransaction,
  serverTimestamp,
  deleteField,
  Timestamp,
} from 'firebase/firestore';

let testEnv;

before(async () => {
  testEnv = await initializeTestEnvironment({
    projectId: 'eventnest-cse464',
    firestore: {
      rules: readFileSync('firestore.rules', 'utf8'),
      host: '127.0.0.1',
      port: 8080,
    },
  });
});

beforeEach(async () => {
  await testEnv.clearFirestore();
});

after(async () => {
  await testEnv.cleanup();
});

const futureStart = Timestamp.fromDate(new Date(Date.now() + 3600_000));
const futureEnd = Timestamp.fromDate(new Date(Date.now() + 7200_000));
const pastEnd = Timestamp.fromDate(new Date(Date.now() - 3600_000));

test('blocks unauthenticated reads and writes', async () => {
  const anon = testEnv.unauthenticatedContext().firestore();
  await assertFails(getDoc(doc(anon, 'events/e1')));
  await assertFails(
    setDoc(doc(anon, 'users/u1'), {
      name: 'Anon',
      email: 'anon@iub.edu.bd',
      createdAt: serverTimestamp(),
      attendedCount: 0,
    }),
  );
});

test('user profile creation enforces owner, lowercase email, and zero attendedCount', async () => {
  const alice = testEnv.authenticatedContext('alice', { email: 'alice@iub.edu.bd' }).firestore();
  const bob = testEnv.authenticatedContext('bob', { email: 'bob@iub.edu.bd' }).firestore();

  // Wrong email case -> denied
  await assertFails(
    setDoc(doc(alice, 'users/alice'), {
      name: 'Alice',
      email: 'Alice@iub.edu.bd',
      createdAt: serverTimestamp(),
      attendedCount: 0,
    }),
  );

  // Valid create -> succeeds
  await assertSucceeds(
    setDoc(doc(alice, 'users/alice'), {
      name: 'Alice',
      email: 'alice@iub.edu.bd',
      createdAt: serverTimestamp(),
      attendedCount: 0,
    }),
  );

  // Bob cannot read Alice's profile
  await assertFails(getDoc(doc(bob, 'users/alice')));

  // Alice cannot tamper with her own attendedCount
  await assertFails(updateDoc(doc(alice, 'users/alice'), { attendedCount: 5 }));
});

test('organizer can create/edit/cancel, non-organizer cannot', async () => {
  const org = testEnv.authenticatedContext('org1', { email: 'org@iub.edu.bd' }).firestore();
  const other = testEnv.authenticatedContext('u2', { email: 'u2@iub.edu.bd' }).firestore();

  await assertSucceeds(
    setDoc(doc(org, 'events/e1'), {
      title: 'Tech Talk',
      titleLower: 'tech talk',
      description: 'Flutter & Firebase',
      category: 'Tech',
      venue: 'Auditorium',
      organizerId: 'org1',
      organizerName: 'Organizer',
      startAt: futureStart,
      endAt: futureEnd,
      capacity: 1,
      goingCount: 0,
      waitingCount: 0,
      status: 'active',
      createdAt: serverTimestamp(),
    }),
  );

  // Non-organizer cannot edit or cancel
  await assertFails(updateDoc(doc(other, 'events/e1'), { status: 'cancelled' }));
  // Organizer can cancel
  await assertSucceeds(updateDoc(doc(org, 'events/e1'), { status: 'cancelled' }));
});

test('atomic RSVP going -> waiting -> waitlist full -> leave promotion -> check-in', async () => {
  await testEnv.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    await setDoc(doc(db, 'users/u1'), {
      name: 'User 1',
      email: 'u1@iub.edu.bd',
      createdAt: serverTimestamp(),
      attendedCount: 0,
    });
    await setDoc(doc(db, 'users/u2'), {
      name: 'User 2',
      email: 'u2@iub.edu.bd',
      createdAt: serverTimestamp(),
      attendedCount: 0,
    });
    await setDoc(doc(db, 'events/e1'), {
      title: 'AI Meetup',
      titleLower: 'ai meetup',
      description: 'Campus AI',
      category: 'Tech',
      venue: 'Room 201',
      organizerId: 'org1',
      organizerName: 'Org',
      startAt: futureStart,
      endAt: futureEnd,
      capacity: 1,
      goingCount: 0,
      waitingCount: 0,
      status: 'active',
      createdAt: serverTimestamp(),
    });
  });

  const u1 = testEnv.authenticatedContext('u1', { email: 'u1@iub.edu.bd' }).firestore();
  const u2 = testEnv.authenticatedContext('u2', { email: 'u2@iub.edu.bd' }).firestore();
  const u3 = testEnv.authenticatedContext('u3', { email: 'u3@iub.edu.bd' }).firestore();
  const org = testEnv.authenticatedContext('org1', { email: 'org@iub.edu.bd' }).firestore();

  // u1 joins as going
  await assertSucceeds(
    runTransaction(u1, async (tx) => {
      tx.set(doc(u1, 'events/e1/attendees/u1'), {
        userName: 'User 1',
        state: 'going',
        joinedAt: serverTimestamp(),
        checkedIn: false,
        checkedInAt: null,
      });
      tx.set(doc(u1, 'users/u1/myEvents/e1'), {
        title: 'AI Meetup',
        startAt: futureStart,
        state: 'going',
      });
      tx.update(doc(u1, 'events/e1'), { goingCount: 1, waitingCount: 0 });
    }),
  );

  // u2 joins as waiting (#1)
  await assertSucceeds(
    runTransaction(u2, async (tx) => {
      tx.set(doc(u2, 'events/e1/attendees/u2'), {
        userName: 'User 2',
        state: 'waiting',
        waitPosition: 1,
        joinedAt: serverTimestamp(),
        checkedIn: false,
        checkedInAt: null,
      });
      tx.set(doc(u2, 'users/u2/myEvents/e1'), {
        title: 'AI Meetup',
        startAt: futureStart,
        state: 'waiting',
      });
      tx.update(doc(u2, 'events/e1'), { goingCount: 1, waitingCount: 1 });
    }),
  );

  // u3 blocked because maxWaitlist = min(1, 50) = 1 is full
  await assertFails(
    runTransaction(u3, async (tx) => {
      tx.set(doc(u3, 'events/e1/attendees/u3'), {
        userName: 'User 3',
        state: 'waiting',
        waitPosition: 2,
        joinedAt: serverTimestamp(),
        checkedIn: false,
        checkedInAt: null,
      });
      tx.update(doc(u3, 'events/e1'), { goingCount: 1, waitingCount: 2 });
    }),
  );

  // u1 leaves -> u2 promoted to going in same transaction
  await assertSucceeds(
    runTransaction(u1, async (tx) => {
      tx.update(doc(u1, 'events/e1/attendees/u2'), {
        state: 'going',
        waitPosition: deleteField(),
      });
      tx.set(doc(u1, 'users/u2/myEvents/e1'), {
        title: 'AI Meetup',
        startAt: futureStart,
        state: 'going',
      });
      tx.delete(doc(u1, 'events/e1/attendees/u1'));
      tx.delete(doc(u1, 'users/u1/myEvents/e1'));
      tx.update(doc(u1, 'events/e1'), { goingCount: 1, waitingCount: 0 });
    }),
  );

  // Organizer checks in u2 -> attendedCount increments to 1
  await assertSucceeds(
    runTransaction(org, async (tx) => {
      tx.update(doc(org, 'events/e1/attendees/u2'), {
        checkedIn: true,
        checkedInAt: serverTimestamp(),
      });
      tx.update(doc(org, 'users/u2'), {
        attendedCount: 1,
        lastCheckInEventId: 'e1',
      });
    }),
  );
});

test('blocks joining an ended event', async () => {
  await testEnv.withSecurityRulesDisabled(async (ctx) => {
    await setDoc(doc(ctx.firestore(), 'events/past1'), {
      title: 'Past Event',
      titleLower: 'past event',
      description: 'Ended',
      category: 'Social',
      venue: 'Quad',
      organizerId: 'org1',
      organizerName: 'Org',
      startAt: pastEnd,
      endAt: pastEnd,
      capacity: 10,
      goingCount: 0,
      waitingCount: 0,
      status: 'active',
      createdAt: serverTimestamp(),
    });
  });

  const u1 = testEnv.authenticatedContext('u1', { email: 'u1@iub.edu.bd' }).firestore();
  await assertFails(
    runTransaction(u1, async (tx) => {
      tx.set(doc(u1, 'events/past1/attendees/u1'), {
        userName: 'User 1',
        state: 'going',
        joinedAt: serverTimestamp(),
        checkedIn: false,
        checkedInAt: null,
      });
      tx.update(doc(u1, 'events/past1'), { goingCount: 1, waitingCount: 0 });
    }),
  );
});
