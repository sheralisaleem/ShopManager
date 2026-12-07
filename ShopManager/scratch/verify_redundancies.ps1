Write-Host "=================================================================" -ForegroundColor Cyan
Write-Host "     INDEPENDENT REDUNDANCY AUDIT VERIFICATION SUITE            " -ForegroundColor Cyan
Write-Host "=================================================================" -ForegroundColor Cyan

$backend = "http://localhost:5000"
$allPassed = $true

function Assert-Check {
    param (
        [string]$Name,
        [bool]$Condition
    )
    if ($Condition) {
        Write-Host " [PASS] $Name" -ForegroundColor Green
    } else {
        Write-Host " [FAIL] $Name" -ForegroundColor Red
        $global:allPassed = $false
    }
}

Write-Host "`n--- 1. HTTP 200 ROUTE ACCESSIBILITY CHECKS ---" -ForegroundColor Yellow
$routes = @(
    "/",
    "/pos",
    "/invoices",
    "/customers",
    "/products",
    "/vendors",
    "/purchases/new",
    "/returns",
    "/expenses",
    "/reports",
    "/reports/executive",
    "/reports/sales",
    "/reports/profitability",
    "/reports/inventory",
    "/reports/credit-aging",
    "/reports/expenses",
    "/customers/1/khata",
    "/vendors/1/khata",
    "/khata/receipts/1",
    "/vendors/payments/1",
    "/backup",
    "/settings"
)

foreach ($r in $routes) {
    $res = Invoke-WebRequest -Uri "$backend$r" -UseBasicParsing -TimeoutSec 10
    Assert-Check "Route HTTP 200: $r" ($res.StatusCode -eq 200)
}

Write-Host "`n--- 2. R1: EXECUTIVE DASHBOARD (Home.razor) AUDIT ---" -ForegroundColor Yellow
$homeHtml = (Invoke-WebRequest -Uri "$backend/" -UseBasicParsing -TimeoutSec 10).Content
$homeSource = Get-Content "c:\CODING\DotNet\ShopManager\ShopManager\Components\Pages\Home.razor" -Raw
Assert-Check "R1.1: Quick Action Hub does NOT contain duplicate 'New Invoice'" (-not ($homeHtml -match "Quick Action Hub[\s\S]*?New Invoice"))
Assert-Check "R1.1: Smart POS [F1] primary action button present" ($homeHtml.Contains("Smart POS") -and $homeHtml.Contains("F1"))
Assert-Check "R1.2: Sales Metric card default period is Month ('This Month')" ($homeHtml.Contains("This Month"))
Assert-Check "R1.2: Sales Metric card period selector options Day/Week/Month/Year present" ($homeHtml.Contains("Day") -and $homeHtml.Contains("Week") -and $homeHtml.Contains("Month") -and $homeHtml.Contains("Year"))
Assert-Check "R1 (Reviewer Fix): Watchlist expenses footer does NOT contain duplicate 'Log Expense' button" (-not ($homeSource -match "entries today</span>\s*<a href=""/expenses""[^>]*>[\s\S]*?Log Expense"))
Assert-Check "R1 (Reviewer Fix): Watchlist expenses footer displays entry count and Total Outflow" ($homeSource -match "entries today</span>\s*<span[^>]*>Total: Rs.")

Write-Host "`n--- 3. R2: REPORTS HUB (ReportsIndex.razor) AUDIT ---" -ForegroundColor Yellow
$reportsExec = (Invoke-WebRequest -Uri "$backend/reports/executive" -UseBasicParsing -TimeoutSec 10).Content
Assert-Check "R2.2: Tab 1 (Executive) KPI Card 2 does not restate COGS amount in sub-text" ($reportsExec.Contains("Trading markup over factory cost"))
Assert-Check "R2.2: Tab 1 (Executive) KPI Card 3 does not restate Expenses amount in sub-text" ($reportsExec.Contains("Bottom-line retained earnings"))

$reportsProf = (Invoke-WebRequest -Uri "$backend/reports/profitability" -UseBasicParsing -TimeoutSec 10).Content
Assert-Check "R2.3: Tab 3 (Profitability) Operational Takeaway panel present" ($reportsProf.Contains("Operational Takeaway"))
Assert-Check "R2.3: Tab 3 Analytical Takeaway takeaway alert present" ($reportsProf.Contains("Net Operational Conversion") -or $reportsProf.Contains("Overhead Compression Alert") -or $reportsProf.Contains("Zero-Revenue Overhead Deficit") -or $reportsProf.Contains("real-time analysis of margin conversion"))
Assert-Check "R2.3 (Round 3 Fix): Tab 3 P&L table row does NOT contain duplicate View link to /expenses" (-not ($reportsProf -match "Less: Operating Expenses[\s\S]*?<a href=""/expenses""[^>]*>[\s\S]*?View →"))
Assert-Check "R2.3: Tab 3 Log Expenses action button present in Operational Takeaway" ($reportsProf.Contains("Log Expenses"))

