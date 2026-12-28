# Sarang Vapers — Inventory Management

A Nuxt 3 inventory management system for vape products built with Supabase authentication, role-based permissions, product CRUD, stock transaction tracking, and dashboard reporting.

## Features

- Supabase authentication with email/password login and registration
- Role-based access control: `SuperAdmin`, `Admin`, and `Staff`
- Permission matrix for page access and actions
- Product management with category support, stock level tracking, and active/inactive toggles
- Stock in / stock out transaction recording with automatic stock updates
- Dashboard with inventory stats, low-stock alerts, and transaction charts
- Transaction history with filtering by type and product
- QR code generation for products
- Nuxt 3 + `@nuxtjs/supabase` + `@nuxt/ui` + Chart.js

## Project Structure

- `app.vue` — application shell and layout wrapper
- `nuxt.config.ts` — Nuxt configuration, Supabase module, and fonts
- `middleware/auth.global.ts` — redirects unauthenticated users to `/login`
- `pages/login.vue` — authentication page for sign in and registration
- `pages/index.vue` — dashboard overview
- `pages/permissions.vue` — role and permission management
- `pages/products.vue` — product catalog and product editor
- `pages/stock-in.vue` — record incoming stock
- `pages/stock-out.vue` — record outgoing stock
- `pages/transactions.vue` — view transaction history
- `components/RoleGate.vue` — conditional rendering based on permission checks
- `components/StatCard.vue` — dashboard statistic cards
- `composables/useInventory.ts` — Supabase CRUD and reporting helpers
- `composables/usePermissionSystem.ts` — role state and access rules
- `supabase/migrations/20260518044731_create_inventory_schema.sql` — database schema and seed data

## Workflow Diagrams

- [Perancangan Model Sistem](./docs/perancangan-model-sistem.md) — use case, deskripsi use case, activity diagram, sequence diagram, class diagram, dan ERD lengkap
- [Use Case Diagram](./usecase-diagram.svg) — application features and access by Staff, Admin, and Super Admin
- [End-to-End Flow](./flow-end-to-end.svg) — authentication, role setup, application modules, and logout

## Setup

1. Install dependencies

```bash
npm install
```

2. Create environment variables

Create a `.env` file in the project root with:

```env
SUPABASE_URL=your-supabase-url
SUPABASE_KEY=your-supabase-anon-key
NUXT_SUPABASE_SERVICE_KEY=your-supabase-service-role-key
NUXT_INITIAL_SUPER_ADMIN_EMAIL=owner@example.com
NUXT_PUBLIC_INITIAL_SUPER_ADMIN_SETUP_ENABLED=true
NUXT_INVENTORY_NOTIFICATION_OWNER_EMAIL=owner@example.com
NUXT_INVENTORY_NOTIFICATION_FROM_EMAIL=Sarang Vapers <inventory@example.com>
NUXT_RESEND_API_KEY=re_your_api_key
```

`SUPABASE_URL` and `SUPABASE_KEY` must refer to the same Supabase project. `NUXT_SUPABASE_SERVICE_KEY` and `NUXT_INITIAL_SUPER_ADMIN_EMAIL` are server-only. The service key may also be supplied as `SUPABASE_SERVICE_ROLE_KEY` or `SUPABASE_SERVICE_KEY`. Supabase Auth Admin operations (listing users and changing roles) require the legacy JWT `service_role` key; a publishable key or an `sb_secret_...` key cannot be used as its Bearer token. The public setup flag only enables the one-time setup request; the server still verifies the signed-in email against the private allowlist. Never expose the service key as a `NUXT_PUBLIC_*` variable. For deployment, configure these variables in the hosting provider and restart/redeploy the Nuxt server.

3. Enable account registration in Supabase

- In **Authentication → Sign In / Providers**, enable the Email provider and allow new user signups.
- In **Authentication → URL Configuration**, set the local Site URL (usually `http://localhost:3000`) and add `http://localhost:3000/login` to the redirect URL allow list.
- Add the deployed site's `/login` URL to the redirect URL allow list as well. The email confirmation link returns users to this page.
- If email confirmation is enabled, users must open the confirmation email before signing in. Configure SMTP/email delivery in Supabase for production.
- Keep the service-role key server-only; never use it as the public `SUPABASE_KEY`.
- Apply all SQL files in `supabase/migrations/` to the same Supabase project.
- Set `NUXT_INITIAL_SUPER_ADMIN_EMAIL` to the exact email that will own the first Super Admin account and set `NUXT_PUBLIC_INITIAL_SUPER_ADMIN_SETUP_ENABLED=true`.
- Register that email using the normal `/login` page. If confirmation is enabled, confirm the email; bootstrap runs when the confirmation callback creates a session or when the account signs in afterward. The server promotes the account only if the signed-in email matches the private allowlist and no trusted Super Admin exists yet. The browser cannot submit a role value.
- After promotion, the application refreshes the Supabase session automatically. Other accounts can then be assigned roles through the Permission page.
- After confirming the Super Admin role works, unset `NUXT_PUBLIC_INITIAL_SUPER_ADMIN_SETUP_ENABLED` (or set it to `false`) and restart/redeploy the app. The server-side allowlist can also be removed after the first account is promoted.
- An optional manual recovery script is available at `supabase/scripts/promote-first-superadmin.sql` for a project owner using Supabase SQL Editor.

