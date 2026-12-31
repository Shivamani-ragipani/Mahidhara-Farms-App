<div align="center">

<img src="app/assets/images/logo_official.png" width="170" alt="Mahidhara Farms logo">

# Mahidhara Farms

### Empowering Farmers · For Global Health

**Cold-pressed oils and natural farm products, directly from 360 farmers to your home.**
Simple ordering for everyone — especially our elders. Big buttons, very little text, minimum clicks, **delivery always FREE**.

![Flutter](https://img.shields.io/badge/Flutter-3.x-02569B?logo=flutter&logoColor=white)
![Supabase](https://img.shields.io/badge/Supabase-Backend-3ECF8E?logo=supabase&logoColor=white)
![Android](https://img.shields.io/badge/Android-Customer%20%2B%20Ops-3DDC84?logo=android&logoColor=white)
![Version](https://img.shields.io/badge/Version-3.0.0-1B7A2E)
![Tests](https://img.shields.io/badge/Tests-58%2F58%20passed-1B7A2E)
![Analyze](https://img.shields.io/badge/Analyze-0%20errors%20%2F%200%20warnings-1B7A2E)

![Banner animation](docs/animations/banner-carousel.gif)

**[Open the interactive Three.js 3D showcase](docs/showcase.html)** — drag to rotate the product ring, scroll to zoom, click a product.

</div>

---

## Screenshots — v3.0.0 Premium UI

Real captures of the running app (`flutter test test/screenshots_test.dart --update-goldens`),
430 × 932 @2x, bundled fonts and Material icons.

| Home | Shop | Product | Cart |
|:---:|:---:|:---:|:---:|
| <img src="docs/screenshots/01-home.png" width="200"> | <img src="docs/screenshots/02-shop.png" width="200"> | <img src="docs/screenshots/03-product-detail.png" width="200"> | <img src="docs/screenshots/04-cart.png" width="200"> |
| 3D cover-flow hero, FREE-delivery promise bar, sliding nav pill | Category shelves with real pack photos | Tilt-3D photo, pack chips, T translate button | Big steppers, bill card, one green checkout button |

| Checkout | Order placed | Orders | Profile |
|:---:|:---:|:---:|:---:|
| <img src="docs/screenshots/05-checkout.png" width="200"> | <img src="docs/screenshots/06-order-success.png" width="200"> | <img src="docs/screenshots/07-orders.png" width="200"> | <img src="docs/screenshots/09-profile.png" width="200"> |
| Details step, UPI or Cash on Delivery | Order ID chip, 3 short next steps, Withdraw | 4-step journey, plain-word status, auto-refresh | Language, saved details, help |

| Support | Ops sign-in | Ops orders (mockup) | Admin panel (mockup) |
|:---:|:---:|:---:|:---:|
| <img src="docs/screenshots/08-support.png" width="200"> | <img src="docs/screenshots/05-ops-login.png" width="200"> | <img src="docs/screenshots/06-ops-orders.png" width="200"> | <img src="docs/screenshots/07-ops-admin.png" width="200"> |
| Support persons from the database | Live capture: forest gradient, logo medallion, white sign-in card | One big next-step button per order | Work waiting for you, Excel report |

> Customer screens and Ops sign-in are live captures of v3.0.0. The remaining
> Ops images are the earlier design mockups: signed-in Ops screens need a live
> Supabase session, which the headless capture harness cannot create. See
> `UI-REDESIGN-REPORT.md`.

## Order journey animation

![Order flow animation](docs/animations/order-flow.gif)

Only four simple steps: **New order → Confirmed → Packing → Delivered**.

---

## What is this?

A complete ordering system for **Mahidhara Farmers Producer Company Ltd, Hyderabad** — two Android apps from one Flutter codebase, Supabase-only backend, no custom server to maintain.

| App | Who uses it | Package |
|---|---|---|
| **Mahidhara Farms** | Customers (mostly old-age persons) | `com.mahidharafarms.app` |
| **Mahidhara Ops** | Admin + operations person | `com.mahidharafarms.ops` |

Both install side by side, with the official green logo as the home-screen icon.

## Customer app highlights

- **19 natural products** — oils, combos, pallilu, karampodi, powders, flours, grains, rice
- Search pinned at top, **7-image slideable banner**, category chips with icons
- Big clear buttons, minimum clicks, profile at top-right
- **UPI** (Google Pay / PhonePe / Paytm + QR + screenshot) or **Cash on Delivery**
- **Delivery always FREE**
- **Customer Support tab** bottom-right: two database support persons, WhatsApp + Call
- No automatic WhatsApp message on ordering — buttons only
- **Withdraw order** before packing; order filters All / New / In progress / Delivered / Withdrawn
- Checkout details save to profile and autofill next time

## Mahidhara Ops highlights

- Email login; admin sees Admin panel, operations sees only orders
- Order cards show who, phone, items, payment in full plain words, total
- **One big next-step button**: Verify payment → Confirm → Packing → Delivered → Cash collected
- Filters with counts, search, order details, WhatsApp/Call customer
- **Formatted Excel export**

## Backend (Supabase only)

```mermaid
flowchart LR
    A[Customer app] -->|publishable key| S[(Supabase)]
    B[Ops app] -->|email login + role| S
    S --> T[Products and prices]
    S --> O[Orders, payments, audit log]
    S --> R[Row Level Security]
```

- Server-side price recomputation in paise; quote-first UPI checkout
- Idempotent orders, rate limits, **Row Level Security** deny-by-default
- Admin/staff roles, payment guards, audit log, refund records
- WhatsApp/support numbers and UPI ID in `app_settings`, set by the owner

## Quick start

```powershell
cd mahidhara-farms/app
flutter pub get
flutter build apk --release --flavor customer -t lib/main.dart
flutter build apk --release --flavor ops -t lib/main_ops.dart
```

Database: run `app/supabase/migrations/001` to `006` in order in the Supabase SQL Editor (**Run without RLS** — editor runs as admin; customer security stays on). Then set numbers/UPI in `app_settings` and add admin/staff users.

## Project structure

```text
mahidhara-farms/
├── README.md
├── docs/
│   ├── showcase.html        Three.js 3D product showcase
│   ├── screenshots/         real app captures (customer) + Ops mockups
│   └── animations/          banner + order-flow GIFs
└── app/
    ├── lib/main.dart        customer app
    ├── lib/main_ops.dart    Ops app
    ├── lib/data/catalog.dart  19 products
    ├── assets/images/       logo + product photos
    ├── supabase/migrations/ 001 to 006
    └── test/                58 tests (unit, widget, screenshot goldens)
```

## Quality

- `flutter analyze` — **0 errors, 0 warnings**
- `flutter test` — **58/58 passed**
- No secrets or keystores in the release zip

## Roadmap

Payment screenshot upload, real photos for 6 products, price confirmations, catalogue publish workflow, admin MFA, legal/FSSAI, signed Play Store release.

<div align="center">

**Mahidhara Farmers Producer Company Ltd, Hyderabad** · [mahidharafarms.com](https://mahidharafarms.com)

*Seed to plate, farmers to family.*

</div>
