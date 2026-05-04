"""
app.py
------
Flask API server for the Cinema Management System.
Maps REST endpoints to the existing service layer.

All routes return JSON. The web UI at templates/cinema_booking_ui.html
is served at the root route (/).
"""

import decimal
import datetime
import inspect
from flask import Flask, jsonify, request, render_template

from models import (
    CinemaError, ScreeningNotFound, SeatNotFound, SeatAlreadyBooked,
    NoSeatsAvailable, OverbookingDenied, TicketNotFound,
    TicketNotCancellable, CustomerNotFound, MovieInUse, RoomInUse,
    CustomerInUse,
)
from services import (
    movie_service, room_service, screening_service,
    customer_service, booking_service, report_service,
)
from models.ticket import get_ticket_by_id, get_all_tickets

app = Flask(__name__)


# ─── JSON Serialisation Helpers ──────────────────────────────────────────────

def _serialise(obj):
    """Convert non-JSON-serialisable types to strings."""
    if isinstance(obj, (decimal.Decimal,)):
        return float(obj)
    if isinstance(obj, (datetime.date, datetime.datetime)):
        return obj.isoformat()
    if isinstance(obj, datetime.timedelta):
        total_seconds = int(obj.total_seconds())
        hours, remainder = divmod(total_seconds, 3600)
        minutes, seconds = divmod(remainder, 60)
        return f"{hours:02d}:{minutes:02d}:{seconds:02d}"
    return str(obj)


def _clean(rows):
    """Recursively convert all values in a list of dicts for JSON output."""
    if isinstance(rows, list):
        return [{k: _serialise(v) if not isinstance(v, (str, int, float, bool, type(None))) else v
                 for k, v in row.items()} for row in rows]
    if isinstance(rows, dict):
        return {k: _serialise(v) if not isinstance(v, (str, int, float, bool, type(None))) else v
                for k, v in rows.items()}
    return rows


# ─── Error Handlers ──────────────────────────────────────────────────────────

_ERROR_STATUS = {
    ScreeningNotFound:    404,
    SeatNotFound:         404,
    TicketNotFound:       404,
    CustomerNotFound:     404,
    SeatAlreadyBooked:    409,
    NoSeatsAvailable:     409,
    OverbookingDenied:    409,
    TicketNotCancellable: 409,
    MovieInUse:           409,
    RoomInUse:            409,
    CustomerInUse:        409,
}


@app.errorhandler(CinemaError)
def handle_cinema_error(e):
    status = _ERROR_STATUS.get(type(e), 400)
    return jsonify({'error': str(e)}), status


@app.errorhandler(ValueError)
def handle_value_error(e):
    return jsonify({'error': str(e)}), 400


@app.errorhandler(Exception)
def handle_generic_error(e):
    return jsonify({'error': 'Internal server error.'}), 500


# ─── Root — Serve Web UI ─────────────────────────────────────────────────────

@app.route('/')
def index():
    return render_template('cinema_booking_ui.html')

@app.route('/admin')
def admin():
    return render_template('cinema_admin_ui.html')


@app.route('/reports')
def reports():
    return render_template('cinema_reports_ui.html')


# ─── Movies API ──────────────────────────────────────────────────────────────

@app.route('/api/movies', methods=['GET'])
def api_list_movies():
    genre = request.args.get('genre')
    return jsonify(_clean(movie_service.list_movies(genre)))


@app.route('/api/movies/<int:movie_id>', methods=['GET'])
def api_get_movie(movie_id):
    movie = movie_service.get_movie(movie_id)
    if not movie:
        return jsonify({'error': 'Movie not found'}), 404
    return jsonify(_clean(movie))


@app.route('/api/movies', methods=['POST'])
def api_add_movie():
    d = request.json
    mid = movie_service.add_movie(
        title=d['title'], genre=d['genre'], duration=int(d['duration']),
        director=d.get('director'), year=d.get('year'),
        rating=d.get('rating'), description=d.get('description'),
    )
    return jsonify({'MovieID': mid}), 201


@app.route('/api/movies/<int:movie_id>', methods=['PUT'])
def api_update_movie(movie_id):
    d = request.json
    ok = movie_service.update_movie(
        movie_id, title=d['title'], genre=d['genre'],
        duration=int(d['duration']),
        director=d.get('director'), year=d.get('year'),
        rating=d.get('rating'), description=d.get('description'),
    )
    if not ok:
        return jsonify({'error': 'Movie not found'}), 404
    return jsonify({'success': True})


