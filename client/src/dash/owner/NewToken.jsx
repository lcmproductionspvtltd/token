/* The owner makes a token by hand (a walk-in, or a booking by phone): the branch, the services, who does
   each one (or the first free staff member) and – when appointments are on – a later date and time. */

import { useState } from 'react';
import { api } from '../../core/api.js';
import { money, todayStr, tokenNo } from '../../core/format.js';
import { Field, FormDialog, toast } from '../../core/ui.jsx';

const APPOINTMENT_DAYS = 90;

export function OwnerNewTokenDialog({ d, onClose, onDone }) {
  const branches = d.branches.filter((b) => b.active !== false);
  const [branchId, setBranchId] = useState(branches[0] ? branches[0].id : '');
  const [name, setName] = useState('');
  const [mobile, setMobile] = useState('');
  const [picked, setPicked] = useState({}); // serviceId → staffId ('any' = first free)
  const [later, setLater] = useState(false);
  const [day, setDay] = useState(todayStr());
  const [time, setTime] = useState('');
  const canBookLater = !d.features || d.features.appointments !== false;
  const cur = d.salon.currency;

  const team = d.staff.filter((st) => st.active !== false && st.branchId === branchId);
  const services = d.services.filter(
    (x) =>
      x.active !== false &&
      (!x.branchIds || !x.branchIds.length || x.branchIds.includes(branchId)) &&
      team.some((st) => (st.serviceIds || []).includes(x.id)),
  );
  const priceAt = (x) => (x.branchPrices && x.branchPrices[branchId] != null ? x.branchPrices[branchId] : x.price);
  // Now: staff who are online. A later time: anyone at the branch who does the service.
  const whoCanDo = (x) => team.filter((st) => (st.serviceIds || []).includes(x.id) && (later || st.online));
  const flip = (id) =>
    setPicked((p) => {
      const next = { ...p };
      if (next[id]) delete next[id];
      else next[id] = 'any';
      return next;
    });
  const lastDay = new Date(Date.now() + APPOINTMENT_DAYS * 86_400_000).toISOString().slice(0, 10);

  return (
    <FormDialog
      title="New token"
      submit={later ? 'Book appointment' : 'Create token'}
      width={540}
      onClose={onClose}
      onSubmit={async () => {
        if (!name.trim()) throw new Error('Enter the customer’s name');
        const ids = Object.keys(picked).filter((id) => services.some((x) => x.id === id));
        if (!ids.length) throw new Error('Choose at least one service');
        let appointmentAt;
        if (later) {
          if (!day || !time) throw new Error('Choose the appointment date and time');
          appointmentAt = new Date(`${day}T${time}`).toISOString();
        }
        const r = await api('POST', '/api/owner/tokens', {
          branchId,
          name,
          mobile,
          items: ids.map((serviceId) => ({ serviceId, staffId: picked[serviceId] })),
          appointmentAt,
        });
        toast(`Token ${tokenNo(r.token)} ${later ? 'booked' : 'created'} for ${r.token.customer.name}`);
        onDone(r);
      }}
    >
      {branches.length > 1 && (
        <Field label="Branch">
          <select
            className="input"
            value={branchId}
            onChange={(e) => {
              setBranchId(e.target.value);
              setPicked({});
            }}
          >
            {branches.map((b) => (
              <option key={b.id} value={b.id}>
                {b.name}
              </option>
            ))}
          </select>
        </Field>
      )}
      <div className="form-row">
        <Field label="Customer name *">
          <input value={name} onChange={(e) => setName(e.target.value)} required maxLength={60} autoFocus />
        </Field>
        <Field label="Mobile" hint="Optional – for the customer’s token page.">
          <input type="tel" value={mobile} onChange={(e) => setMobile(e.target.value)} maxLength={20} />
        </Field>
      </div>

      {canBookLater && (
        <div className="newtok-when" role="radiogroup" aria-label="When">
          <label className={later ? '' : 'on'}>
            <input type="radio" name="when" checked={!later} onChange={() => setLater(false)} />
            Now
          </label>
          <label className={later ? 'on' : ''}>
            <input type="radio" name="when" checked={later} onChange={() => setLater(true)} />
            Appointment
          </label>
        </div>
      )}
      {later && (
        <div className="form-row">
          <Field label="Date *">
            <input type="date" className="input" min={todayStr()} max={lastDay} value={day} onChange={(e) => setDay(e.target.value)} required />
          </Field>
          <Field label="Time *">
            <input type="time" className="input" step={900} value={time} onChange={(e) => setTime(e.target.value)} required />
          </Field>
        </div>
      )}

      <fieldset className="newtok-services">
        <legend>Services *</legend>
        {!services.length && <p className="field-hint">No staff at this branch can do a service yet.</p>}
        {services.map((x) => {
          const on = !!picked[x.id];
          const who = whoCanDo(x);
          return (
            <div key={x.id} className={'newtok-svc' + (on ? ' on' : '')}>
              <label>
                <input type="checkbox" checked={on} onChange={() => flip(x.id)} />
                <span>
                  <b>{x.name}</b>
                  <small>
                    {x.duration} min · {money(priceAt(x), cur)}
                  </small>
                </span>
              </label>
              {on && (
                <select
                  className="input sm"
                  aria-label={'Staff for ' + x.name}
                  value={picked[x.id]}
                  onChange={(e) => setPicked({ ...picked, [x.id]: e.target.value })}
                >
                  <option value="any">{who.length ? 'First free staff' : 'No one online now'}</option>
                  {who.map((st) => (
                    <option key={st.id} value={st.id}>
                      {st.name}
                      {st.online ? '' : ' (offline now)'}
                    </option>
                  ))}
                </select>
              )}
            </div>
          );
        })}
      </fieldset>
    </FormDialog>
  );
}
