using System.Data;
using System.IO.Compression;
using System.Text.Json;
using Microsoft.EntityFrameworkCore;
using ShopManager.Data;
using ShopManager.Models;

namespace ShopManager.Services;

public class BackupInfo
{
    public string FileName { get; set; } = string.Empty;
    public string FilePath { get; set; } = string.Empty;
    public long SizeBytes { get; set; }
    public DateTime CreatedAt { get; set; }
    public string BackupType { get; set; } = "Manual"; // "Manual", "Daily Auto", "Pre-Restore Safety", "Uploaded"
    public int InvoicesCount { get; set; }
    public int CustomersCount { get; set; }
    public int ProductsCount { get; set; }

    public string FormattedSize => SizeBytes < 1024 * 1024
        ? $"{SizeBytes / 1024.0:F1} KB"
        : $"{SizeBytes / (1024.0 * 1024.0):F2} MB";

    public string RelativeTime
    {
        get
        {
            var span = DateTime.Now - CreatedAt;
            if (span.TotalMinutes < 1) return "Just now";
            if (span.TotalMinutes < 60) return $"{(int)span.TotalMinutes} min ago";
            if (span.TotalHours < 24 && CreatedAt.Date == DateTime.Today) return $"Today at {CreatedAt:hh:mm tt}";
            if (span.TotalDays < 2 && CreatedAt.Date == DateTime.Today.AddDays(-1)) return $"Yesterday at {CreatedAt:hh:mm tt}";
            return CreatedAt.ToString("dd MMM yyyy, hh:mm tt");
        }
    }
}

public class BackupOperationResult
{
    public bool Success { get; set; }
    public string Message { get; set; } = string.Empty;
    public BackupInfo? Backup { get; set; }
}

public class RestoreOperationResult
{
    public bool Success { get; set; }
    public string Message { get; set; } = string.Empty;
    public string? SafetyBackupFileName { get; set; }
    public int InvoicesCount { get; set; }
    public int CustomersCount { get; set; }
    public int ProductsCount { get; set; }
}

public class DatabaseStats
{
    public long FileSizeBytes { get; set; }
    public string FormattedSize => FileSizeBytes < 1024 * 1024
        ? $"{FileSizeBytes / 1024.0:F1} KB"
        : $"{FileSizeBytes / (1024.0 * 1024.0):F2} MB";
    public int TotalInvoices { get; set; }
    public int TotalCustomers { get; set; }
    public int TotalProducts { get; set; }
    public decimal TotalReceivables { get; set; }
    public decimal TotalMarketUdhaar { get => TotalReceivables; set => TotalReceivables = value; }
    public DateTime? LastBackupTime { get; set; }
    public int TotalBackupsCount { get; set; }
}

public class ShopBackupPayload
{
    public string Version { get; set; } = "1.0";
    public DateTime CreatedAt { get; set; } = DateTime.Now;
    public string DatabaseType { get; set; } = "NadeemTraders_Hybrid";
    public List<ShopSetting> ShopSettings { get; set; } = new();
    public List<Product> Products { get; set; } = new();
    public List<Customer> Customers { get; set; } = new();
    public List<Vendor> Vendors { get; set; } = new();
    public List<Invoice> Invoices { get; set; } = new();
    public List<InvoiceItem> InvoiceItems { get; set; } = new();
    public List<CustomerPayment> CustomerPayments { get; set; } = new();
    public List<PurchaseBill> PurchaseBills { get; set; } = new();
    public List<PurchaseBillItem> PurchaseBillItems { get; set; } = new();
    public List<VendorPayment> VendorPayments { get; set; } = new();
    public List<SalesReturn> SalesReturns { get; set; } = new();
    public List<SalesReturnItem> SalesReturnItems { get; set; } = new();
    public List<PurchaseReturn> PurchaseReturns { get; set; } = new();
    public List<PurchaseReturnItem> PurchaseReturnItems { get; set; } = new();
    public List<Return> Returns { get; set; } = new();
    public List<StockAdjustment> StockAdjustments { get; set; } = new();
    public List<Expense> Expenses { get; set; } = new();
}