@app.route('/api/movies/<int:movie_id>', methods=['DELETE'])
def api_delete_movie(movie_id):
    ok = movie_service.delete_movie(movie_id)
    if not ok:
        return jsonify({'error': 'Movie not found'}), 404
    return jsonify({'success': True})


# ─── Rooms API ───────────────────────────────────────────────────────────────

@app.route('/api/rooms', methods=['GET'])
def api_list_rooms():
    return jsonify(_clean(room_service.list_rooms()))


@app.route('/api/rooms/<int:room_id>', methods=['GET'])
def api_get_room(room_id):
    room = room_service.get_room(room_id)
    if not room:
        return jsonify({'error': 'Room not found'}), 404
    return jsonify(_clean(room))


@app.route('/api/rooms', methods=['POST'])
def api_add_room():
    d = request.json
    rid = room_service.add_room(
        name=d['name'], capacity=int(d['capacity']),
        room_type=d.get('room_type', 'Standard'),
        has_dolby=bool(d.get('has_dolby', False)),
    )
    return jsonify({'RoomID': rid}), 201


@app.route('/api/rooms/<int:room_id>', methods=['PUT'])
def api_update_room(room_id):
    d = request.json
    ok = room_service.update_room(
        room_id, name=d['name'], capacity=int(d['capacity']),
        room_type=d.get('room_type', 'Standard'),
        has_dolby=bool(d.get('has_dolby', False)),
    )
    if not ok:
        return jsonify({'error': 'Room not found'}), 404
    return jsonify({'success': True})


@app.route('/api/rooms/<int:room_id>', methods=['DELETE'])
def api_delete_room(room_id):
    ok = room_service.delete_room(room_id)
    if not ok:
        return jsonify({'error': 'Room not found'}), 404
    return jsonify({'success': True})


@app.route('/api/rooms/<int:room_id>/seats', methods=['GET'])
def api_get_seats(room_id):
    seats = room_service.get_seats(room_id)
    return jsonify(_clean(seats))


# ─── Screenings API ──────────────────────────────────────────────────────────

@app.route('/api/screenings', methods=['GET'])
def api_list_screenings():
    date = request.args.get('date')
    upcoming = request.args.get('upcoming', '').lower() == 'true'
    return jsonify(_clean(
        screening_service.list_screenings(date_filter=date,
                                          upcoming_only=upcoming)
    ))


@app.route('/api/screenings/<int:sid>', methods=['GET'])
def api_get_screening(sid):
    s = screening_service.get_screening(sid)
    if not s:
        return jsonify({'error': 'Screening not found'}), 404
    return jsonify(_clean(s))


@app.route('/api/screenings', methods=['POST'])
def api_add_screening():
    d = request.json
    sid = screening_service.create_screening(
        movie_id=int(d['movie_id']), room_id=int(d['room_id']),
        date=d['date'], time=d['time'], duration=int(d.get('duration', 120)), price=float(d['price']),
    )
    return jsonify({'ScreeningID': sid}), 201


@app.route('/api/screenings/<int:sid>', methods=['PUT'])
def api_update_screening(sid):
    d = request.json
    ok = screening_service.update_screening(
        sid, movie_id=int(d['movie_id']), room_id=int(d['room_id']),
        date=d['date'], time=d['time'], duration=int(d.get('duration', 120)), price=float(d['price']),
    )
    if not ok:
        return jsonify({'error': 'Screening not found'}), 404
    return jsonify({'success': True})


@app.route('/api/screenings/<int:sid>', methods=['DELETE'])
def api_cancel_screening(sid):
    ok = screening_service.cancel_screening(sid)
    if not ok:
        return jsonify({'error': 'Screening not found or not cancellable'}), 404
    return jsonify({'success': True})


# ─── Customers API ───────────────────────────────────────────────────────────

@app.route('/api/customers', methods=['GET'])
def api_list_customers():
    search = request.args.get('search')
    return jsonify(_clean(customer_service.list_customers(search)))


@app.route('/api/customers/<int:cid>', methods=['GET'])
def api_get_customer(cid):
    c = customer_service.get_customer(cid)
    if not c:
        return jsonify({'error': 'Customer not found'}), 404
    return jsonify(_clean(c))


@app.route('/api/customers', methods=['POST'])
def api_add_customer():
    d = request.json
    cid = customer_service.add_customer(
        name=d['name'], email=d.get('email'),
        phone=d.get('phone'), dob=d.get('dob'),
    )
    return jsonify({'CustomerID': cid}), 201


