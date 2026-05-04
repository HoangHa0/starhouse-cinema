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
function fmtDate(d) { if (!d) return ''; const [y, m, day] = d.split('-'); return `${day}/${m}/${y}`; }
function fmtTime(t) { if (!t) return ''; return t.substring(0, 5); }
function roomTypeBadge(t) {
  const map = { IMAX: 'badge-indigo', VIP: 'badge-gold', '4DX': 'badge-vermillion', Standard: 'badge-jade' };
  return `<span class="badge ${map[t] || 'badge-indigo'}">${t}</span>`;
}
function availBadge(a, c) {
  const avail = Number(a), cap = Number(c);
  if (avail === 0) return '<span class="badge badge-vermillion">Sold Out</span>';
  if (avail / cap < 0.15) return '<span class="badge badge-vermillion">Almost Full</span>';
  return `<span class="badge badge-jade">${avail} seats left</span>`;
}
function toast(msg, type = 'success') {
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
  selectedScreening: null, selectedSeat: null, selectedSeatId: null,
  customerName: '', customerPhone: '', customerEmail: '',
  paymentMethod: 'Cash', currentStep: 1, currentAdminTab: 'movies',
  sorts: {},
  adminData: { movies: [], rooms: [], screenings: [], customers: [] },
  reportData: { today: [], topMovies: [], roomUtil: [] },
  roomUtilStart: '', roomUtilEnd: '',
  movieStart: '', movieEnd: '',
};

function getSortState(key) {
  return state.sorts[key] || { key: null, dir: 'asc' };
}

function toNumber(value) {
  if (value === null || value === undefined) return NaN;
  if (typeof value === 'number') return value;
  if (typeof value === 'boolean') return value ? 1 : 0;
  const cleaned = String(value).replace(/,/g, '').replace(/\s*VND$/i, '').trim();
  const num = Number(cleaned);
  return Number.isNaN(num) ? NaN : num;
}

function sortData(data, sortKey, dir) {
  if (!sortKey) return data;
  const sorted = [...data].sort((a, b) => {
    const av = a[sortKey];
    const bv = b[sortKey];
    if (av == null && bv == null) return 0;
    if (av == null) return 1;
    if (bv == null) return -1;
    const an = toNumber(av);
    const bn = toNumber(bv);
    if (!Number.isNaN(an) && !Number.isNaN(bn)) return an - bn;
    return String(av).localeCompare(String(bv), undefined, { numeric: true, sensitivity: 'base' });
  });
  return dir === 'desc' ? sorted.reverse() : sorted;
}

function renderSortableTh(tableKey, label, key) {
  const sort = getSortState(tableKey);
  const isAsc = sort.key === key && sort.dir === 'asc';
  const isDesc = sort.key === key && sort.dir === 'desc';
  const aria = isAsc ? 'ascending' : isDesc ? 'descending' : 'none';
  return `<th class="sortable" onclick="sortTable('${tableKey}','${key}')" aria-sort="${aria}">
    <span class="sort-wrap">${label}<span class="sort-arrows">
      <span class="sort-arrow${isAsc ? ' active' : ''}">&#9650;</span>
      <span class="sort-arrow${isDesc ? ' active' : ''}">&#9660;</span>
    </span></span></th>`;
}

function renderReportTh(reportKey, label, key) {
  const sort = getSortState(reportKey);
  const isAsc = sort.key === key && sort.dir === 'asc';
  const isDesc = sort.key === key && sort.dir === 'desc';
  const aria = isAsc ? 'ascending' : isDesc ? 'descending' : 'none';
  return `<th class="sortable" onclick="sortReport('${reportKey}','${key}')" aria-sort="${aria}">
    <span class="sort-wrap">${label}<span class="sort-arrows">
      <span class="sort-arrow${isAsc ? ' active' : ''}">&#9650;</span>
      <span class="sort-arrow${isDesc ? ' active' : ''}">&#9660;</span>
    </span></span></th>`;
}

function sortTable(tableKey, key) {
  const current = getSortState(tableKey);
  const dir = current.key === key && current.dir === 'asc' ? 'desc' : 'asc';
  state.sorts[tableKey] = { key, dir };
  const c = document.getElementById('admin-content');
  const data = state.adminData[tableKey];
  if (!data || data.length === 0) {
    const tab = tableKey === 'screenings' ? 'screenings-admin' : tableKey;
    loadAdminTab(tab);
    return;
  }
  if (tableKey === 'movies') renderAdminMovies(c, data);
  else if (tableKey === 'rooms') renderAdminRooms(c, data);
  else if (tableKey === 'screenings') renderAdminScreenings(c, data);
  else if (tableKey === 'customers') renderAdminCustomers(c, data);
}

