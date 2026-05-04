// 
// Cinema Management System  Live API Client
// 

const API = '';  // same origin

async function api(path, opts = {}) {
  const res = await fetch(API + path, {
    headers: { 'Content-Type': 'application/json' },
    ...opts,
    body: opts.body ? JSON.stringify(opts.body) : undefined,
  });
  const data = await res.json();
  if (!res.ok) throw new Error(data.error || 'Request failed');
  return data;
}

//  Helpers 
function fmtPrice(p) { return Number(p).toLocaleString('en-US') + ' VND'; }
function fmtDate(d) { if (!d) return ''; const [y,m,day] = d.split('-'); return `${day}/${m}/${y}`; }
function fmtTime(t) { if (!t) return ''; return t.substring(0,5); }
function roomTypeBadge(t) {
  const map = {IMAX:'badge-indigo',VIP:'badge-gold','4DX':'badge-vermillion',Standard:'badge-jade'};
  return `<span class="badge ${map[t]||'badge-indigo'}">${t}</span>`;
}
function availBadge(a, c) {
  const avail = Number(a), cap = Number(c);
  if (avail===0) return '<span class="badge badge-vermillion">Sold Out</span>';
  if (avail/cap<0.15) return '<span class="badge badge-vermillion">Almost Full</span>';
  return `<span class="badge badge-jade">${avail} seats left</span>`;
}
function toast(msg, type='success') {
  const el = document.createElement('div');
  el.className = `toast ${type}`; el.textContent = msg;
  document.getElementById('toast-container').appendChild(el);
  setTimeout(() => el.remove(), 3500);
}
function closeModal() {
  const m = document.querySelector('.modal-overlay');
  if (m) m.remove();
}

//  State 
let state = {
  selectedScreening: null, selectedSeats: {},
  customerName: '', customerPhone: '', customerEmail: '',
  paymentMethod: 'Cash', currentStep: 1, currentAdminTab: 'movies',
};

function getSelectedSeatIds() {
  return Object.keys(state.selectedSeats).map(id => Number(id));
}

function getSelectedSeatLabels() {
  return Object.values(state.selectedSeats);
}

function sortSeatLabels(labels) {
  return labels.slice().sort((a, b) => {
    const ra = a[0] || '';
    const rb = b[0] || '';
    if (ra !== rb) return ra.localeCompare(rb);
    const na = parseInt(a.slice(1), 10) || 0;
    const nb = parseInt(b.slice(1), 10) || 0;
    return na - nb;
  });
}

function calcTotal() {
  if (!state.selectedScreening) return 0;
  const count = getSelectedSeatIds().length;
  return Number(state.selectedScreening.Price) * count;
}

function ensureTotalsPanel(stepId, panelId, title) {
  if (document.getElementById(panelId)) return;
  const step = document.getElementById(stepId);
  if (!step) return;
  const panel = document.createElement('div');
  panel.className = 'panel booking-total-panel';
  panel.innerHTML = `
    <div class="panel-title">${title}</div>
    <div class="summary" id="${panelId}"></div>`;
  const btnRow = step.querySelector('.btn-row');
  if (btnRow) step.insertBefore(panel, btnRow);
  else step.appendChild(panel);
}

function renderBookingTotals() {
  ensureTotalsPanel('booking-step-2', 'booking-total-2', 'Selection Total');
  ensureTotalsPanel('booking-step-3', 'booking-total-3', 'Booking Total');
  const labels = sortSeatLabels(getSelectedSeatLabels());
  const count = labels.length;
  const total = calcTotal();
  const seatText = labels.length ? labels.join(', ') : 'None';
  const html = `
    <div class="summary-row"><span class="summary-label">Seats</span><span class="summary-value summary-seats">${seatText}</span></div>
    <div class="summary-row"><span class="summary-label">Quantity</span><span class="summary-value">${count}</span></div>
    <div class="summary-row summary-total"><span class="summary-label">Total</span><span class="summary-value">${fmtPrice(total)}</span></div>`;
  const el2 = document.getElementById('booking-total-2');
  if (el2) el2.innerHTML = html;
  const el3 = document.getElementById('booking-total-3');
  if (el3) el3.innerHTML = html;
}

//  Tab Navigation 
function switchTab(tab) {
  document.querySelectorAll('.screen').forEach(s => s.classList.remove('active'));
  document.querySelectorAll('.nav-btn').forEach(b => b.classList.remove('active'));
  document.getElementById(`screen-${tab}`).classList.add('active');
  const tabs = ['screenings','booking','cancel','lookup'];
  const idx = tabs.indexOf(tab);
  if (idx >= 0) document.querySelectorAll('.nav-btn')[idx].classList.add('active');
  if (tab === 'screenings') loadScreenings();
  if (tab === 'booking') { resetBookingFlow(); loadBookingScreenings(); }
}

