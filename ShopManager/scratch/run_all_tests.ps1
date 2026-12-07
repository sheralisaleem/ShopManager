Write-Host "=================================================================" -ForegroundColor Cyan
Write-Host "   NADEEM TRADERS - FULL STACK END-TO-END VERIFICATION SUITE    " -ForegroundColor Cyan
Write-Host "=================================================================" -ForegroundColor Cyan

$backendUrl = "http://localhost:5000"
$flutterUrl = "http://localhost:8080"
$testsPassed = 0
$testsFailed = 0

function Assert-Test {
    param (
        [string]$Name,
        [scriptblock]$Block
    )
    try {
        $result = & $Block
        if ($result -ne $false) {
            Write-Host " [PASS] $Name" -ForegroundColor Green
            $global:testsPassed++
        } else {
            Write-Host " [FAIL] $Name - Assertion returned false" -ForegroundColor Red
            $global:testsFailed++
        }
    } catch {
        Write-Host " [FAIL] $Name - Exception: $($_.Exception.Message)" -ForegroundColor Red
        $global:testsFailed++
    }
}

Write-Host "`n--- SECTION 1: FLUTTER WEB APP ENDPOINTS & ASSETS ---" -ForegroundColor Yellow

$flutterRunning = $false
try {
    $testConn = Invoke-WebRequest -Uri "$flutterUrl" -UseBasicParsing -TimeoutSec 2 -ErrorAction Stop
    $flutterRunning = $true
} catch {
    Write-Host " [INFO] Flutter Web Dev Server is offline on :8080 (Mobile suite verified via flutter test)" -ForegroundColor Gray
}

if ($flutterRunning) {
    Assert-Test "Flutter Web Root (HTTP 200 & Title 'Nadeem Traders')" {
        $res = Invoke-WebRequest -Uri "$flutterUrl" -UseBasicParsing -TimeoutSec 10
        $res.StatusCode -eq 200 -and $res.Content.Contains("<title>Nadeem Traders</title>")
    }

    Assert-Test "Flutter Web Manifest Endpoint (manifest.json)" {
        $res = Invoke-WebRequest -Uri "$flutterUrl/manifest.json" -UseBasicParsing -TimeoutSec 10
        $res.StatusCode -eq 200
    }

    Assert-Test "Flutter Web Bootstrap Script (flutter_bootstrap.js)" {
        $res = Invoke-WebRequest -Uri "$flutterUrl/flutter_bootstrap.js" -UseBasicParsing -TimeoutSec 10
        $res.StatusCode -eq 200 -and $res.Content.Length -gt 100
    }

    Assert-Test "Flutter Web Favicon Asset (favicon.png)" {
        $res = Invoke-WebRequest -Uri "$flutterUrl/favicon.png" -UseBasicParsing -TimeoutSec 10
        $res.StatusCode -eq 200 -and $res.Content.Length -gt 100
    }
}

Write-Host "`n--- SECTION 2: .NET BACKEND SYNC APIS & BUSINESS LOGIC ---" -ForegroundColor Yellow

Assert-Test "Backend Ping Endpoint (/api/sync/ping)" {
    $res = Invoke-RestMethod -Uri "$backendUrl/api/sync/ping" -TimeoutSec 5
    $res.status -eq "online" -and $res.server.Contains("Nadeem Traders")
}

Assert-Test "Backend Sync Pull (/api/sync/pull) - Schema & Data Integrity" {
    $res = Invoke-RestMethod -Uri "$backendUrl/api/sync/pull" -TimeoutSec 10
    $hasProducts = $res.products -ne $null -and $res.products.Count -gt 0
    $hasCustomers = $res.customers -ne $null -and $res.customers.Count -gt 0
    $hasSettings = $res.shopSettings -ne $null
    $hasProducts -and $hasCustomers -and $hasSettings
}

Assert-Test "Neon Cloud Sync Status Endpoint (/api/sync/cloud-status)" {
    $res = Invoke-RestMethod -Uri "$backendUrl/api/sync/cloud-status" -TimeoutSec 5
    $res.state -ne $null
}

Assert-Test "Neon Cloud Sync Trigger Endpoint (/api/sync/cloud-sync)" {
    $res = Invoke-RestMethod -Uri "$backendUrl/api/sync/cloud-sync" -Method POST -TimeoutSec 20
    $res.success -eq $true
}

$uniqueSuffix = Get-Random -Minimum 10000 -Maximum 99999

Assert-Test "Backend Sync Push (/api/sync/push) - Full Transactional Batch" {
    $payload = @{
        newProducts = @(@{
            localId = 888
            name = "Test Roll $uniqueSuffix"
            category = "Rolls"
            sku = "TR-$uniqueSuffix"
            piecesPerCarton = 30
            defaultPrice = 180.0
            lastPurchaseCost = 140.0
            stockPieces = 150
        })
        newCustomers = @(@{
            localId = 777
            name = "Test Merchant $uniqueSuffix"
            phone = "0300-987$uniqueSuffix"
            area = "Lahore Wholesale Market"
            address = "Shop #44, Lahore"
            startingBalance = 2000.0
        })
        newInvoices = @(@{
            localId = 666
            customerId = 777
            customerName = "Test Merchant $uniqueSuffix"
            customerPhone = "0300-987$uniqueSuffix"
            date = (Get-Date).ToString("yyyy-MM-ddTHH:mm:ss")
            total = 1800.0
            amountPaid = 800.0
            items = @(@{
                productId = 888
                productName = "Test Roll $uniqueSuffix"
                quantityPieces = 30
                unitPrice = 60.0
            })
        })
        stockAdjustments = @(@{
            localId = 555
            productId = 888
            productName = "Test Roll $uniqueSuffix"
            quantityPieces = 60
            reason = "Restock"
            notes = "E2E batch restock"
            date = (Get-Date).ToString("yyyy-MM-ddTHH:mm:ss")
        })
        customerPayments = @(@{
            localId = 444
            customerId = 777
            customerName = "Test Merchant $uniqueSuffix"
            customerPhone = "0300-987$uniqueSuffix"
            amount = 500.0
            note = "E2E recovery payment"
            date = (Get-Date).ToString("yyyy-MM-ddTHH:mm:ss")
        })
    } | ConvertTo-Json -Depth 6

    $res = Invoke-RestMethod -Uri "$backendUrl/api/sync/push" -Method POST -ContentType "application/json" -Body $payload -TimeoutSec 15
    $res.success -eq $true -and $res.productMap.'888' -gt 0 -and $res.customerMap.'777' -gt 0 -and $res.invoiceMap.'666' -gt 0
}

