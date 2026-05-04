"""
services/customer_service.py
-----------------------------
CRUD service for Customers. Wraps model functions with validation
and error handling for the Flask API layer.
"""

import mysql.connector
from models import CustomerInUse
from models.customer import (
    get_all_customers, get_customer_by_id, add_customer as _add,
    update_customer as _update, delete_customer as _delete,
    search_customers as _search, get_customer_bookings as _bookings,
)


def list_customers(search: str = None) -> list[dict]:
    """List customers, optionally filtered by name/email search."""
    if search:
        return _search(search)
    return get_all_customers()


def get_customer(customer_id: int) -> dict | None:
    return get_customer_by_id(customer_id)


def add_customer(name: str, email: str = None,
                 phone: str = None, dob: str = None) -> int:
    return _add(name, phone, email, dob)


def update_customer(customer_id: int, name: str, email: str = None,
                    phone: str = None, dob: str = None) -> bool:
    return _update(customer_id, name, phone, email, dob)


def delete_customer(customer_id: int) -> bool:
    """Delete a customer. Raises CustomerInUse if they have active tickets."""
    try:
        return _delete(customer_id)
    except mysql.connector.Error as e:
        if e.errno == 1451:
            raise CustomerInUse(
                "Cannot delete this customer — they have existing tickets."
            ) from e
        raise


def get_customer_bookings(customer_id: int) -> list[dict]:
    return _bookings(customer_id)