function sortReport(reportKey, key) {
  const current = getSortState(reportKey);
  const dir = current.key === key && current.dir === 'asc' ? 'desc' : 'asc';
  state.sorts[reportKey] = { key, dir };
  renderReports();
}

//  Tab Navigation 
function switchTab(tab) {
  document.querySelectorAll('.screen').forEach(s => s.classList.remove('active'));
  document.querySelectorAll('.nav-btn').forEach(b => {
    b.classList.remove('active');
    if (b.dataset.tab === tab) b.classList.add('active');
  });
  const target = document.getElementById('screen-' + tab);
  if (target) target.classList.add('active');
  if (tab === 'admin') loadAdminTab(state.currentAdminTab);
  if (tab === 'reports') loadReports();
}

document.addEventListener('DOMContentLoaded', () => {
  const hasAdminScreen = !!document.getElementById('screen-admin');
  switchTab(hasAdminScreen ? 'admin' : 'reports');
});

// Admin Panel
// 
function switchAdminTab(tab) {
  state.currentAdminTab = tab;
  document.querySelectorAll('.admin-tab').forEach(t => t.classList.remove('active'));
  event.target.classList.add('active');
  loadAdminTab(tab);
}

async function loadAdminTab(tab) {
  const c = document.getElementById('admin-content');
  c.innerHTML = '<div class="loading">Loading...</div>';
  try {
    if (tab === 'movies') await renderAdminMovies(c);
    else if (tab === 'rooms') await renderAdminRooms(c);
    else if (tab === 'screenings-admin') await renderAdminScreenings(c);
    else if (tab === 'customers') await renderAdminCustomers(c);
  } catch (e) { c.innerHTML = `<div class="loading">Error: ${e.message}</div>`; }
}

async function renderAdminMovies(c, data) {
  const movies = data || await api('/api/movies');
  state.adminData.movies = movies;
  const sort = getSortState('movies');
  const rows = sortData(movies, sort.key, sort.dir);
  c.innerHTML = `<div class="admin-toolbar"><span class="text-muted">${movies.length} movies</span><button class="btn btn-primary" onclick="showMovieForm()">+ Add Movie</button></div>
    <table class="admin-table"><thead><tr>
      ${renderSortableTh('movies','ID','MovieID')}
      ${renderSortableTh('movies','Title','MovieTitle')}
      ${renderSortableTh('movies','Genre','Genre')}
      ${renderSortableTh('movies','Duration','DurationMinutes')}
      ${renderSortableTh('movies','Director','Director')}
      ${renderSortableTh('movies','Year','ReleaseYear')}
      ${renderSortableTh('movies','Rating','Rating')}
      <th></th>
    </tr></thead>
    <tbody>${rows.map(m => `<tr><td>${m.MovieID}</td><td>${m.MovieTitle}</td><td>${m.Genre}</td><td>${m.DurationMinutes}m</td><td>${m.Director || '-'}</td><td>${m.ReleaseYear || '-'}</td><td>${m.Rating || '-'}</td>
    <td class="actions"><button class="btn-sm edit" onclick='editMovie(${JSON.stringify(m).replace(/'/g, "&#39;")})'>Edit</button></td></tr>`).join('')}</tbody></table>`;
}

async function renderAdminRooms(c, data) {
  const rooms = data || await api('/api/rooms');
  state.adminData.rooms = rooms;
  const sort = getSortState('rooms');
  const rows = sortData(rooms, sort.key, sort.dir);
  c.innerHTML = `<div class="admin-toolbar"><span class="text-muted">${rooms.length} rooms</span><button class="btn btn-primary" onclick="showRoomForm()">+ Add Room</button></div>
    <table class="admin-table"><thead><tr>
      ${renderSortableTh('rooms','ID','RoomID')}
      ${renderSortableTh('rooms','Name','RoomName')}
      ${renderSortableTh('rooms','Capacity','Capacity')}
      ${renderSortableTh('rooms','Type','RoomType')}
      ${renderSortableTh('rooms','Dolby','HasDolby')}
      <th></th>
    </tr></thead>
    <tbody>${rows.map(r => `<tr><td>${r.RoomID}</td><td>${r.RoomName}</td><td>${r.Capacity}</td><td>${r.RoomType}</td><td>${r.HasDolby ? 'Yes' : 'No'}</td>
    <td class="actions"><button class="btn-sm edit" onclick='editRoom(${JSON.stringify(r).replace(/'/g, "&#39;")})'>Edit</button><button class="btn-sm del" onclick="deleteEntity('rooms',${r.RoomID})">Del</button></td></tr>`).join('')}</tbody></table>`;
}