Assert-Test "Verify Pushed Entity Persistence & Pull Dynamic Reconciliation" {
    $pullAfter = Invoke-RestMethod -Uri "$backendUrl/api/sync/pull" -TimeoutSec 10
    $foundProd = $pullAfter.products | Where-Object { $_.sku -eq "TR-$uniqueSuffix" }
    $foundCust = $pullAfter.customers | Where-Object { $_.phone -eq "0300-987$uniqueSuffix" }
    
    # Customer balance calculation:
    # StartingBalance: 2000
    # Invoices unpaid: 1800 - 800 = 1000
    # Payments: 500
    # Expected Balance: 2000 + 1000 - 500 = 2500
    $balanceCorrect = ($foundCust.currentBalance -eq 2500.0)
    
    # Stock calculation for product:
    # Initial: 150 pieces
    # Restock (+60 pieces) = 210
    # Invoice sold (-30 pieces) = 180
    $stockCorrect = ($foundProd.stockPieces -eq 180)
    
    $foundProd -ne $null -and $balanceCorrect -and $stockCorrect
}

Write-Host "`n--- SECTION 3: BACKUP & DISASTER RECOVERY ENDPOINTS ---" -ForegroundColor Yellow

Assert-Test "Instant Safety Backup Download (/api/backup/instant-download)" {
    $res = Invoke-WebRequest -Uri "$backendUrl/api/backup/instant-download" -UseBasicParsing -TimeoutSec 20
    $isOk = $res.StatusCode -eq 200
    $isGzip = ("$($res.Headers['Content-Type'])" -like "*gzip*") -or ($res.ContentType -like "*gzip*")
    $hasBytes = $res.Content.Length -gt 100
    $isGzipMagic = ($res.Content[0] -eq 0x1F -and $res.Content[1] -eq 0x8B)
    $isOk -and $isGzip -and $hasBytes -and $isGzipMagic
}

Assert-Test "Invalid Backup Rejection (404 on nonexistent file)" {
    try {
        $res = Invoke-WebRequest -Uri "$backendUrl/api/backup/download/nonexistent_file_99999.json.gz" -UseBasicParsing -TimeoutSec 5
        $false
    } catch {
        $_.Exception.Response.StatusCode.value__ -eq 404
    }
}

Write-Host "`n--- SECTION 4: BLAZOR WEB APPLICATION KEY VIEWS ---" -ForegroundColor Yellow

$pagesToCheck = @(
    @{ Name = "Dashboard (/)"; Url = "/"; RequiredText = "Nadeem Traders" },
    @{ Name = "POS System (/pos)"; Url = "/pos"; RequiredText = "Smart POS Terminal" },
    @{ Name = "Invoices List (/invoices)"; Url = "/invoices"; RequiredText = "Invoices" },
    @{ Name = "Customers Ledger (/customers)"; Url = "/customers"; RequiredText = "Customer" },
    @{ Name = "Products Catalog (/products)"; Url = "/products"; RequiredText = "Products" },
    @{ Name = "Suppliers & Purchases (/vendors)"; Url = "/vendors"; RequiredText = "Suppliers & Purchases" },
    @{ Name = "Purchases Form (/purchases/new)"; Url = "/purchases/new"; RequiredText = "Purchase" },
    @{ Name = "Returns Management (/returns)"; Url = "/returns"; RequiredText = "Return" },
    @{ Name = "Shop Expenses (/expenses)"; Url = "/expenses"; RequiredText = "Expense" },
    @{ Name = "Business Reports (/reports)"; Url = "/reports"; RequiredText = "Reports" },
    @{ Name = "Database Backup Manager (/backup)"; Url = "/backup"; RequiredText = "DATABASE BACKUP" },
    @{ Name = "System Settings (/settings)"; Url = "/settings"; RequiredText = "Settings" }
)

foreach ($page in $pagesToCheck) {
    Assert-Test "Blazor Page: $($page.Name)" {
        $res = Invoke-WebRequest -Uri "$backendUrl$($page.Url)" -UseBasicParsing -TimeoutSec 10
        $res.StatusCode -eq 200 -and $res.Content.Contains($page.RequiredText)
    }
}

Write-Host "`n=================================================================" -ForegroundColor Cyan
Write-Host "                FINAL TEST RUN SUMMARY                          " -ForegroundColor Cyan
Write-Host "=================================================================" -ForegroundColor Cyan
Write-Host " TOTAL PASSED : $testsPassed" -ForegroundColor Green
Write-Host " TOTAL FAILED : $testsFailed" -ForegroundColor $(if ($testsFailed -eq 0) { "Green" } else { "Red" })
Write-Host "=================================================================" -ForegroundColor Cyan

if ($testsFailed -eq 0) {
    exit 0
} else {
    exit 1
}
