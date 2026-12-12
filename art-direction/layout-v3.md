# Kedai Mamak — V3 Corner Shophouse Layout Specification

Source of truth in code: `game/layout_v3.gd`.
Concept reference: `art-direction/concepts/round2/v3-busy-24-hour-mamak-{a-corner,b-griddle,c-plan}.png`.

## World Axes & Footprint

- **`+Z`**: Front / Main Street (cook at `z ≈ -1.5` faces `+Z` over the griddle into the dining room).
- **`-Z`**: Rear / Service Lane (behind the back wall).
- **`+X`**: Right / Side Street (open columns, five-foot way, awning expansion zone).
- **`-X`**: Left / Solid party wall shared with neighbour shophouse units (`FARMASI`, `KEDAI RUNCIT`).
- **`+Y`**: Up (`y = 0.0` is finished floor & five-foot way level).

| Zone | X range (m) | Z range (m) | Y range (m) | Notes |
| --- | --- | --- | --- | --- |
| Corner unit interior | `-6.00 .. +6.00` (12.0 m) | `-3.12 .. +6.48` (9.6 m) | `0.00 .. 3.30` | Ground-floor ceiling at `y = 3.30`; upper storey `y = 3.75 .. 6.85` (group `upper_storey`) |
| Neighbour unit 1 (`FARMASI`) | `-12.12 .. -6.12` (6.0 m) | `-3.20 .. +6.60` | `0.00 .. 6.85` | Closed placeholder frontage continuing left |
| Neighbour unit 2 (`KEDAI RUNCIT`) | `-18.12 .. -12.12` (6.0 m) | `-3.20 .. +6.60` | `0.00 .. 6.85` | Closed placeholder frontage continuing left |
| Front five-foot way (kaki lima) | `-6.00 .. +8.10` | `+6.48 .. +8.48` (2.0 m) | `0.00` | Covered by ground-floor overhang; hosts Table 07 |
| Right five-foot way (kaki lima) | `+6.00 .. +8.10` (2.1 m) | `-3.20 .. +8.48` | `0.00` | Wraps corner to main street; hosts Table 08 |
| Awning expansion area (locked) | `+8.10 .. +10.50` (2.4 m) | `-2.20 .. +6.40` (8.6 m) | `0.00` | Under side-street striped awning; hosts locked Tables 09–11 |
| Main street kerb & road | `-30.0 .. +10.65` | Road `+8.60 .. +17.80` | `-0.14` | Raised zebra at x = 7.85. Opposite walk to z = 19.35 |
| Side street kerb & road | Road `+10.65 .. +19.55` | `-33.0 .. +8.60` | `-0.14` | Raised zebra at z = 5.80. Opposite walk to x = 20.95 |
| Service lane (behind shop) | `-30.0 .. +10.65` | `-7.45 .. -3.48` | `-0.04` | Back door joins the side walk via the lane |
| Neighbour walks | Main `-30 .. -6`, side `8.50 .. 10.65` | Main `6.88 .. 8.60`, side to `-33` | `0.00` | Walk past the pharmacy, grocer, laundrette and bakery |

The player envelope runs from (-30, -33) to (20.95, 19.35) in XZ. The solid blocks in `Layout.STREET_BLOCKS` exclude the buildings, junction and roads except for two 2.30 m wide crossing corridors. Vehicles yield from both directions when anyone steps onto the tactile paving. A vehicle already on the stripes clears them before players can step off the kerb. The headless layout regression checks the street shell at half-degree intervals from 11 viewpoints and both eye heights.

## Doors & Clear Openings

- **Back door**: in back wall at `z = -3.12`, **`x = +4.55 .. +5.75`** (`1.20 m` wide, center `(5.15, 0, -3.12)`, height `2.35 m`), hinged on the left outside edge swung flat against the outer back wall (`x = 3.55..4.55, z = -3.25`).
- **Front open bays (`z = +6.48`)**: three open spans between square columns (`-5.70..-2.29` = `3.41 m`, `-1.91..+1.91` = `3.82 m`, `+2.29..+5.81` = `3.52 m`).
- **Right open bays (`x = +6.00`)**: two open spans (`z = +0.20..+3.15` = `2.95 m`, `z = +3.53..+6.29` = `2.76 m`).
- **Left staff aisle**: `x = -5.88 .. -4.83` (`1.05 m` clear width, center `x = -5.35`), running from back-left kitchen (`z = -2.2`) behind Drinks Bar, Curry Display, and BAYAR till to `z = +5.95`.