@app.route('/api/customers/<int:cid>', methods=['PUT'])
def api_update_customer(cid):
    d = request.json
    ok = customer_service.update_customer(
        cid, name=d['name'], email=d.get('email'),
        phone=d.get('phone'), dob=d.get('dob'),
    )
    if not ok:
        return jsonify({'error': 'Customer not found'}), 404
    return jsonify({'success': True})


@app.route('/api/customers/<int:cid>', methods=['DELETE'])
def api_delete_customer(cid):
    ok = customer_service.delete_customer(cid)
    if not ok:
        return jsonify({'error': 'Customer not found'}), 404
    return jsonify({'success': True})


@app.route('/api/customers/<int:cid>/bookings', methods=['GET'])
def api_customer_bookings(cid):
    return jsonify(_clean(customer_service.get_customer_bookings(cid)))


# ─── Bookings API ────────────────────────────────────────────────────────────

@app.route('/api/bookings', methods=['POST'])
def api_book_ticket():
    d = request.json
    seat_ids = d.get('seat_ids')
    if seat_ids is None:
        seat_id = d.get('seat_id')
        seat_ids = [seat_id] if seat_id is not None else []

    if not seat_ids:
        return jsonify({'error': 'At least one seat must be selected.'}), 400

    ticket_ids = []
    for sid in seat_ids:
        tid = booking_service.book_ticket(
            customer_id=int(d['customer_id']),
            screening_id=int(d['screening_id']),
            seat_id=int(sid),
            payment_method=d.get('payment_method', 'Cash'),
        )
        ticket_ids.append(tid)
    response = {'TicketIDs': ticket_ids}
    if len(ticket_ids) == 1:
        response['TicketID'] = ticket_ids[0]
    return jsonify(response), 201


@app.route('/api/bookings/cancel', methods=['POST'])
def api_cancel_ticket():
    d = request.json
    refund = booking_service.cancel_ticket(int(d['ticket_id']))
    return jsonify({'refund_amount': refund})


# ─── Tickets API ─────────────────────────────────────────────────────────────

@app.route('/api/tickets/<int:tid>', methods=['GET'])
def api_get_ticket(tid):
    t = get_ticket_by_id(tid)
    if not t:
        return jsonify({'error': 'Ticket not found'}), 404
    return jsonify(_clean(t))


@app.route('/api/tickets', methods=['GET'])
def api_list_tickets():
    return jsonify(_clean(get_all_tickets()))


# ─── Seats for a Screening (seat map) ───────────────────────────────────────

@app.route('/api/screenings/<int:sid>/seats', methods=['GET'])
def api_screening_seats(sid):
    """Return all seats for the screening's room + which are booked."""
    s = screening_service.get_screening(sid)
    if not s:
        return jsonify({'error': 'Screening not found'}), 404
    room_id = s.get('RoomID')
    if not room_id:
        # Fallback: look up from Screenings table directly
        from models.screening import get_screening_by_id
        raw = get_screening_by_id(sid)
        if raw:
            room_id = raw.get('RoomID')
    # Get room ID from the screening data in daily_schedule view
    # which doesn't include RoomID — need to look it up
    if not room_id:
        from db.connection import get_connection
        with get_connection() as conn:
            cur = conn.cursor(dictionary=True)
            cur.execute("SELECT RoomID FROM Screenings WHERE ScreeningID = %s",
                        (sid,))
            row = cur.fetchone()
            room_id = row['RoomID'] if row else None
    if not room_id:
        return jsonify({'error': 'Room not found for screening'}), 404
    seats = room_service.get_seats(room_id)
    booked = room_service.get_booked_seats(sid)
    return jsonify({
        'seats': _clean(seats),
        'booked_seat_ids': booked,
    })


# ─── Reports API ─────────────────────────────────────────────────────────────

@app.route('/api/reports/<report_type>', methods=['GET'])
def api_report(report_type):
    reports = {
        'today': report_service.report_todays_screenings,
        'top_movies': report_service.report_top_movies,
        'room_utilisation': report_service.report_room_utilisation,
        'revenue_per_screening': report_service.report_revenue_per_screening,
    }
    fn = reports.get(report_type)
    if not fn:
        return jsonify({'error': f'Unknown report type: {report_type}'}), 400

    # Extract optional date filters
    start_date = request.args.get('start_date')
    end_date = request.args.get('end_date')

    # Pass filters if supported by the service function
    sig = inspect.signature(fn)
    kwargs = {}
    if 'start_date' in sig.parameters and start_date:
        kwargs['start_date'] = start_date
    if 'end_date' in sig.parameters and end_date:
        kwargs['end_date'] = end_date

    return jsonify(_clean(fn(**kwargs)))