public class DatabaseBackupService
{
    private readonly string _backupDirectory;
    private readonly string _liveDbFilePath;
    private readonly IDbContextFactory<AppDbContext> _dbFactory;
    private readonly ILogger<DatabaseBackupService> _logger;

    public DatabaseBackupService(
        IConfiguration configuration,
        IDbContextFactory<AppDbContext> dbFactory,
        ILogger<DatabaseBackupService> logger)
    {
        _dbFactory = dbFactory;
        _logger = logger;

        _liveDbFilePath = Path.Combine(Directory.GetCurrentDirectory(), "shopmanager.db");
        _backupDirectory = Path.Combine(Directory.GetCurrentDirectory(), "Backups");
        if (!Directory.Exists(_backupDirectory))
        {
            Directory.CreateDirectory(_backupDirectory);
        }
    }

    public string BackupDirectory => _backupDirectory;

    /// <summary>
    /// Creates a complete, compressed JSON/GZip transactional snapshot of the database.
    /// </summary>
    public async Task<BackupOperationResult> CreateBackupAsync(string? prefix = null, string type = "Manual")
    {
        try
        {
            prefix = string.IsNullOrWhiteSpace(prefix) ? "ShopManager_Backup" : prefix.Trim();
            var timestamp = DateTime.Now.ToString("yyyy-MM-dd_HH-mm-ss");
            var fileName = $"{prefix}_{timestamp}.json.gz";
            var targetPath = Path.Combine(_backupDirectory, fileName);

            await using var db = await _dbFactory.CreateDbContextAsync();

            var payload = new ShopBackupPayload
            {
                CreatedAt = DateTime.Now,
                ShopSettings = await db.ShopSettings.AsNoTracking().ToListAsync(),
                Products = await db.Products.AsNoTracking().OrderBy(p => p.Id).ToListAsync(),
                Customers = await db.Customers.AsNoTracking().OrderBy(c => c.Id).ToListAsync(),
                Vendors = await db.Vendors.AsNoTracking().OrderBy(v => v.Id).ToListAsync(),
                Invoices = await db.Invoices.AsNoTracking().OrderBy(i => i.Id).ToListAsync(),
                InvoiceItems = await db.InvoiceItems.AsNoTracking().OrderBy(ii => ii.Id).ToListAsync(),
                CustomerPayments = await db.CustomerPayments.AsNoTracking().OrderBy(cp => cp.Id).ToListAsync(),
                PurchaseBills = await db.PurchaseBills.AsNoTracking().OrderBy(pb => pb.Id).ToListAsync(),
                PurchaseBillItems = await db.PurchaseBillItems.AsNoTracking().OrderBy(pbi => pbi.Id).ToListAsync(),
                VendorPayments = await db.VendorPayments.AsNoTracking().OrderBy(vp => vp.Id).ToListAsync(),
                SalesReturns = await db.SalesReturns.AsNoTracking().OrderBy(sr => sr.Id).ToListAsync(),
                SalesReturnItems = await db.SalesReturnItems.AsNoTracking().OrderBy(sri => sri.Id).ToListAsync(),
                PurchaseReturns = await db.PurchaseReturns.AsNoTracking().OrderBy(pr => pr.Id).ToListAsync(),
                PurchaseReturnItems = await db.PurchaseReturnItems.AsNoTracking().OrderBy(pri => pri.Id).ToListAsync(),
                Returns = await db.Returns.AsNoTracking().OrderBy(r => r.Id).ToListAsync(),
                StockAdjustments = await db.StockAdjustments.AsNoTracking().OrderBy(sa => sa.Id).ToListAsync(),
                Expenses = await db.Expenses.AsNoTracking().OrderBy(e => e.Id).ToListAsync()
            };

            var jsonBytes = JsonSerializer.SerializeToUtf8Bytes(payload, new JsonSerializerOptions { WriteIndented = false });
            await using (var fileStream = new FileStream(targetPath, FileMode.Create, FileAccess.Write, FileShare.None))
            await using (var gzipStream = new GZipStream(fileStream, CompressionLevel.Optimal))
            {
                await gzipStream.WriteAsync(jsonBytes);
            }

            var fileInfo = new FileInfo(targetPath);
            var info = new BackupInfo
            {
                FileName = fileName,
                FilePath = targetPath,
                SizeBytes = fileInfo.Length,
                CreatedAt = DateTime.Now,
                BackupType = type,
                InvoicesCount = payload.Invoices.Count,
                CustomersCount = payload.Customers.Count,
                ProductsCount = payload.Products.Count
            };

            _logger.LogInformation("Database backup created successfully: {FileName} ({Size})", fileName, info.FormattedSize);

            return new BackupOperationResult
            {
                Success = true,
                Message = $"Compressed backup snapshot created: {fileName}",
                Backup = info
            };
        }
        catch (Exception ex)
        {
            _logger.LogError(ex, "Failed to create database backup.");
            return new BackupOperationResult
            {
                Success = false,
                Message = $"Backup failed: {ex.Message}"
            };
        }
    }