## Collision Bodies (`StaticBody3D`)

| Tag | Name / Role | Position `(x, y, z)` | Size `(x, y, z)` | Rotation Y | Notes |
| --- | --- | --- | --- | --- | --- |
| `ground` | Floor, streets, service lane | `(-5.0, -0.1, -7.0)` | `(56.0, 0.2, 56.0)` | `0` | Accepts crate placement |
| `wall` | Back wall (left of back door) | `(-0.725, 1.65, -3.12)` | `(10.55, 3.30, 0.16)` | `0` | Spans `x = -6.00 .. +4.55` |
| `wall` | Back wall (right of back door) | `(5.875, 1.65, -3.12)` | `(0.25, 3.30, 0.16)` | `0` | Spans `x = +5.75 .. +6.00` |
| `wall` | Left solid party wall | `(-6.00, 1.65, 1.68)` | `(0.24, 3.30, 9.76)` | `0` | Inner face `x = -5.88` |
| `wall` | Right kitchen-end wall | `(6.00, 1.65, -1.46)` | `(0.24, 3.30, 3.32)` | `0` | Spans `z = -3.12 .. +0.20` |
| `wall` | Front-left party pier | `(-5.88, 1.65, 6.48)` | `(0.36, 3.30, 0.38)` | `0` | Square column |
| `wall` | Front column 1 | `(-2.10, 1.65, 6.48)` | `(0.38, 3.30, 0.38)` | `0` | Square column |
| `wall` | Front column 2 | `(2.10, 1.65, 6.48)` | `(0.38, 3.30, 0.38)` | `0` | Square column |
| `wall` | Front-right corner column | `(6.00, 1.65, 6.48)` | `(0.38, 3.30, 0.38)` | `0` | Square column |
| `wall` | Right side column | `(6.00, 1.65, 3.34)` | `(0.38, 3.30, 0.38)` | `0` | Square column |
| `counter` | Pass / plate worktop (`stations.plate`) | `(-2.10, 0.50, 0.00)` | `(2.04, 1.00, 1.14)` | `PI` | Unchanged; plate stack at world `(-2.55, 1.046, 0.24)` |
| `grill` | Roti griddle (`stations.grill`) | `(0.00, 0.50, 0.00)` | `(2.04, 1.00, 1.14)` | `PI` | Unchanged; ticket clip at world `(-0.83, 1.27, 0.46)` |
| `counter` | Prep worktop (`stations.prep`) | `(2.10, 0.50, 0.00)` | `(2.04, 1.00, 1.14)` | `PI` | Unchanged; dough bowl at world `(2.65, 1.08, 0.26)` |
| `stack` | Plate stack (child of `plate`) | `(-2.55, 1.046, 0.24)` | `(0.47, 0.092, 0.47)` | `PI` | Finite stack (`PLATE_COUNT = 6`) |
| `bowl` | Dough bowl (child of `prep`) | `(2.65, 1.08, 0.26)` | `(0.43, 0.17, 0.43)` | `PI` | Holds poured dough portions |
| `bottle` | Oil bottles ×2 (children of `prep`) | `(1.65/1.40, 1.16, 0.35)` | `(0.11, 0.32, 0.11)` | `PI` | Counter props |
| `computer` | Purchase terminal | `(-3.90, 1.02, -2.74)` | `(0.66, 0.56, 0.40)` | `0` | Desk base `(-3.90, 0, -2.72)` |
| `sink` | Stainless double sink | `(3.46, 0.45, -2.69)` | `(1.86, 0.90, 0.68)` | `0` | Centre wash basin, one plate at a time |
| `tub` | Dirty bus tub | `(4.06, 0.91, -2.66)` | `(0.54, 0.08, 0.49)` | `0` | Six waiting plates nested in the right basin |
| `rack` | Drying rack | `(2.85, 1.06, -2.66)` | `(0.54, 0.38, 0.46)` | `0` | Six upright slots on the left drainboard |
| `fixture` | Drinks bar (teh tarik prop) | `(-4.48, 0.49, 0.85)` | `(0.70, 0.98, 1.85)` | `0` | Left wall counter row |
| `fixture` | Curry display cabinet (prop) | `(-4.48, 0.49, 2.85)` | `(0.70, 0.98, 1.95)` | `0` | Left wall counter row |
| `till` | BAYAR checkout counter | `(-4.48, 0.49, 4.75)` | `(1.30, 0.98, 0.70)` | `PI/2` | `BAYAR` faces `+X`; `RESIT`/keys face `-X` (`x = -5.35`) |
| `sign` | BUKA/TUTUP hanging sign | `(-5.05, 2.15, 6.28)` | `(0.50, 0.28, 0.05)` | `0` | Flippable from cashier stand `(-5.35, 0.87, 5.20)` |
| `ticket` | PESANAN clip (child of `grill`) | `(-0.83, 1.27, 0.46)` | `(0.28, 0.26, 0.04)` | `PI` | Displays active orders |
| `table` | Tables `01`–`11` | See table below | `(1.30, 0.80, 0.85)` | `0` or `PI/2` | `01–08` active, `09–11` locked |