async function renderAdminScreenings(c, data) {
  const scs = data || await api('/api/screenings');
  state.adminData.screenings = scs;
  const sort = getSortState('screenings');
  const rows = sortData(scs, sort.key, sort.dir);
  c.innerHTML = `<div class="admin-toolbar"><span class="text-muted">${scs.length} screenings</span><button class="btn btn-primary" onclick="showScreeningForm()">+ Add Screening</button></div>
    <table class="admin-table"><thead><tr>
      ${renderSortableTh('screenings','ID','ScreeningID')}
      ${renderSortableTh('screenings','Movie','MovieTitle')}
      ${renderSortableTh('screenings','Room','RoomName')}
      ${renderSortableTh('screenings','Date','ScreeningDate')}
      ${renderSortableTh('screenings','Time','ScreeningTime')}
      ${renderSortableTh('screenings','Price','Price')}
      ${renderSortableTh('screenings','Avail','AvailableSeats')}
      ${renderSortableTh('screenings','Status','Status')}
      <th></th>
    </tr></thead>
    <tbody>${rows.map(s => `<tr><td>${s.ScreeningID}</td><td>${s.MovieTitle}</td><td>${s.RoomName}</td><td>${fmtDate(s.ScreeningDate)}</td><td>${fmtTime(s.ScreeningTime)}</td><td>${fmtPrice(s.Price)}</td><td>${s.AvailableSeats}/${s.Capacity}</td><td><span class="badge ${s.Status === 'Scheduled' ? 'badge-jade' : s.Status === 'Cancelled' ? 'badge-vermillion' : 'badge-indigo'}">${s.Status}</span></td>
    <td class="actions ${s.Status === 'Scheduled' ? '' : 'empty'}">${s.Status === 'Scheduled' ? `<button class="btn-sm del" onclick="cancelScreeningAdmin(${s.ScreeningID})">Cancel</button>` : '&#8212;'}</td></tr>`).join('')}</tbody></table>`;
}

async function renderAdminCustomers(c, data) {
  const custs = data || await api('/api/customers');
  state.adminData.customers = custs;
  const sort = getSortState('customers');
  const rows = sortData(custs, sort.key, sort.dir);
  c.innerHTML = `<div class="admin-toolbar"><span class="text-muted">${custs.length} customers</span><button class="btn btn-primary" onclick="showCustomerForm()">+ Add Customer</button></div>
    <table class="admin-table"><thead><tr>
      ${renderSortableTh('customers','ID','CustomerID')}
      ${renderSortableTh('customers','Name','CustomerName')}
      ${renderSortableTh('customers','Phone','PhoneNumber')}
      ${renderSortableTh('customers','Email','Email')}
      <th></th>
    </tr></thead>
    <tbody>${rows.map(cu => `<tr><td>${cu.CustomerID}</td><td>${cu.CustomerName}</td><td>${cu.PhoneNumber || '-'}</td><td>${cu.Email || '-'}</td>
    <td class="actions"><button class="btn-sm edit" onclick='editCustomer(${JSON.stringify(cu).replace(/'/g, "&#39;")})'>Edit</button></td></tr>`).join('')}</tbody></table>`;
}

async function deleteEntity(type, id) {
  if (!confirm('Are you sure?')) return;
  try { await api(`/api/${type}/${id}`, { method: 'DELETE' }); toast('Deleted successfully.'); loadAdminTab(state.currentAdminTab); }
  catch (e) { toast(e.message, 'error'); }
}

async function cancelScreeningAdmin(id) {
  if (!confirm('Cancel this screening?')) return;
  try { await api(`/api/screenings/${id}`, { method: 'DELETE' }); toast('Screening cancelled.'); loadAdminTab('screenings-admin'); }
  catch (e) { toast(e.message, 'error'); }
}