    /// <summary>
    /// Scans the Backups/ directory and returns all snapshots sorted newest first.
    /// </summary>
    public List<BackupInfo> GetBackups()
    {
        var result = new List<BackupInfo>();
        if (!Directory.Exists(_backupDirectory)) return result;

        var patterns = new[] { "*.json.gz", "*.json", "*.db" };
        var files = patterns.SelectMany(p => Directory.GetFiles(_backupDirectory, p)).Distinct();

        foreach (var file in files)
        {
            var fi = new FileInfo(file);
            var name = fi.Name;

            var type = "Manual";
            if (name.StartsWith("Daily_AutoBackup", StringComparison.OrdinalIgnoreCase))
                type = "Daily Auto";
            else if (name.StartsWith("PreRestore_Safety", StringComparison.OrdinalIgnoreCase))
                type = "Pre-Restore Safety";
            else if (name.StartsWith("Uploaded", StringComparison.OrdinalIgnoreCase))
                type = "Uploaded External";

            result.Add(new BackupInfo
            {
                FileName = name,
                FilePath = file,
                SizeBytes = fi.Length,
                CreatedAt = fi.CreationTime > fi.LastWriteTime ? fi.CreationTime : fi.LastWriteTime,
                BackupType = type
            });
        }

        return result.OrderByDescending(b => b.CreatedAt).ToList();
    }