//  Screening Card Renderer 
function renderScreeningCard(sc, onclick) {
  const avail = Number(sc.AvailableSeats), cap = Number(sc.Capacity);
  const pct = cap > 0 ? Math.round((cap - avail) / cap * 100) : 0;
  return `
    <div class="screening-card" onclick="${onclick}">
      <div style="display:flex;align-items:flex-start;justify-content:space-between;margin-bottom:4px">
        <div class="card-movie">${sc.MovieTitle}</div>
        ${roomTypeBadge(sc.RoomType)}
      </div>
      <div class="card-meta"><span class="badge badge-jade" style="font-size:9px">${sc.Genre}</span></div>
      <div class="card-info">
        <div class="card-info-item"><div class="card-info-label">Date</div><div class="card-info-value">${fmtDate(sc.ScreeningDate)}</div></div>
        <div class="card-info-item"><div class="card-info-label">Time</div><div class="card-info-value">${fmtTime(sc.ScreeningTime)}</div></div>
        <div class="card-info-item"><div class="card-info-label">Venue</div><div class="card-info-value" style="font-size:12px">${sc.RoomName}</div></div>
        <div class="card-info-item"><div class="card-info-label">Occupancy</div><div class="card-info-value">${pct}%</div></div>
      </div>
      <div class="card-available">
        ${availBadge(avail, cap)}
        <div class="price-tag">${fmtPrice(sc.Price)}</div>
      </div>
    </div>`;
}

//  Screenings Tab 
async function loadScreenings() {
  try {
    const data = await api('/api/screenings?upcoming=true');
    document.getElementById('screening-grid').innerHTML = data.length
      ? data.map(sc => renderScreeningCard(sc, `startBooking(${sc.ScreeningID})`)).join('')
      : '<div class="loading">No upcoming screenings found.</div>';
  } catch(e) { document.getElementById('screening-grid').innerHTML = `<div class="loading">Error: ${e.message}</div>`; }
}

//  Booking Flow 
async function loadBookingScreenings() {
  try {
    const data = await api('/api/screenings?upcoming=true');
    document.getElementById('booking-screening-grid').innerHTML = data.length
      ? data.map(sc => renderScreeningCard(sc, `selectScreening(${sc.ScreeningID})`)).join('')
      : '<div class="loading">No screenings available.</div>';
  } catch(e) { toast(e.message, 'error'); }
}

function startBooking(sid) { switchTab('booking'); setTimeout(() => selectScreening(sid), 100); }

function resetBookingFlow() {
  state = {...state, selectedScreening:null, selectedSeats:{},
    customerName:'', customerPhone:'', customerEmail:'', paymentMethod:'Cash', currentStep:1};
  goBookingStep(1);
}

function goBookingStep(n) {
  for (let i=1;i<=5;i++) { const el=document.getElementById(`booking-step-${i}`); if(el) el.style.display=i===n?'':'none'; }
  for (let i=1;i<=4;i++) { const s=document.getElementById(`step-${i}`); if(!s) continue; s.classList.remove('active','done'); if(i<n) s.classList.add('done'); else if(i===n) s.classList.add('active'); }
  state.currentStep = n;
  if (n === 2 || n === 3) renderBookingTotals();
}

async function selectScreening(id) {
  try {
    const sc = await api(`/api/screenings/${id}`);
    state.selectedScreening = sc;
    state.selectedSeats = {};
    const infoHtml = `<div class="sel-movie">${sc.MovieTitle}</div><div class="sel-meta">${fmtDate(sc.ScreeningDate)} <span></span> ${fmtTime(sc.ScreeningTime)} <span></span> ${sc.RoomName} <span></span> ${fmtPrice(sc.Price)}</div>`;
    document.getElementById('sel-screening-info-2').innerHTML = infoHtml;
    document.getElementById('sel-screening-info-3').innerHTML = infoHtml;
    await renderSeatMap(id);
    document.getElementById('btn-next-2').disabled = true;
    renderBookingTotals();
    goBookingStep(2);
  } catch(e) { toast(e.message, 'error'); }
}