//  Admin Forms (Modals) 
function showModal(title, fieldsHtml, onSave) {
  const overlay = document.createElement('div');
  overlay.className = 'modal-overlay';
  overlay.innerHTML = `<div class="modal"><div class="modal-title">${title}</div>${fieldsHtml}
    <div class="btn-row"><button class="btn btn-ghost" onclick="closeModal()">Cancel</button><button class="btn btn-gold" id="modal-save">Save</button></div></div>`;
  document.body.appendChild(overlay);
  overlay.querySelector('#modal-save').onclick = onSave;
  overlay.addEventListener('click', e => { if (e.target === overlay) closeModal(); });
}

function showMovieForm(m) {
  const v = m || {};
  showModal(m ? 'Edit Movie' : 'Add Movie', `
    <div class="form-group"><label class="form-label">Title</label><input class="form-input" id="m-title" value="${v.MovieTitle || ''}"></div>
    <div class="form-cols"><div class="form-group"><label class="form-label">Genre</label><select class="form-select" id="m-genre">${['Action', 'Comedy', 'Drama', 'Horror', 'Romance', 'Sci-Fi', 'Thriller', 'Animation', 'Documentary', 'Fantasy'].map(g => `<option ${g === (v.Genre) || '' ? 'selected' : ''}>${g}</option>`).join('')}</select></div>
    <div class="form-group"><label class="form-label">Duration (min)</label><input class="form-input" id="m-dur" type="number" value="${v.DurationMinutes || 120}"></div></div>
    <div class="form-cols"><div class="form-group"><label class="form-label">Director</label><input class="form-input" id="m-dir" value="${v.Director || ''}"></div>
    <div class="form-group"><label class="form-label">Year</label><input class="form-input" id="m-year" type="number" value="${v.ReleaseYear || 2025}"></div></div>
    <div class="form-group"><label class="form-label">Rating</label><select class="form-select" id="m-rating"><option value="">-</option>${['G', 'PG', 'PG-13', 'R', 'NC-17'].map(r => `<option ${r === (v.Rating) || '' ? 'selected' : ''}>${r}</option>`).join('')}</select></div>`,
    async () => {
      const body = { title: document.getElementById('m-title').value, genre: document.getElementById('m-genre').value, duration: document.getElementById('m-dur').value, director: document.getElementById('m-dir').value, year: document.getElementById('m-year').value || null, rating: document.getElementById('m-rating').value || null };
      try {
        if (m) await api(`/api/movies/${m.MovieID}`, { method: 'PUT', body });
        else await api('/api/movies', { method: 'POST', body });
        closeModal(); toast(m ? 'Movie updated.' : 'Movie added.'); loadAdminTab('movies');
      } catch (e) { toast(e.message, 'error'); }
    });
}
function editMovie(m) { showMovieForm(m); }

function showRoomForm(r) {
  const v = r || {};
  showModal(r ? 'Edit Room' : 'Add Room', `
    <div class="form-group"><label class="form-label">Name</label><input class="form-input" id="r-name" value="${v.RoomName || ''}"></div>
    <div class="form-cols"><div class="form-group"><label class="form-label">Capacity</label><input class="form-input" id="r-cap" type="number" value="${v.Capacity || 50}"></div>
    <div class="form-group"><label class="form-label">Type</label><select class="form-select" id="r-type">${['Standard', 'IMAX', '4DX', 'VIP'].map(t => `<option ${t === (v.RoomType) || '' ? 'selected' : ''}>${t}</option>`).join('')}</select></div></div>
    <div class="form-group"><label class="form-label"><input type="checkbox" id="r-dolby" ${v.HasDolby ? 'checked' : ''}> Has Dolby Atmos</label></div>`,
    async () => {
      const body = { name: document.getElementById('r-name').value, capacity: document.getElementById('r-cap').value, room_type: document.getElementById('r-type').value, has_dolby: document.getElementById('r-dolby').checked };
      try {
        if (r) await api(`/api/rooms/${r.RoomID}`, { method: 'PUT', body });
        else await api('/api/rooms', { method: 'POST', body });
        closeModal(); toast(r ? 'Room updated.' : 'Room added.'); loadAdminTab('rooms');
      } catch (e) { toast(e.message, 'error'); }
    });
}
function editRoom(r) { showRoomForm(r); }