## Tables, Seats & Runner Stand Points

All tables have collider size `(1.30, 0.80, 0.85)` and two stools at local `x = ±0.92`.

| # | Zone | Status | Center `(x, y, z)` | Rot Y | Customer Seat `(x, y, z)` | Seat Yaw | Runner Stand `(x, y, z)` | Nearest Exit |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 01 | Indoor | Active | `(-1.85, 0.4, 2.25)` | `0` | `(-0.93, 0, 2.25)` | `-PI/2` | `(-1.85, 0.87, 1.20)` | Main |
| 02 | Indoor | Active | `(1.15, 0.4, 2.25)` | `0` | `(2.07, 0, 2.25)` | `-PI/2` | `(1.15, 0.87, 1.20)` | Main |
| 03 | Indoor | Active | `(4.15, 0.4, 2.25)` | `0` | `(5.07, 0, 2.25)` | `-PI/2` | `(4.15, 0.87, 1.20)` | Side |
| 04 | Indoor | Active | `(-1.85, 0.4, 4.55)` | `0` | `(-0.93, 0, 4.55)` | `-PI/2` | `(-1.85, 0.87, 3.45)` | Main |
| 05 | Indoor | Active | `(1.15, 0.4, 4.55)` | `0` | `(2.07, 0, 4.55)` | `-PI/2` | `(1.15, 0.87, 3.45)` | Main |
| 06 | Indoor | Active | `(4.15, 0.4, 4.55)` | `0` | `(5.07, 0, 4.55)` | `-PI/2` | `(4.15, 0.87, 3.45)` | Side |
| 07 | Five-foot way | Active | `(3.85, 0.4, 7.55)` | `0` | `(2.93, 0, 7.55)` | `+PI/2` | `(3.85, 0.87, 6.45)` | Main |
| 08 | Five-foot way | Active | `(7.15, 0.4, 1.85)` | `PI/2` | `(7.15, 0, 2.77)` | `PI` | `(6.05, 0.87, 1.85)` | Side |
| 09 | Expansion | Locked | `(9.30, 0.4, -0.35)` | `PI/2` | `(9.30, 0, 0.57)` | `PI` | `(8.20, 0.87, -0.35)` | Side |
| 10 | Expansion | Locked | `(9.30, 0.4, 2.25)` | `PI/2` | `(9.30, 0, 3.17)` | `PI` | `(8.20, 0.87, 2.25)` | Side |
| 11 | Expansion | Locked | `(9.30, 0.4, 4.85)` | `PI/2` | `(9.30, 0, 5.77)` | `PI` | `(8.20, 0.87, 4.85)` | Side |

## Routes & Delivery

- **Main-street arrivals**: spawn `(0.15, 0, 10.60)` → `(0.15, 0, 6.90)` → lobby `(-0.35, 0, 5.65)`.
- **Side-street arrivals**: spawn `(12.20, 0, 6.45)` → `(7.80, 0, 6.45)` → `(7.80, 0, 5.65)` → lobby `(5.45, 0, 5.65)`.
- **BAYAR queue**: first spot `(-3.55, 0, 4.75)` facing `-X`, stepping `+0.75 m` in `+X` per waiting diner; exit straight out main street via `(-3.55, 0, 6.90)` → `(-3.55, 0, 10.60)`.
- **Service-lane delivery**: lorry drives along `z = -6.20` from behind the shutter at `x = -42.0` to `STOP_X = +6.20` and reverses into the same bay; abang steps off at `(5.20, 0, -5.30)` and drops crates outside the back door at `z = -4.05 / -4.75`, `x = 3.75 .. 6.55`.
