<div align="center">
  <h1>ShopManager</h1>
  <p><strong>Business management ERP for wholesale and retail.</strong></p>
  <p>
    <img src="https://img.shields.io/badge/.NET-8-512BD4?logo=dotnet&amp;logoColor=white&amp;style=flat-square" alt=".NET 8" />
    <img src="https://img.shields.io/badge/Blazor-Interactive%20Server-6D28D9?logo=blazor&amp;logoColor=white&amp;style=flat-square" alt="Blazor Interactive Server" />
    <img src="https://img.shields.io/badge/SQLite-Local%20storage-003B57?logo=sqlite&amp;logoColor=white&amp;style=flat-square" alt="SQLite local storage" />
    <img src="https://img.shields.io/badge/Flutter-Mobile%20companion-0277BD?logo=flutter&amp;logoColor=white&amp;style=flat-square" alt="Flutter mobile companion" />
  </p>
  <p><a href="#screenshots">Screenshots</a> · <a href="#features">Features</a> · <a href="#run-locally">Run locally</a> · <a href="#mobile-companion">Mobile companion</a></p>
</div>

ShopManager helps wholesale and retail teams sell by the piece or carton, track stock, and manage customer and supplier balances in their **khata** (account ledger). The Blazor app uses a local SQLite database, with optional Neon PostgreSQL sync and a Flutter companion for offline mobile work.

## Screenshots

The running app with its built-in sample records.

![ShopManager dashboard showing sales, profit, receivables, and cash flow](docs/screenshots/shopmanager-dashboard.png)

| Smart POS | Products & stock |
| --- | --- |
| [![Smart POS with a line-item grid and payment controls](docs/screenshots/shopmanager-smart-pos.png)](docs/screenshots/shopmanager-smart-pos.png) | [![Product catalog with carton and piece counts](docs/screenshots/shopmanager-products-stock.png)](docs/screenshots/shopmanager-products-stock.png) |
| Build an invoice with keyboard shortcuts and record payment at the counter. | Review stock quantities, pack sizes, and prices in the catalog. |

### Financial reports

Filter sales by period, review invoice volume and returns, and see how much was paid at billing. The Reports page also includes cash movement, profit, stock, ledgers, and expenses.

![Financial Reports Sales tab with date filters, key metrics, and sales and payment charts](docs/screenshots/reports-sales.png)

[View the net sales and payments breakdown](docs/screenshots/reports-sales-breakdown.png)

## Features

| Area | What you can do |
| --- | --- |
| Sales & billing | Enter sales with keyboard shortcuts, take full or partial payments, sell on credit, and print invoices or thermal slips. |
| Inventory & purchasing | Track stock in cartons and pieces, record supplier bills, and handle returns and stock adjustments. |
| Customer & supplier ledgers | Review outstanding balances, record payments, and print statements and receipts. |
| Reporting & expenses | Track sales, profit, cash flow, and operating expenses. |
| Backup & sync | Create and restore compressed backups, sync with a phone over the local network, and optionally connect to Neon PostgreSQL. |

## Run locally

With the .NET 8 SDK installed, run these commands from the repository root.

```bash
dotnet restore ShopManager/ShopManager.csproj
dotnet run --project ShopManager/ShopManager.csproj
```

Open [http://localhost:5000](http://localhost:5000). The app creates `shopmanager.db` and seeds starter records on first launch. It listens on port `5000` so a phone on the same Wi-Fi can reach the desktop. Use the app on a trusted local network.

Set `ConnectionStrings__NeonPostgres` in the host environment to enable cloud sync. Clearing that setting keeps the app in SQLite mode.

## Mobile companion

With a Flutter SDK that includes Dart 3.13 or newer and an Android device or emulator ready, run the companion app.

```bash
cd nadeem_traders_mobile
flutter pub get
flutter run
```

In the companion app’s settings, enter the desktop’s LAN address with port `5000`. The mobile app stores data locally in SQLite and syncs with the desktop when it can connect.

## Project layout

| Path | Contents |
| --- | --- |
| [`ShopManager/`](ShopManager/) | ASP.NET Core and Blazor app, EF Core models, backup service, and sync API |
| [Mobile companion](nadeem_traders_mobile/) | Flutter app, local storage, and sync services |
| [`publish.bat`](publish.bat) | Self-contained Windows x64 build script |