async function renderSeatMap(screeningId) {
  try {
    const data = await api(`/api/screenings/${screeningId}/seats`);
    const seats = data.seats, bookedIds = new Set(data.booked_seat_ids);
    const selectedIds = new Set(getSelectedSeatIds());
    const rows = {};
    seats.forEach(s => { const r = s.SeatRow; if(!rows[r]) rows[r]=[]; rows[r].push(s); });
    const grid = document.getElementById('seat-grid');
    grid.innerHTML = Object.keys(rows).sort().map(row => {
      const rs = rows[row].sort((a,b) => a.SeatNumber - b.SeatNumber);
      return `<div class="seat-row"><div class="seat-row-label">${row}</div>${rs.map(s => {
        const taken = bookedIds.has(s.SeatID);
        const sel = selectedIds.has(s.SeatID);
        let cls = 'seat ' + (s.SeatType||'Standard').toLowerCase();
        if(taken) cls+=' taken'; if(sel) cls+=' selected';
        const label = `${s.SeatRow}${s.SeatNumber}`;
        const oc = taken ? '' : `onclick="toggleSeat(${s.SeatID},'${label}')"`;
        return `<div class="${cls}" ${oc} title="${label}  ${s.SeatType}">${label}</div>`;
      }).join('')}</div>`;
    }).join('');
  } catch(e) { toast('Could not load seats: '+e.message, 'error'); }
}

function toggleSeat(seatId, label) {
  if (state.selectedSeats[seatId]) delete state.selectedSeats[seatId];
  else state.selectedSeats[seatId] = label;
  renderSeatMap(state.selectedScreening.ScreeningID);
  document.getElementById('btn-next-2').disabled = getSelectedSeatIds().length === 0;
  renderBookingTotals();
}

function selectPayment(el, method) {
  document.querySelectorAll('.pay-option').forEach(o => o.classList.remove('selected'));
  el.classList.add('selected'); state.paymentMethod = method;
}

function goBookingStep3to4() {
  if (getSelectedSeatIds().length === 0) { toast('Please select at least one seat.','error'); return; }
  const name = document.getElementById('cust-name').value.trim();
  const phone = document.getElementById('cust-phone').value.trim();
  const email = document.getElementById('cust-email').value.trim();
  if (!name||!email) { toast('Please enter your name and email.','error'); return; }
  if (!email.includes('@')) { toast('Please enter a valid email.','error'); return; }
  state.customerName=name; state.customerPhone=phone; state.customerEmail=email;
  goBookingStep(4); renderBookingSummary();
}

function renderBookingSummary() {
  const sc = state.selectedScreening;
  const labels = sortSeatLabels(getSelectedSeatLabels());
  const total = calcTotal();
  document.getElementById('booking-summary').innerHTML = `
    <div class="summary-row"><span class="summary-label">Film</span><span class="summary-value">${sc.MovieTitle}</span></div>
    <div class="summary-row"><span class="summary-label">Date & Time</span><span class="summary-value">${fmtDate(sc.ScreeningDate)} at ${fmtTime(sc.ScreeningTime)}</span></div>
    <div class="summary-row"><span class="summary-label">Venue</span><span class="summary-value">${sc.RoomName}</span></div>
    <div class="summary-row"><span class="summary-label">Seats</span><span class="summary-value summary-seats">${labels.join(', ')}</span></div>
    <div class="summary-row"><span class="summary-label">Quantity</span><span class="summary-value">${labels.length}</span></div>
    <div class="summary-row"><span class="summary-label">Customer</span><span class="summary-value">${state.customerName}</span></div>
    <div class="summary-row"><span class="summary-label">Email</span><span class="summary-value">${state.customerEmail}</span></div>
    <div class="summary-row"><span class="summary-label">Payment</span><span class="summary-value">${state.paymentMethod}</span></div>
    <div class="summary-row summary-total"><span class="summary-label">Total</span><span class="summary-value">${fmtPrice(total)}</span></div>`;
}

