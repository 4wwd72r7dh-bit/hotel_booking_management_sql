# Hotel Reservation System – Relational Database Project

| | |
|---|---|
| **Student** | `Mustafa Nasiri` |
| **Student ID** | `GH1025848` |
| **Course** | `B103E Database & Big Data` |



## 1. Overview

This project designs and implements a relational database for a hotel reservation system. It stores guests, the hotel's rooms and room categories, reservations, and payments, and enforces the hotel's key business rules inside the database itself (valid dates, valid prices, and **no double bookings**).

**Domain:** Hotel Reservation System (rooms, customers, bookings, payments)
**DBMS:** MySQL 8.0.16 or newer (earlier versions parse but do not enforce `CHECK` constraints)

## 2. Tables at a glance

| Table | Purpose | Key constraints |
|---|---|---|
| `guests` | Customer records | `email` UNIQUE and format-checked |
| `room_types` | Room categories with capacity and price | `max_occupancy > 0`, `price_per_night > 0`, `type_name` UNIQUE |
| `rooms` | Physical rooms | `room_number` UNIQUE, `status` in (`active`, `maintenance`), FK → `room_types` |
| `bookings` | One reservation by one guest | `check_out_date > check_in_date`, `num_guests > 0`, status list, FK → `guests` |
| `booking_rooms` | Rooms belonging to a booking (many-to-many) | composite PK (`booking_id`, `room_id`), FK → `bookings` (CASCADE) and `rooms` |
| `payments` | Payments, retries and refunds | `amount > 0`, method list, status list, FK → `bookings` |

## 3. Design decisions

1. **Third normal form.** Price and capacity depend on the room *type*, not on the individual room, so they live in `room_types`. Otherwise changing a price would require editing every room of that type.
2. **`booking_rooms` junction table.** A booking can include several rooms (a family booking two rooms), and a room is booked many times over the years. That is a many-to-many relationship and needs its own table.
3. **Price snapshot (`rate_per_night`).** The nightly rate is copied into `booking_rooms` at booking time, so a later price change in `room_types` never rewrites history or invoices.
4. **Payments are one-to-many.** Deposits, balances, failed attempts and refunds are separate rows, giving an audit trail instead of a single "paid" flag.
5. **Referential actions.** `ON DELETE RESTRICT` protects guests, rooms and payments from accidental deletion. `ON DELETE CASCADE` is used only for `booking_rooms`, whose rows have no meaning without their booking.
6. **Cancelled bookings are kept** (status `cancelled`) rather than deleted, so reporting and refunds stay traceable. Cancelled bookings do not block rooms.
7. **Triggers for the double-booking rule.** A `CHECK` or `UNIQUE` constraint cannot compare against other rows, so two triggers enforce that two active bookings never overlap on the same room (back-to-back stays, leaving and arriving on the same day, are allowed).
8. **Indexes and a view.** Date and status indexes speed up availability searches; `v_booking_financials` centralises the total / paid / balance calculation so queries do not repeat it.

## 4. How to run

**Requirements:** MySQL Server 8.0.16+ and MySQL Workbench (or the `mysql` command-line client).

### Option A – MySQL Workbench
1. Connect to your local MySQL server.
2. `File → Open SQL Script…` and open `sql/01_schema.sql`, then click the lightning-bolt ⚡ (**Execute all**).
3. Repeat for `sql/02_triggers.sql`, then `sql/03_seed_data.sql`. **Order matters.**
4. Open `sql/04_queries.sql`. Select one block at a time and press `Ctrl+Enter` (`Cmd+Enter` on Mac) to run only that block and see its result.

### Option B – command line
```bash
mysql -u root -p < sql/01_schema.sql
mysql -u root -p < sql/02_triggers.sql
mysql -u root -p < sql/03_seed_data.sql
mysql -u root -p < sql/04_queries.sql
```

Re-running `01_schema.sql` drops and recreates the whole database, so you can always start fresh.

## 5. What `04_queries.sql` demonstrates

| Part | Content |
|---|---|
| 1 Insert | New guest; full reservation (booking + room + payment) inside one transaction |
| 2 Update | Confirm a booking, fix a phone number, raise a room price by 5 % (old bookings keep their rate), return a room to service |
| 3 Delete | Delete unpaid cancelled bookings (cascade to `booking_rooms`), remove a duplicate guest |
| 4 Aggregations | Bookings per status, monthly revenue, revenue per room type, average stay, payment-method share, December occupancy rate |
| 5 Joins | 5-table reservation list, free rooms for a date range, guests who never booked, in-house guests, upcoming arrivals, outstanding balances |
| 6 Subqueries | `RANK()` window function with a CTE, repeat guests, never-booked rooms, above-average bookings |
| 7 Constraint demos | Six intentionally failing statements showing `CHECK`, `UNIQUE`, foreign-key and trigger protection |

## 6. Demo video

`<Video walkthrough recording tonight after work shift — link to follow via email>`

## 7. Known limitations and future work

- Two sessions inserting overlapping bookings at the exact same moment could both pass the trigger check. A production system would add row locking (`SELECT … FOR UPDATE`) or a stricter isolation level.
- Only six tables by design: staff, hotel branches, seasonal pricing, and extra services (breakfast, spa) are natural extensions.
- A `reviews` table linked to completed bookings, and role-based database users (receptionist, manager) would be sensible next steps.
