/*
 * Copyright (c) 2016-present Invertase Limited & Contributors
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this library except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *   http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 *
 */
const { wipe } = require('./helpers');
const COLLECTION = 'firestore';

describe('firestore.FieldValue', function () {
  before(function () {
    return wipe();
  });

  describe('modular', function () {
    it('should throw if constructed manually', function () {
      const { FieldValue } = firestoreModular;

      try {
        new FieldValue();
        return Promise.reject(new Error('Did not throw an Error.'));
      } catch (error) {
        error.message.should.containEql('constructor is private');
        return Promise.resolve();
      }
    });

    describe('isEqual()', function () {
      it('throws if other is not a FieldValue', function () {
        const { increment } = firestoreModular;

        try {
          increment(1).isEqual(1);
          return Promise.reject(new Error('Did not throw an Error.'));
        } catch (error) {
          error.message.should.containEql("'other' expected a FieldValue instance");
          return Promise.resolve();
        }
      });

      it('returns false if not equal', function () {
        const { increment, arrayRemove } = firestoreModular;

        const fv = increment(1);

        const fieldValue1 = increment(2);
        const fieldValue2 = arrayRemove('123');

        const eql1 = fv.isEqual(fieldValue1);
        const eql2 = fv.isEqual(fieldValue2);

        eql1.should.be.False();
        eql2.should.be.False();
      });

      it('returns true if equal', function () {
        const { arrayUnion } = firestoreModular;

        const fv = arrayUnion(1, '123', 3);

        const fieldValue1 = arrayUnion(1, '123', 3);

        const eql1 = fv.isEqual(fieldValue1);

        eql1.should.be.True();
      });
    });

    describe('increment()', function () {
      it('throws if value is not a number', function () {
        const { increment } = firestoreModular;

        try {
          increment('1');
          return Promise.reject(new Error('Did not throw an Error.'));
        } catch (error) {
          error.message.should.containEql("'n' expected a number value");
          return Promise.resolve();
        }
      });

      it('increments a number if it exists', async function () {
        const { getFirestore, doc, setDoc, updateDoc, getDoc, increment, deleteDoc } =
          firestoreModular;
        const db = getFirestore();

        const ref = doc(db, `${COLLECTION}/increment`);
        await setDoc(ref, { foo: 2 });
        await updateDoc(ref, { foo: increment(1) });
        const snapshot = await getDoc(ref);
        snapshot.data().foo.should.equal(3);
        await deleteDoc(ref);
      });

      it('keeps an integer field an integer', async function () {
        const { getFirestore, doc, setDoc, updateDoc, getDoc, increment, deleteDoc } =
          firestoreModular;
        const db = getFirestore();

        // security rules only accept writes to this collection when `foo` is an integer
        const ref = doc(db, 'firestore-integer-only/increment');
        await setDoc(ref, { foo: 7000 });
        await updateDoc(ref, { foo: increment(-315) });
        const snapshot = await getDoc(ref);
        snapshot.data().foo.should.equal(6685);
        await deleteDoc(ref);
      });

      it('sets the value if it doesnt exist or being set', async function () {
        const { getFirestore, doc, setDoc, getDoc, increment, deleteDoc } = firestoreModular;
        const db = getFirestore();

        const ref = doc(db, `${COLLECTION}/increment`);
        await setDoc(ref, { foo: increment(1) });
        const snapshot = await getDoc(ref);
        snapshot.data().foo.should.equal(1);
        await deleteDoc(ref);
      });
    });

    describe('serverTime()', function () {
      it('sets a new server time value', async function () {
        const { getFirestore, doc, setDoc, getDoc, serverTimestamp, deleteDoc } = firestoreModular;
        const db = getFirestore();

        const ref = doc(db, `${COLLECTION}/servertime`);
        await setDoc(ref, { foo: serverTimestamp() });
        const snapshot = await getDoc(ref);
        snapshot.data().foo.seconds.should.be.a.Number();
        await deleteDoc(ref);
      });

      it('updates a server time value', async function () {
        const { getFirestore, doc, setDoc, updateDoc, getDoc, serverTimestamp, deleteDoc } =
          firestoreModular;
        const db = getFirestore();

        const ref = doc(db, `${COLLECTION}/servertime`);
        await setDoc(ref, { foo: serverTimestamp() });
        const snapshot1 = await getDoc(ref);
        snapshot1.data().foo.nanoseconds.should.be.a.Number();
        const current = snapshot1.data().foo.nanoseconds;
        await Utils.sleep(100);
        await updateDoc(ref, { foo: serverTimestamp() });
        const snapshot2 = await getDoc(ref);
        snapshot2.data().foo.nanoseconds.should.be.a.Number();
        should.equal(current === snapshot2.data().foo.nanoseconds, false);
        await deleteDoc(ref);
      });
    });

    describe('delete()', function () {
      it('removes a value', async function () {
        const { getFirestore, doc, setDoc, updateDoc, getDoc, deleteDoc, deleteField } =
          firestoreModular;
        const db = getFirestore();

        const ref = doc(db, `${COLLECTION}/valuedelete`);
        await setDoc(ref, { foo: 'bar', bar: 'baz' });
        await updateDoc(ref, { bar: deleteField() });
        const snapshot = await getDoc(ref);
        snapshot.data().should.eql(jet.contextify({ foo: 'bar' }));
        await deleteDoc(ref);
      });
    });

    describe('arrayUnion()', function () {
      it('throws if attempting to use own class', function () {
        const { arrayUnion, serverTimestamp } = firestoreModular;

        try {
          arrayUnion(serverTimestamp());
          return Promise.reject(new Error('Did not throw an Error.'));
        } catch (error) {
          error.message.should.containEql(
            'FieldValue instance cannot be used with other FieldValue methods',
          );
          return Promise.resolve();
        }
      });

      it('throws if using nested arrays', function () {
        const { arrayUnion } = firestoreModular;

        try {
          arrayUnion([1]);
          return Promise.reject(new Error('Did not throw an Error.'));
        } catch (error) {
          error.message.should.containEql('Nested arrays are not supported');
          return Promise.resolve();
        }
      });

      it('updates an existing array', async function () {
        const { getFirestore, doc, setDoc, updateDoc, getDoc, arrayUnion, deleteDoc } =
          firestoreModular;
        const db = getFirestore();

        const ref = doc(db, `${COLLECTION}/arrayunion`);
        await setDoc(ref, {
          foo: [1, 2],
        });
        await updateDoc(ref, {
          foo: arrayUnion(3, 4),
        });
        const snapshot = await getDoc(ref);
        const expected = [1, 2, 3, 4];
        snapshot.data().foo.should.eql(jet.contextify(expected));
        await deleteDoc(ref);
      });

      it('sets an array if existing value isnt an array with update', async function () {
        const { getFirestore, doc, setDoc, updateDoc, getDoc, arrayUnion, deleteDoc } =
          firestoreModular;
        const db = getFirestore();

        const ref = doc(db, `${COLLECTION}/arrayunion`);
        await setDoc(ref, {
          foo: 123,
        });
        await updateDoc(ref, {
          foo: arrayUnion(3, 4),
        });
        const snapshot = await getDoc(ref);
        const expected = [3, 4];
        snapshot.data().foo.should.eql(jet.contextify(expected));
        await deleteDoc(ref);
      });

      it('sets an existing array to the new array with set', async function () {
        const { getFirestore, doc, setDoc, getDoc, arrayUnion, deleteDoc } = firestoreModular;
        const db = getFirestore();

        const ref = doc(db, `${COLLECTION}/arrayunion`);
        await setDoc(ref, {
          foo: [1, 2],
        });
        await setDoc(ref, {
          foo: arrayUnion(3, 4),
        });
        const snapshot = await getDoc(ref);
        const expected = [3, 4];
        snapshot.data().foo.should.eql(jet.contextify(expected));
        await deleteDoc(ref);
      });
    });

    describe('arrayRemove()', function () {
      it('throws if attempting to use own class', function () {
        const { arrayRemove, serverTimestamp } = firestoreModular;

        try {
          arrayRemove(serverTimestamp());
          return Promise.reject(new Error('Did not throw an Error.'));
        } catch (error) {
          error.message.should.containEql(
            'FieldValue instance cannot be used with other FieldValue methods',
          );
          return Promise.resolve();
        }
      });

      it('throws if using nested arrays', function () {
        const { arrayRemove } = firestoreModular;

        try {
          arrayRemove([1]);
          return Promise.reject(new Error('Did not throw an Error.'));
        } catch (error) {
          error.message.should.containEql('Nested arrays are not supported');
          return Promise.resolve();
        }
      });

      it('removes items in an array', async function () {
        const { getFirestore, doc, setDoc, updateDoc, getDoc, arrayRemove, deleteDoc } =
          firestoreModular;
        const db = getFirestore();

        const ref = doc(db, `${COLLECTION}/arrayremove`);
        await setDoc(ref, {
          foo: [1, 2, 3, 4],
        });
        await updateDoc(ref, {
          foo: arrayRemove(3, 4),
        });
        const snapshot = await getDoc(ref);
        const expected = [1, 2];
        snapshot.data().foo.should.eql(jet.contextify(expected));
        await deleteDoc(ref);
      });

      it('removes all items in the array if existing value isnt array with update', async function () {
        const { getFirestore, doc, setDoc, updateDoc, getDoc, arrayRemove, deleteDoc } =
          firestoreModular;
        const db = getFirestore();

        const ref = doc(db, `${COLLECTION}/arrayunion`);
        await setDoc(ref, {
          foo: 123,
        });
        await updateDoc(ref, {
          foo: arrayRemove(3, 4),
        });
        const snapshot = await getDoc(ref);
        const expected = [];
        snapshot.data().foo.should.eql(jet.contextify(expected));
        await deleteDoc(ref);
      });

      it('removes all items in the array if existing value isnt array with set', async function () {
        const { getFirestore, doc, setDoc, getDoc, arrayRemove, deleteDoc } = firestoreModular;
        const db = getFirestore();

        const ref = doc(db, `${COLLECTION}/arrayunion`);
        await setDoc(ref, {
          foo: 123,
        });
        await setDoc(ref, {
          foo: arrayRemove(3, 4),
        });
        const snapshot = await getDoc(ref);
        const expected = [];
        snapshot.data().foo.should.eql(jet.contextify(expected));
        await deleteDoc(ref);
      });
    });
  });
});