async function confirmBooking() {
  const sc = state.selectedScreening;
  const seatIds = getSelectedSeatIds();
  const seatLabels = sortSeatLabels(getSelectedSeatLabels());
  if (!seatIds.length) { toast('Please select at least one seat.','error'); return; }
  try {
    // Create or find customer first
    let custData;
    try { custData = await api('/api/customers', {method:'POST', body:{name:state.customerName,email:state.customerEmail,phone:state.customerPhone}}); }
    catch(e) {
      // Customer may already exist, search for them
      const custs = await api(`/api/customers?search=${encodeURIComponent(state.customerEmail)}`);
      if (custs.length > 0) custData = {CustomerID: custs[0].CustomerID};
      else throw e;
    }
    let ticketIds = [];
    try {
      const result = await api('/api/bookings', {method:'POST', body:{
        customer_id: custData.CustomerID, screening_id: sc.ScreeningID,
        seat_ids: seatIds, payment_method: state.paymentMethod
      }});
      ticketIds = result.TicketIDs || (result.TicketID ? [result.TicketID] : []);
    } catch (e) {
      if ((e.message || '').includes('seat_id')) {
        for (const sid of seatIds) {
          const r = await api('/api/bookings', {method:'POST', body:{
            customer_id: custData.CustomerID, screening_id: sc.ScreeningID,
            seat_id: sid, payment_method: state.paymentMethod
          }});
          if (r.TicketID) ticketIds.push(r.TicketID);
          else if (r.TicketIDs) ticketIds.push(...r.TicketIDs);
        }
      } else {
        throw e;
      }
    }
    const ticketText = ticketIds.map(id => `#${String(id).padStart(4,'0')}`).join(', ');
    const total = calcTotal();
    goBookingStep(5);
    document.getElementById('ticket-stub-display').innerHTML = `
      <div class="ticket-id">${ticketText || 'Ticket Confirmed'}</div>
      <div class="ticket-dashes"></div>
      <div style="display:grid;grid-template-columns:1fr 1fr;gap:12px;text-align:left">
        <div><div style="font-size:10px;letter-spacing:2px;color:rgba(245,238,216,0.4);text-transform:uppercase;margin-bottom:4px">Film</div><div style="font-size:14px;font-family:var(--font-display)">${sc.MovieTitle}</div></div>
        <div><div style="font-size:10px;letter-spacing:2px;color:rgba(245,238,216,0.4);text-transform:uppercase;margin-bottom:4px">Seats</div><div style="font-size:14px;color:var(--gold)">${seatLabels.join(', ')}</div></div>
        <div><div style="font-size:10px;letter-spacing:2px;color:rgba(245,238,216,0.4);text-transform:uppercase;margin-bottom:4px">Date</div><div style="font-size:13px">${fmtDate(sc.ScreeningDate)}  ${fmtTime(sc.ScreeningTime)}</div></div>
        <div><div style="font-size:10px;letter-spacing:2px;color:rgba(245,238,216,0.4);text-transform:uppercase;margin-bottom:4px">Paid</div><div style="font-size:13px;color:var(--jade-light)">${fmtPrice(total)}</div></div>
      </div>
      <div class="ticket-dashes"></div>
      <div style="font-size:11px;color:rgba(245,238,216,0.35);letter-spacing:1px">${state.customerName}  ${state.paymentMethod}</div>`;
    toast(`Tickets confirmed: ${ticketText}`, 'success');
  } catch(e) { toast('Booking failed: '+e.message, 'error'); }
}

// Patch step 34 validation
document.addEventListener('DOMContentLoaded', () => {
  document.querySelectorAll('[onclick="goBookingStep(4)"]').forEach(btn => { btn.onclick = goBookingStep3to4; });
  loadScreenings();
});

// 
// Cancel Flow
// 
let cancelTargetId = null;

async function lookupCancelTicket() {
  const id = parseInt(document.getElementById('cancel-ticket-id').value);
  if (!id) { toast('Please enter a ticket ID.','error'); return; }
  try {
    const t = await api(`/api/tickets/${id}`);
    cancelTargetId = id;
    const result = document.getElementById('cancel-result');
    const details = document.getElementById('cancel-ticket-details');
    const btnCancel = document.getElementById('btn-confirm-cancel');
    if (t.Status !== 'Booked') {
      details.innerHTML = `<div style="color:rgba(192,57,43,0.8);font-size:13px">Ticket #${id} status is "${t.Status}" and cannot be cancelled.</div>`;
      btnCancel.style.display = 'none';
    } else {
      btnCancel.style.display = '';
      details.innerHTML = `<div style="display:grid;grid-template-columns:1fr 1fr;gap:10px;font-size:13px">
        <div><div style="font-size:10px;letter-spacing:2px;color:rgba(245,238,216,0.4);text-transform:uppercase;margin-bottom:3px">Film</div><div style="font-family:var(--font-display);font-size:16px">${t.MovieTitle}</div></div>
        <div><div style="font-size:10px;letter-spacing:2px;color:rgba(245,238,216,0.4);text-transform:uppercase;margin-bottom:3px">Seat</div><div style="color:var(--gold)">${t.SeatRow}${t.SeatNumber}</div></div>
        <div><div style="font-size:10px;letter-spacing:2px;color:rgba(245,238,216,0.4);text-transform:uppercase;margin-bottom:3px">Date</div><div>${fmtDate(t.ScreeningDate)}  ${fmtTime(t.ScreeningTime)}</div></div>
        <div><div style="font-size:10px;letter-spacing:2px;color:rgba(245,238,216,0.4);text-transform:uppercase;margin-bottom:3px">Customer</div><div>${t.CustomerName}</div></div>
        <div><div style="font-size:10px;letter-spacing:2px;color:rgba(245,238,216,0.4);text-transform:uppercase;margin-bottom:3px">Status</div><div><span class="badge badge-jade">${t.Status}</span></div></div>
        <div><div style="font-size:10px;letter-spacing:2px;color:rgba(245,238,216,0.4);text-transform:uppercase;margin-bottom:3px">Refund</div><div style="color:var(--jade-light)">${fmtPrice(t.Price)}</div></div>
      </div>`;
    }
    result.style.display = '';
  } catch(e) { toast(e.message, 'error'); }
}

