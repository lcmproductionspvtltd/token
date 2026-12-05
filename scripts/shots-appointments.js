'use strict';
// Temporary (appt-shots branch): three appointments for Ravi Kumar on the local demo server.
const BASE = process.argv[2] || 'http://127.0.0.1:3000';
async function call(method, path, body, token) {
  const res = await fetch(BASE + path, {
    method,
    headers: { 'Content-Type': 'application/json', ...(token ? { Authorization: `Bearer ${token}` } : {}) },
    body: body ? JSON.stringify(body) : undefined,
  });
  const data = await res.json().catch(() => ({}));
  if (!res.ok) throw new Error(`${method} ${path} → ${res.status} ${data.error || ''}`);
  return data;
}
(async () => {
  const owner = (await call('POST', '/api/login', { username: 'owner', password: 'Owner@123' })).token;
  const data = await call('GET', '/api/owner/data', null, owner);
  const branchId = data.branches[0].id;
  const service = Object.fromEntries(data.services.map((s) => [s.name, s.id]));
  const ravi = data.staff.find((s) => s.name === 'Ravi Kumar').id;
  const at = (min) => new Date(Date.now() + min * 60_000).toISOString();
  for (const [name, mobile, svc, min] of [
    ['Fatima Sheikh', '9800000031', 'Haircut & Style', 10],
    ['Arjun Menon', '9800000032', 'Hair Colour', 130],
    ['Meera Joseph', '9800000033', 'Beard Trim', 220],
  ]) {
    await call('POST', '/api/public/book', {
      branchId, name, mobile, appointmentAt: at(min),
      items: [{ serviceId: service[svc], staffId: ravi }],
    });
  }
  console.log('3 appointments booked');
})().catch((e) => { console.error(e.message); process.exit(1); });