async function showScreeningForm() {
  const movies = await api('/api/movies');
  const rooms = await api('/api/rooms');
  showModal('Add Screening', `
    <div class="form-group"><label class="form-label">Movie</label><select class="form-select" id="s-movie">${movies.map(m => `<option value="${m.MovieID}">${m.MovieTitle}</option>`).join('')}</select></div>
    <div class="form-group"><label class="form-label">Room</label><select class="form-select" id="s-room">${rooms.map(r => `<option value="${r.RoomID}">${r.RoomName} (${r.Capacity} seats)</option>`).join('')}</select></div>
    <div class="form-cols"><div class="form-group"><label class="form-label">Date</label><input class="form-input" id="s-date" type="date"></div>
    <div class="form-group"><label class="form-label">Time</label><input class="form-input" id="s-time" type="time"></div></div>
    <div class="form-cols"><div class="form-group"><label class="form-label">Duration (min)</label><input class="form-input" id="s-duration" type="number" value="120"></div>
    <div class="form-group"><label class="form-label">Price</label><input class="form-input" id="s-price" type="number" value="80000"></div></div>`,
    async () => {
      try {
        await api('/api/screenings', { method: 'POST', body: { movie_id: document.getElementById('s-movie').value, room_id: document.getElementById('s-room').value, date: document.getElementById('s-date').value, time: document.getElementById('s-time').value, duration: document.getElementById('s-duration').value, price: document.getElementById('s-price').value } });
        closeModal(); toast('Screening created.'); loadAdminTab('screenings-admin');
      } catch (e) { toast(e.message, 'error'); }
    });
}

function showCustomerForm(cu) {
  const v = cu || {};
  showModal(cu ? 'Edit Customer' : 'Add Customer', `
    <div class="form-group"><label class="form-label">Name</label><input class="form-input" id="c-name" value="${v.CustomerName || ''}"></div>
    <div class="form-cols"><div class="form-group"><label class="form-label">Phone</label><input class="form-input" id="c-phone" value="${v.PhoneNumber || ''}"></div>
    <div class="form-group"><label class="form-label">Email</label><input class="form-input" id="c-email" value="${v.Email || ''}"></div></div>`,
    async () => {
      const body = { name: document.getElementById('c-name').value, phone: document.getElementById('c-phone').value, email: document.getElementById('c-email').value };
      try {
        if (cu) await api(`/api/customers/${cu.CustomerID}`, { method: 'PUT', body });
        else await api('/api/customers', { method: 'POST', body });
        closeModal(); toast(cu ? 'Customer updated.' : 'Customer added.'); loadAdminTab('customers');
      } catch (e) { toast(e.message, 'error'); }
    });
}
function editCustomer(cu) { showCustomerForm(cu); }

// 
// Reports
// 
async function loadReports() {
  const c = document.getElementById('reports-content');
  c.innerHTML = '<div class="loading">Loading reports...</div>';
  try {
    const utilParams = new URLSearchParams();
    if (state.roomUtilStart) utilParams.append('start_date', state.roomUtilStart);
    if (state.roomUtilEnd) utilParams.append('end_date', state.roomUtilEnd);

    const movieParams = new URLSearchParams();
    if (state.movieStart) movieParams.append('start_date', state.movieStart);
    if (state.movieEnd) movieParams.append('end_date', state.movieEnd);

    const [today, topMovies, roomUtil] = await Promise.all([
      api('/api/reports/today'),
      api('/api/reports/top_movies?' + movieParams.toString()),
      api('/api/reports/room_utilisation?' + utilParams.toString())
    ]);
    state.reportData = { today, topMovies, roomUtil };
    renderReports();
  } catch (e) { c.innerHTML = `<div class="loading">Error loading reports: ${e.message}</div>`; }
}

function updateRoomUtilDate() {
  state.roomUtilStart = document.getElementById('util-start').value;
  state.roomUtilEnd = document.getElementById('util-end').value;
  loadReports();
}

function updateMovieDate() {
  state.movieStart = document.getElementById('movie-start').value;
  state.movieEnd = document.getElementById('movie-end').value;
  loadReports();
}