    /// <summary>
    /// Restores a backup file (either a compressed .json.gz or a legacy .db SQLite snapshot).
    /// </summary>
    public async Task<RestoreOperationResult> RestoreBackupAsync(string fileName)
    {
        try
        {
            var backupPath = Path.Combine(_backupDirectory, fileName);
            if (!File.Exists(backupPath))
            {
                return new RestoreOperationResult
                {
                    Success = false,
                    Message = $"Backup file not found: {fileName}"
                };
            }

            // Step 1: Detect file format
            var isSqlite = false;
            using (var fs = new FileStream(backupPath, FileMode.Open, FileAccess.Read, FileShare.Read))
            {
                var header = new byte[16];
                var read = await fs.ReadAsync(header);
                if (read >= 15 && System.Text.Encoding.ASCII.GetString(header, 0, 15) == "SQLite format 3")
                {
                    isSqlite = true;
                }
            }

            // Step 2: Create Emergency Pre-Restore Safety Backup
            var safetyRes = await CreateBackupAsync("PreRestore_Safety", "Pre-Restore Safety");
            var safetyName = safetyRes.Success ? safetyRes.Backup?.FileName : null;

            if (isSqlite)
            {
                // Restore legacy SQLite database snapshot directly
                Microsoft.Data.Sqlite.SqliteConnection.ClearAllPools();
                File.Copy(backupPath, _liveDbFilePath, true);
                Microsoft.Data.Sqlite.SqliteConnection.ClearAllPools();

                await using var db = await _dbFactory.CreateDbContextAsync();
                return new RestoreOperationResult
                {
                    Success = true,
                    Message = $"Legacy SQLite backup restored successfully! Safety snapshot: '{safetyName}'.",
                    SafetyBackupFileName = safetyName,
                    InvoicesCount = await db.Invoices.CountAsync(),
                    CustomersCount = await db.Customers.CountAsync(),
                    ProductsCount = await db.Products.CountAsync()
                };
            }

            // Native JSON/GZip restore
            ShopBackupPayload? payload = null;
            if (fileName.EndsWith(".gz", StringComparison.OrdinalIgnoreCase))
            {
                await using var fs = File.OpenRead(backupPath);
                await using var gz = new GZipStream(fs, CompressionMode.Decompress);
                payload = await JsonSerializer.DeserializeAsync<ShopBackupPayload>(gz);
            }
            else
            {
                await using var fs = File.OpenRead(backupPath);
                payload = await JsonSerializer.DeserializeAsync<ShopBackupPayload>(fs);
            }

            if (payload == null)
            {
                return new RestoreOperationResult
                {
                    Success = false,
                    Message = "Invalid backup file: Could not parse database payload."
                };
            }

            Microsoft.Data.Sqlite.SqliteConnection.ClearAllPools();
            await using (var db = await _dbFactory.CreateDbContextAsync())
            {
                await db.Database.EnsureDeletedAsync();
                await db.Database.EnsureCreatedAsync();

                if (payload.ShopSettings.Count > 0) await db.ShopSettings.AddRangeAsync(payload.ShopSettings);
                if (payload.Products.Count > 0) await db.Products.AddRangeAsync(payload.Products);
                if (payload.Customers.Count > 0) await db.Customers.AddRangeAsync(payload.Customers);
                if (payload.Vendors.Count > 0) await db.Vendors.AddRangeAsync(payload.Vendors);
                await db.SaveChangesAsync();

                if (payload.Invoices.Count > 0) await db.Invoices.AddRangeAsync(payload.Invoices);
                if (payload.CustomerPayments.Count > 0) await db.CustomerPayments.AddRangeAsync(payload.CustomerPayments);
                if (payload.PurchaseBills.Count > 0) await db.PurchaseBills.AddRangeAsync(payload.PurchaseBills);
                if (payload.VendorPayments.Count > 0) await db.VendorPayments.AddRangeAsync(payload.VendorPayments);
                if (payload.Expenses.Count > 0) await db.Expenses.AddRangeAsync(payload.Expenses);
                await db.SaveChangesAsync();

                if (payload.InvoiceItems.Count > 0) await db.InvoiceItems.AddRangeAsync(payload.InvoiceItems);
                if (payload.PurchaseBillItems.Count > 0) await db.PurchaseBillItems.AddRangeAsync(payload.PurchaseBillItems);
                if (payload.SalesReturns.Count > 0) await db.SalesReturns.AddRangeAsync(payload.SalesReturns);
                if (payload.PurchaseReturns.Count > 0) await db.PurchaseReturns.AddRangeAsync(payload.PurchaseReturns);
                if (payload.StockAdjustments.Count > 0) await db.StockAdjustments.AddRangeAsync(payload.StockAdjustments);
                await db.SaveChangesAsync();

                if (payload.SalesReturnItems.Count > 0) await db.SalesReturnItems.AddRangeAsync(payload.SalesReturnItems);
                if (payload.PurchaseReturnItems.Count > 0) await db.PurchaseReturnItems.AddRangeAsync(payload.PurchaseReturnItems);
                if (payload.Returns.Count > 0) await db.Returns.AddRangeAsync(payload.Returns);
                await db.SaveChangesAsync();
            }

            _logger.LogInformation("Database restored successfully from {FileName}. Safety snapshot: {Safety}", fileName, safetyName);

            return new RestoreOperationResult
            {
                Success = true,
                Message = $"Database restored successfully from '{fileName}'! Safety snapshot: '{safetyName}'.",
                SafetyBackupFileName = safetyName,
                InvoicesCount = payload.Invoices.Count,
                CustomersCount = payload.Customers.Count,
                ProductsCount = payload.Products.Count
            };
        }
        catch (Exception ex)
        {
            _logger.LogError(ex, "Failed to restore database from {FileName}", fileName);
            return new RestoreOperationResult
            {
                Success = false,
                Message = $"Database restore failed: {ex.Message}"
            };
        }
    }

