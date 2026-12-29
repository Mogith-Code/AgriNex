// Checks the security rules in the Firebase emulators: npm run rules
import { after, before, test } from 'node:test'
import { readFileSync } from 'node:fs'
import { assertFails, assertSucceeds, initializeTestEnvironment } from '@firebase/rules-unit-testing'
import { collection, deleteDoc, doc, getDoc, getDocs, query, setDoc, updateDoc, where } from 'firebase/firestore'
import { get, ref, set } from 'firebase/database'
import { getBytes, ref as file, uploadBytes } from 'firebase/storage'

const rules = (name) => readFileSync(new URL(`../${name}`, import.meta.url), 'utf8')

let env, who
before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-agrinex',
    firestore: { rules: rules('firestore.rules') }, database: { rules: rules('database.rules.json') }, storage: { rules: rules('storage.rules') },
  })
  who = { farmer: env.authenticatedContext('f1'), other: env.authenticatedContext('f2'), officer: env.authenticatedContext('o1'), admin: env.authenticatedContext('a1', { role: 'admin' }), device: env.authenticatedContext('d', { deviceId: 'AGX-1' }), nobody: env.unauthenticatedContext() }
  await env.withSecurityRulesDisabled(async (c) => {
    const put = (path, data) => setDoc(doc(c.firestore(), path), data)
    await put('users/f1', { name: 'F', plan: 'Free' })
    await put('officers/o1', { status: 'active', phone: '1' })
    await put('payments/p1', { uid: 'f1' })
    await put('scans/s1', { uid: 'f1' })
    await put('bookings/new', { farmerUid: 'f1', officerUid: 'o1', status: 'requested' })
    await put('bookings/ok', { farmerUid: 'f1', officerUid: 'o1', status: 'accepted' })
    await put('soilReports/r1', { farmerUid: 'f1', officerUid: 'o1' })
    await put('notifications/f1/items/n1', { read: false })
    await put('cropRules/potato', { crop: 'Potato' })
    for (const p of ['alerts/a', 'auditLog/a', 'pushTokens/a', 'admins/a1', 'system/receipts']) await put(p, { uid: 'f1' })
    await set(ref(c.database(), 'devices/AGX-1'), { ownerUid: 'f1', live: { pump: false, mode: 'auto', ts: 1 } })
    await uploadBytes(file(c.storage(), 'leaves/f1/s1.jpg'), new Uint8Array([1]), { contentType: 'image/jpeg' })
  })
})
after(() => env.cleanup())

const can = {
  'users/f1': ['farmer', 'admin'], 'officers/o1': ['officer', 'admin'], 'payments/p1': ['farmer', 'admin'], 'scans/s1': ['farmer', 'admin'],
  'bookings/new': ['farmer', 'admin'], 'bookings/ok': ['farmer', 'officer', 'admin'], 'soilReports/r1': ['farmer', 'officer', 'admin'],
  'notifications/f1/items/n1': ['farmer', 'admin'], 'cropRules/potato': ['farmer', 'other', 'officer', 'admin', 'device'],
  'alerts/a': ['admin'], 'auditLog/a': ['admin'], 'pushTokens/a': [], 'admins/a1': [], 'system/receipts': [],
}
for (const [path, allowed] of Object.entries(can)) {
  test(`${path} is read by ${allowed.join(', ') || 'nobody'}`, async () => {
    for (const [name, c] of Object.entries(who)) await (allowed.includes(name) ? assertSucceeds : assertFails)(getDoc(doc(c.firestore(), path)))
  })
  test(`${path} is changed by nobody, not even an admin`, async () => {
    for (const c of Object.values(who)) {
      const d = doc(c.firestore(), path)
      await assertFails(updateDoc(d, { plan: 'Smart Farm' }))
      await assertFails(deleteDoc(d))
      await assertFails(setDoc(doc(c.firestore(), `${path}x`), { uid: 'f1' }))
    }
  })
}

test('lists only show own records', async () => {
  const list = (c, ...w) => getDocs(query(collection(c.firestore(), 'payments'), ...w))
  await assertSucceeds(list(who.farmer, where('uid', '==', 'f1')))
  await assertFails(list(who.farmer))
  await assertFails(list(who.other, where('uid', '==', 'f1')))
})

test('a device is seen and controlled by its owner only', async () => {
  const live = (c) => get(ref(c.database(), 'devices/AGX-1/live')), send = (c, v) => set(ref(c.database(), 'devices/AGX-1/commands'), v)
  const command = { target: [40, 60], mode: 'auto' }
  for (const c of [who.farmer, who.admin]) { await assertSucceeds(live(c)); await assertSucceeds(send(c, command)) }
  for (const c of [who.other, who.officer, who.nobody]) { await assertFails(live(c)); await assertFails(send(c, command)) }
  await assertFails(send(who.farmer, { waterMinutes: 21 }))
  await assertFails(send(who.farmer, { target: [60, 40] }))
  await assertFails(set(ref(who.other.database(), 'devices/AGX-1/ownerUid'), 'f2'))
})

test('only the device writes readings', async () => {
  const write = (c, id = 'AGX-1') => set(ref(c.database(), `devices/${id}/live`), { pump: true, mode: 'auto', ts: 2 })
  await assertSucceeds(write(who.device))
  await assertFails(write(who.device, 'AGX-2'))
  await assertFails(write(who.farmer))
  await assertSucceeds(get(ref(who.device.database(), 'devices/AGX-1/commands')))
})

test('photos are seen by the owner and the admin, and added by nobody', async () => {
  const see = (c) => getBytes(file(c.storage(), 'leaves/f1/s1.jpg'))
  await assertSucceeds(see(who.farmer))
  await assertSucceeds(see(who.admin))
  await assertFails(see(who.other))
  await assertFails(see(who.nobody))
  await assertFails(uploadBytes(file(who.farmer.storage(), 'leaves/f1/new.jpg'), new Uint8Array([1]), { contentType: 'image/jpeg' }))
})