function renderReports() {
  const c = document.getElementById('reports-content');
  const todaySort = getSortState('report-today');
  const topSort = getSortState('report-top');
  const roomSort = getSortState('report-room');
  const today = sortData(state.reportData.today, todaySort.key, todaySort.dir);
  const topMovies = sortData(state.reportData.topMovies, topSort.key, topSort.dir);
  const roomUtil = sortData(state.reportData.roomUtil, roomSort.key, roomSort.dir);
  let html = '<div class="report-grid">';

  // Today's screenings
  html += `<div class="report-card">
    <h3>Today's Screenings</h3>
    <div class="report-table-container">
      ${today.length ? `<table class="report-table"><thead><tr>
        ${renderReportTh('report-today','Time','ScreeningTime')}
        ${renderReportTh('report-today','Movie','MovieTitle')}
        ${renderReportTh('report-today','Room','RoomName')}
        ${renderReportTh('report-today','Avail','AvailableSeats')}
        ${renderReportTh('report-today','Occupancy','OccupancyPct')}
        ${renderReportTh('report-today','Status','Status')}
      </tr></thead><tbody>${today.map(r => `<tr><td>${fmtTime(r.ScreeningTime)}</td><td>${r.MovieTitle}</td><td>${r.RoomName}</td><td>${r.AvailableSeats}/${r.Capacity}</td><td>${r.OccupancyPct}%</td><td>${r.Status}</td></tr>`).join('')}</tbody></table>`
      : '<div class="text-muted">No screenings today.</div>'}
    </div>
  </div>`;

  // Top movies
  html += `<div class="report-card">
    <div class="report-header">
      <h3>Top Movies by Revenue</h3>
      <div class="report-filters">
        <div class="filter-group">
          <label>From</label>
          <input type="date" id="movie-start" class="report-date-input" value="${state.movieStart}" onchange="updateMovieDate()">
        </div>
        <div class="filter-group">
          <label>To</label>
          <input type="date" id="movie-end" class="report-date-input" value="${state.movieEnd}" onchange="updateMovieDate()">
        </div>
      </div>
    </div>
    <div class="report-table-container">
      ${topMovies.length ? `<table class="report-table"><thead><tr>
        ${renderReportTh('report-top','Movie','MovieTitle')}
        ${renderReportTh('report-top','Genre','Genre')}
        ${renderReportTh('report-top','Screenings','Screenings')}
        ${renderReportTh('report-top','Tickets','TicketsSold')}
        ${renderReportTh('report-top','Revenue','Revenue')}
      </tr></thead><tbody>${topMovies.map(r => `<tr><td>${r.MovieTitle}</td><td>${r.Genre}</td><td>${r.Screenings}</td><td>${r.TicketsSold}</td><td>${r.Revenue}</td></tr>`).join('')}</tbody></table>`
      : '<div class="text-muted">No revenue data found.</div>'}
    </div>
  </div>`;

  // Room utilisation
  html += `<div class="report-card">
    <div class="report-header">
      <h3>Room Utilisation</h3>
      <div class="report-filters">
        <div class="filter-group">
          <label>From</label>
          <input type="date" id="util-start" class="report-date-input" value="${state.roomUtilStart}" onchange="updateRoomUtilDate()">
        </div>
        <div class="filter-group">
          <label>To</label>
          <input type="date" id="util-end" class="report-date-input" value="${state.roomUtilEnd}" onchange="updateRoomUtilDate()">
        </div>
      </div>
    </div>
    <div class="report-table-container">
      ${roomUtil.length ? `<table class="report-table"><thead><tr>
        ${renderReportTh('report-room','Room','RoomName')}
        ${renderReportTh('report-room','Type','RoomType')}
        ${renderReportTh('report-room','Capacity','Capacity')}
        ${renderReportTh('report-room','Screenings','TotalScreenings')}
        ${renderReportTh('report-room','Occupancy','OverallOccupancyPct')}
        ${renderReportTh('report-room','Revenue','TotalRevenue')}
      </tr></thead><tbody>${roomUtil.map(r => `<tr><td>${r.RoomName}</td><td>${r.RoomType}</td><td>${r.Capacity}</td><td>${r.TotalScreenings}</td><td>${r.OverallOccupancyPct}%</td><td>${r.TotalRevenue}</td></tr>`).join('')}</tbody></table>`
      : '<div class="text-muted">No completed screenings in this range.</div>'}
    </div>
  </div>`;

  html += '</div>';
  c.innerHTML = html;
}