async function doCancel() {
  if (!cancelTargetId) return;
  try {
    const res = await api('/api/bookings/cancel', {method:'POST', body:{ticket_id:cancelTargetId}});
    toast(`Ticket #${cancelTargetId} cancelled. Refund: ${fmtPrice(res.refund_amount)}`, 'success');
    document.getElementById('cancel-result').style.display = 'none';
    document.getElementById('cancel-ticket-id').value = '';
    cancelTargetId = null;
  } catch(e) { toast('Cancel failed: '+e.message, 'error'); }
}

// 
// Lookup Flow
// 
async function lookupTicket() {
  const id = parseInt(document.getElementById('lookup-ticket-id').value);
  if (!id) { toast('Please enter a ticket ID.','error'); return; }
  const result = document.getElementById('lookup-result');
  const details = document.getElementById('lookup-ticket-details');
  try {
    const t = await api(`/api/tickets/${id}`);
    const statusBadge = {Booked:'badge-jade',Cancelled:'badge-vermillion',Used:'badge-indigo'};
    details.innerHTML = `
      <div style="font-family:var(--font-display);font-size:28px;font-weight:300;color:var(--gold);letter-spacing:3px;margin-bottom:16px;font-style:italic">#${String(t.TicketID).padStart(4,'0')}</div>
      <div style="display:grid;grid-template-columns:1fr 1fr;gap:12px;font-size:13px;margin-bottom:16px">
        <div><div style="font-size:10px;letter-spacing:2px;color:rgba(245,238,216,0.4);text-transform:uppercase;margin-bottom:3px">Film</div><div style="font-family:var(--font-display);font-size:16px">${t.MovieTitle}</div></div>
        <div><div style="font-size:10px;letter-spacing:2px;color:rgba(245,238,216,0.4);text-transform:uppercase;margin-bottom:3px">Status</div><div><span class="badge ${statusBadge[t.Status]||'badge-indigo'}">${t.Status}</span></div></div>
        <div><div style="font-size:10px;letter-spacing:2px;color:rgba(245,238,216,0.4);text-transform:uppercase;margin-bottom:3px">Date</div><div>${fmtDate(t.ScreeningDate)}  ${fmtTime(t.ScreeningTime)}</div></div>
        <div><div style="font-size:10px;letter-spacing:2px;color:rgba(245,238,216,0.4);text-transform:uppercase;margin-bottom:3px">Seat</div><div style="color:var(--gold)">${t.SeatRow}${t.SeatNumber}</div></div>
        <div><div style="font-size:10px;letter-spacing:2px;color:rgba(245,238,216,0.4);text-transform:uppercase;margin-bottom:3px">Venue</div><div>${t.RoomName}</div></div>
        <div><div style="font-size:10px;letter-spacing:2px;color:rgba(245,238,216,0.4);text-transform:uppercase;margin-bottom:3px">Customer</div><div>${t.CustomerName}</div></div>
        <div><div style="font-size:10px;letter-spacing:2px;color:rgba(245,238,216,0.4);text-transform:uppercase;margin-bottom:3px">Price</div><div style="color:var(--jade-light)">${fmtPrice(t.Price)}</div></div>
      </div>
      ${t.Status==='Booked'?`<button class="btn btn-ghost" style="font-size:11px" onclick="document.getElementById('cancel-ticket-id').value=${t.TicketID};switchTab('cancel');lookupCancelTicket()">Cancel this ticket </button>`:''}`;
    result.style.display = '';
  } catch(e) { details.innerHTML = `<div style="color:rgba(192,57,43,0.7);font-size:13px">${e.message}</div>`; result.style.display=''; }
}

// 