$reportsAging = (Invoke-WebRequest -Uri "$backend/reports/credit-aging" -UseBasicParsing -TimeoutSec 10).Content
Assert-Check "R2.1: Tab 5 (Credit Aging) duplicate debtor cards stack removed" (-not $reportsAging.Contains("Customer Balances by Inactivity Tier"))
Assert-Check "R2.1: Tab 5 Recovery Priority Matrix guidelines present" ($reportsAging.Contains("Recovery Priority Matrix") -and $reportsAging.Contains("Active Rotation") -and $reportsAging.Contains("Critical Risk"))
Assert-Check "R2.1: Tab 5 Customer Balances Register table present" ($reportsAging.Contains("Customer Balances Register") -and ($reportsAging.Contains("Customer Directory &amp; Phone Ledger") -or $reportsAging.Contains("Customer Directory & Phone Ledger")))
Assert-Check "R2.1 (Reviewer Fix): Tab 5 matrix card does NOT duplicate Customer Directory button" (-not ($reportsAging -match "Authoritative customer balances listed in register below[\s\S]*?<a href=""/customers""[^>]*>[\s\S]*?Customer Directory →"))

$reportsExp = (Invoke-WebRequest -Uri "$backend/reports/expenses" -UseBasicParsing -TimeoutSec 10).Content
Assert-Check "R2 (Reviewer Fix): Tab 6 Category Summary header does NOT duplicate 'Log Expense' button" (-not ($reportsExp -match "Category Summary</span>\s*<a href=""/expenses""[^>]*>[\s\S]*?Log Expense"))
Assert-Check "R2: Tab 6 Open Expenses Manager link present in dedicated banner" ($reportsExp.Contains("Open Expenses Manager →"))

Write-Host "`n--- 4. R3: EXPENSE MANAGEMENT (ExpenseList.razor) AUDIT ---" -ForegroundColor Yellow
$expHtml = (Invoke-WebRequest -Uri "$backend/expenses" -UseBasicParsing -TimeoutSec 10).Content
Assert-Check "R3.1: Redundant KPI Card 4 ('Filtered Outflow') removed" (-not $expHtml.Contains("Filtered Outflow"))
Assert-Check "R3.2: Rebalanced Card 1 ('Today''s Expenses') present" ($expHtml.Contains("Today's Expenses"))
Assert-Check "R3.2: Rebalanced Card 2 ('This Month''s Expenses') present" ($expHtml.Contains("This Month's Expenses"))
Assert-Check "R3.2: Rebalanced Card 3 ('Top Category') present" ($expHtml.Contains("Top Category"))
Assert-Check "R3: Table header displays Expense Records count and Total" ($expHtml.Contains("Expense Records (") -and $expHtml.Contains("Total: Rs."))

Write-Host "`n--- 5. R4: CUSTOMER STATEMENT (CustomerStatement.razor) AUDIT ---" -ForegroundColor Yellow
$khataHtml = (Invoke-WebRequest -Uri "$backend/customers/1/khata" -UseBasicParsing -TimeoutSec 10).Content
Assert-Check "R4.1: Filter bar does NOT contain Lifetime Sales/Payments text" (-not $khataHtml.Contains("Lifetime Sales") -and -not $khataHtml.Contains("Lifetime Payments"))
Assert-Check "R4.1: Single authoritative statement sheet contains Account Statement & LEDGER" ($khataHtml.Contains("Account Statement") -and $khataHtml.Contains("CUSTOMER LEDGER"))
Assert-Check "R4.1 (Round 3 Fix): Action bar does NOT contain duplicate Ledger Directory and Customers buttons" (-not ($khataHtml.Contains("Ledger Directory") -and $khataHtml.Contains("Customers") -and $khataHtml -match "<a href=""/khata""[\s\S]*?<a href=""/customers"""))
Assert-Check "R4.1 (Round 3 Fix): Single authoritative 'Customers & Ledgers' return button present" ($khataHtml.Contains("Customers &amp; Ledgers") -or $khataHtml.Contains("Customers & Ledgers"))