    /// <summary>
    /// Restores a database from an uploaded stream (USB drive, cloud download).
    /// </summary>
    public async Task<RestoreOperationResult> UploadAndRestoreAsync(Stream fileStream, string originalFileName)
    {
        try
        {
            var ext = Path.GetExtension(originalFileName);
            if (originalFileName.EndsWith(".json.gz", StringComparison.OrdinalIgnoreCase))
            {
                ext = ".json.gz";
            }

            var cleanName = Path.GetFileNameWithoutExtension(originalFileName);
            var safeName = $"Uploaded_{DateTime.Now:yyyy-MM-dd_HH-mm-ss}_{cleanName}{ext}";
            var targetPath = Path.Combine(_backupDirectory, safeName);

            await using (var fs = new FileStream(targetPath, FileMode.Create, FileAccess.Write))
            {
                await fileStream.CopyToAsync(fs);
            }

            return await RestoreBackupAsync(safeName);
        }
        catch (Exception ex)
        {
            _logger.LogError(ex, "Failed to upload and restore database file");
            return new RestoreOperationResult
            {
                Success = false,
                Message = $"Failed to upload and restore file: {ex.Message}"
            };
        }
    }

    /// <summary>
    /// Automatically runs once a day to ensure daily crash protection.
    /// </summary>
    public async Task EnsureDailyBackupAsync()
    {
        try
        {
            var backups = GetBackups();
            var today = DateTime.Today;
            var hasTodayBackup = backups.Any(b => b.CreatedAt.Date == today);

            if (!hasTodayBackup)
            {
                _logger.LogInformation("No backup found for today ({Date}). Creating automatic daily backup snapshot...", today.ToString("yyyy-MM-dd"));
                await CreateBackupAsync($"Daily_AutoBackup_{today:yyyy-MM-dd}", "Daily Auto");
            }
        }
        catch (Exception ex)
        {
            _logger.LogError(ex, "Error while executing daily automatic backup check.");
        }
    }

    /// <summary>
    /// Deletes a backup snapshot from the Backups/ directory.
    /// </summary>
    public bool DeleteBackup(string fileName)
    {
        try
        {
            var targetPath = Path.Combine(_backupDirectory, fileName);
            if (File.Exists(targetPath))
            {
                File.Delete(targetPath);
                return true;
            }
            return false;
        }
        catch (Exception ex)
        {
            _logger.LogError(ex, "Failed to delete backup file {FileName}", fileName);
            return false;
        }
    }

    /// <summary>
    /// Retrieves live database statistics (file size, total records, debtor receivables, last backup).
    /// </summary>
    public async Task<DatabaseStats> GetDatabaseStatsAsync()
    {
        var stats = new DatabaseStats();
        try
        {
            var backups = GetBackups();
            stats.TotalBackupsCount = backups.Count;
            stats.LastBackupTime = backups.FirstOrDefault()?.CreatedAt;

            if (File.Exists(_liveDbFilePath))
            {
                stats.FileSizeBytes = new FileInfo(_liveDbFilePath).Length;
            }

            await using var db = await _dbFactory.CreateDbContextAsync();
            stats.TotalInvoices = await db.Invoices.CountAsync();
            stats.TotalCustomers = await db.Customers.CountAsync();
            stats.TotalProducts = await db.Products.CountAsync();

            // Calculate total customer receivables
            var customers = await db.Customers
                .Include(c => c.Invoices)
                .Include(c => c.Payments)
                .Include(c => c.SalesReturns)
                .ToListAsync();
            var totalReceivables = 0m;
            foreach (var c in customers)
            {
                var starting = c.StartingBalance;
                var invDue = c.Invoices.Sum(i => i.Total - i.AmountPaid);
                var paid = c.Payments.Sum(p => p.Amount);
                var credited = c.SalesReturns.Sum(r => r.CreditReductionAmount);
                var bal = Math.Max(0m, starting + invDue - paid - credited);
                if (bal > 0) totalReceivables += bal;
            }
            stats.TotalReceivables = totalReceivables;
        }
        catch (Exception ex)
        {
            _logger.LogError(ex, "Error calculating database statistics.");
        }

        return stats;
    }
}