4. Run the development server

```bash
npm run dev
```

5. Build for production

```bash
npm run build
npm run preview
```

## Environment Variables

- `SUPABASE_URL` — Supabase project URL
- `SUPABASE_KEY` — Supabase anon/public key
- `NUXT_SUPABASE_SERVICE_KEY` — Legacy JWT `service_role` key; server-only, required for Auth user listing, role administration, and initial setup. Publishable and `sb_secret_...` keys are not valid for Supabase Auth Admin Bearer authentication. `SUPABASE_SERVICE_ROLE_KEY` and `SUPABASE_SERVICE_KEY` are accepted alternatives.
- `NUXT_INITIAL_SUPER_ADMIN_EMAIL` — exact email allowed to claim the first Super Admin role
- `NUXT_PUBLIC_INITIAL_SUPER_ADMIN_SETUP_ENABLED` — set to `true` only during initial Super Admin setup
- `NUXT_INVENTORY_NOTIFICATION_OWNER_EMAIL` — recipient email for the daily inventory report
- `NUXT_INVENTORY_NOTIFICATION_FROM_EMAIL` — verified Resend sender, for example `Sarang Vapers <inventory@example.com>`
- `NUXT_RESEND_API_KEY` — Resend API key used to deliver the report

The app also reads `VITE_SUPABASE_URL` and `VITE_SUPABASE_ANON_KEY` if set.

## Laporan Stok Harian

Aplikasi menjadwalkan laporan produk habis dan hampir habis setiap pukul 23.00 WIB (16.00 UTC). Laporan dikirim ke:

1. `NUXT_INVENTORY_NOTIFICATION_OWNER_EMAIL`, atau
2. `NUXT_INITIAL_SUPER_ADMIN_EMAIL`, atau
3. akun pertama dengan role `SuperAdmin` yang ditemukan.

Rekomendasi pesanan dihitung dari rata-rata penjualan 30 hari terakhir, tren dibanding periode 30 hari sebelumnya, dan target ketersediaan 14 hari. Konfigurasi pengiriman membutuhkan akun [Resend](https://resend.com/) dan alamat sender yang sudah diverifikasi.

Untuk pengujian manual, Super Admin dapat memanggil `POST /api/notifications/inventory-daily` dengan access token bearer aplikasi.

## Authentication & Authorization

- `middleware/auth.global.ts` checks `useSupabaseUser()`.
- Non-authenticated users are redirected to `/login`.
- If a logged-in user visits `/login`, they are redirected to `/`.
- `usePermissionSystem()` reads trusted role metadata from Supabase `app_metadata`; browser storage is only a display cache and is not an authorization source.
- Roles are normalized from fields like `role`, `role_name`, `user_role`, `access_role`, and `roles`.

## Permission System

`usePermissionSystem()` exposes:

- `role`, `roles`, `getRoleLabel()`
- `getPermissionMatrix()`
- `canAccess(key)` and convenience helpers such as `canEditPermissions()`, `canManageProducts()`, `canViewSalesDashboard()`
- Only the server-side admin API can change `app_metadata.role`; users cannot assign their own role from the browser.

`permissions.vue` displays a permission matrix and allows role management for authorized users.

## Inventory Composable

`useInventory()` provides:

- `getCategories()` — fetch category list
- `getProducts(filters)` — fetch products with optional filters
- `createProduct(product)` — insert product
- `updateProduct(id, product)` — update product fields
- `getTransactions(filters)` — fetch stock transactions
- `createTransaction(tx)` — insert stock transaction
- `getDashboardStats()` — compute dashboard numbers from product and transaction data
- `formatCurrency(value)` and `formatDate(date)` helpers

## Database Schema

Defined in `supabase/migrations/20260518044731_create_inventory_schema.sql`.

### Tables

- `categories`
  - `id`, `name`, `color`, `created_at`
- `products`
  - `id`, `name`, `sku`, `category_id`, `description`, `price`, `cost_price`, `stock`, `min_stock`, `unit`, `brand`, `image_url`, `is_active`, `created_at`, `updated_at`
- `transactions`
  - `id`, `product_id`, `type`, `quantity`, `price_per_unit`, `total_price`, `note`, `reference`, `created_at`

### Behavior

- Row-level security is enabled for all tables. The latest inventory access migration restricts product and transaction reads to signed-in users and product mutations to Admin/Super Admin.
- Stock changes are written through an atomic, authenticated database function; direct transaction inserts are not used by the app.
- Purchase invoice procedures are available only to signed-in users. Stock is adjusted once when an invoice is both successful and posted.
- Seed category rows are inserted for vape product categories.

## Notes

- The app uses `@nuxt/ui` components such as `UCard`, `UAlert`, `USelect`, and `UCheckbox`. Interactive buttons share the global button styles, focus indicators, and disabled states in `assets/css/main.css`.
- Dashboard charts use `vue-chartjs` and Chart.js.
- Product pages support search, category filtering, QR code generation, and active/inactive toggles.

## Recommended Next Steps

- Extend the `permissions` matrix with more granular actions.
- Add product image upload support and richer category management.
- Add mobile-friendly responsive styling if needed.