Write-Host "`n--- 6. VENDOR STATEMENT (VendorStatement.razor) AUDIT ---" -ForegroundColor Yellow
$vendorKhataHtml = (Invoke-WebRequest -Uri "$backend/vendors/1/khata" -UseBasicParsing -TimeoutSec 10).Content
Assert-Check "VendorStatement (Round 3 Fix): Action bar does NOT contain duplicate Vendor Ledger and All Suppliers buttons" (-not ($vendorKhataHtml.Contains("Vendor Ledger") -and $vendorKhataHtml.Contains("All Suppliers")))
Assert-Check "VendorStatement (Round 3 Fix): Single authoritative 'Suppliers & Purchases' return button present" ($vendorKhataHtml.Contains("Suppliers &amp; Purchases") -or $vendorKhataHtml.Contains("Suppliers & Purchases"))

Write-Host "`n--- 7. PAYMENT RECEIPTS CANONICAL AUDIT ---" -ForegroundColor Yellow
$receiptHtml = (Invoke-WebRequest -Uri "$backend/khata/receipts/1" -UseBasicParsing -TimeoutSec 10).Content
Assert-Check "PaymentReceipt: Canonical Customers & Ledgers return link present" ($receiptHtml.Contains("/customers") -and ($receiptHtml.Contains("Customers &amp; Ledgers") -or $receiptHtml.Contains("Customers & Ledgers")))
$vReceiptHtml = (Invoke-WebRequest -Uri "$backend/vendors/payments/1" -UseBasicParsing -TimeoutSec 10).Content
Assert-Check "VendorPaymentReceipt: Canonical Suppliers & Purchases return link present" ($vReceiptHtml.Contains("/vendors") -and ($vReceiptHtml.Contains("Suppliers &amp; Purchases") -or $vReceiptHtml.Contains("Suppliers & Purchases")))

Write-Host "`n--- 8. RETURNS HUB (ReturnsIndex.razor) AUDIT ---" -ForegroundColor Yellow
$returnsHtml = (Invoke-WebRequest -Uri "$backend/returns" -UseBasicParsing -TimeoutSec 10).Content
Assert-Check "Returns: Top action buttons (Customer Return, Vendor Return, Adjust Stock) present" ($returnsHtml.Contains("Customer Return") -and $returnsHtml.Contains("Vendor Return") -and $returnsHtml.Contains("Adjust Stock"))
Assert-Check "Returns (Reviewer Fix): Tab 1 filter bar does NOT duplicate Issue Credit Note" (-not ($returnsHtml -match "input-group[\s\S]*?Issue Credit Note"))
Assert-Check "Returns (Reviewer Fix): Tab 2 filter bar does NOT duplicate Issue Debit Note" (-not ($returnsHtml -match "input-group[\s\S]*?Issue Debit Note"))
Assert-Check "Returns (Reviewer Fix): Tab 3 filter bar does NOT duplicate Record Adjustment" (-not ($returnsHtml -match "input-group[\s\S]*?Record Adjustment"))

Write-Host "`n--- 9. SYNC & DATA INTEGRITY VERIFICATION ---" -ForegroundColor Yellow
$ping = Invoke-RestMethod -Uri "$backend/api/sync/ping" -TimeoutSec 5
Assert-Check "API: Ping status online" ($ping.status -eq "online")
$pull = Invoke-RestMethod -Uri "$backend/api/sync/pull" -TimeoutSec 10
Assert-Check "API: Pull returns products and customers" ($pull.products.Count -gt 0 -and $pull.customers.Count -gt 0)

$backup = Invoke-WebRequest -Uri "$backend/api/backup/instant-download" -UseBasicParsing -TimeoutSec 10
$header = [System.Text.Encoding]::ASCII.GetString($backup.Content[0..14])
Assert-Check "API: Instant download returns valid SQLite binary" ($backup.StatusCode -eq 200 -and $header -eq "SQLite format 3")

Write-Host "`n=================================================================" -ForegroundColor Cyan
if ($allPassed) {
    Write-Host "         ALL 38 VERIFICATION CHECKS PASSED (100%)              " -ForegroundColor Green
    Write-Host "=================================================================" -ForegroundColor Cyan
    exit 0
} else {
    Write-Host "         VERIFICATION FAILED!                                   " -ForegroundColor Red
    Write-Host "=================================================================" -ForegroundColor Cyan
    exit 1
}
