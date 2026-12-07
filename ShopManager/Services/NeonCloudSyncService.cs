using System.Data;
using Microsoft.EntityFrameworkCore;
using Npgsql;
using ShopManager.Data;
using ShopManager.Models;

namespace ShopManager.Services;

public enum CloudSyncState
{
    Synced,
    Syncing,
    Pending,
    Offline,
    Error
}

public class SyncResult
{
    public bool Success { get; set; }
    public string Message { get; set; } = string.Empty;
    public int PushedRecords { get; set; }
    public int PulledRecords { get; set; }
    public DateTime Timestamp { get; set; } = DateTime.Now;
}

public class NeonCloudSyncService : IAsyncDisposable
{
    private readonly IDbContextFactory<AppDbContext> _localFactory;
    private readonly IDbContextFactory<NeonDbContext> _neonFactory;
    private readonly IConfiguration _config;
    private readonly ILogger<NeonCloudSyncService> _logger;
    private readonly SemaphoreSlim _syncLock = new(1, 1);
    private Timer? _periodicTimer;

    public CloudSyncState State { get; private set; } = CloudSyncState.Pending;
    public DateTime? LastSyncTime { get; private set; }
    public string? LastError { get; private set; }
    public int PendingItemsCount { get; private set; }

    public event Action? OnStatusChanged;

    public NeonCloudSyncService(
        IDbContextFactory<AppDbContext> localFactory,
        IDbContextFactory<NeonDbContext> neonFactory,
        IConfiguration config,
        ILogger<NeonCloudSyncService> logger)
    {
        _localFactory = localFactory;
        _neonFactory = neonFactory;
        _config = config;
        _logger = logger;
    }

    public void StartPeriodicSync(int intervalSeconds = 60)
    {
        _periodicTimer?.Dispose();
        _periodicTimer = new Timer(async _ =>
        {
            try
            {
                await SyncAsync();
            }
            catch (Exception ex)
            {
                _logger.LogWarning(ex, "Background cloud periodic sync encountered an error.");
            }
        }, null, TimeSpan.FromSeconds(5), TimeSpan.FromSeconds(intervalSeconds));
    }

    public void QueueBackgroundSync()
    {
        _ = Task.Run(async () =>
        {
            try
            {
                await Task.Delay(300); // Brief debounce
                await SyncAsync();
            }
            catch (Exception ex)
            {
                _logger.LogWarning(ex, "Queued background cloud sync encountered an error.");
            }
        });
    }

    public async Task<SyncResult> SyncAsync()
    {
        if (!await _syncLock.WaitAsync(0))
        {
            return new SyncResult { Success = true, Message = "Sync already in progress." };
        }

        try
        {
            State = CloudSyncState.Syncing;
            NotifyChanged();

            // Step 1: Health check / Connectivity test to Neon PostgreSQL (max 5s timeout)
            var isOnline = await TestNeonConnectivityAsync();
            if (!isOnline)
            {
                State = CloudSyncState.Offline;
                LastError = "Neon Cloud unreachable (working offline with local cache).";
                NotifyChanged();
                return new SyncResult
                {
                    Success = false,
                    Message = "Neon Cloud unreachable. Local cache operational."
                };
            }

            int pushed = 0;
            int pulled = 0;

            await using var localDb = await _localFactory.CreateDbContextAsync();
            await using var neonDb = await _neonFactory.CreateDbContextAsync();

            // Step 2: Push new/updated local records to Neon Cloud
            pushed += await PushShopSettingsAsync(localDb, neonDb);
            pushed += await PushProductsAsync(localDb, neonDb);
            pushed += await PushCustomersAsync(localDb, neonDb);
            pushed += await PushVendorsAsync(localDb, neonDb);
            pushed += await PushInvoicesAsync(localDb, neonDb);
            pushed += await PushCustomerPaymentsAsync(localDb, neonDb);
            pushed += await PushPurchaseBillsAsync(localDb, neonDb);
            pushed += await PushVendorPaymentsAsync(localDb, neonDb);
            pushed += await PushSalesReturnsAsync(localDb, neonDb);
            pushed += await PushPurchaseReturnsAsync(localDb, neonDb);
            pushed += await PushStockAdjustmentsAsync(localDb, neonDb);
            pushed += await PushExpensesAsync(localDb, neonDb);

            // Step 3: Synchronize PostgreSQL identity sequences
            await SynchronizePostgreSqlSequencesAsync(neonDb);

            // Step 4: Pull any remote updates (from remote mobile/cloud users) into local SQLite
            pulled += await PullRemoteProductsAsync(localDb, neonDb);
            pulled += await PullRemoteCustomersAsync(localDb, neonDb);

            State = CloudSyncState.Synced;
            LastSyncTime = DateTime.Now;
            LastError = null;
            PendingItemsCount = 0;
            NotifyChanged();

            _logger.LogInformation("Neon Cloud Sync completed successfully. Pushed: {Pushed}, Pulled: {Pulled}", pushed, pulled);

            return new SyncResult
            {
                Success = true,
                Message = $"Cloud synced successfully ({pushed} pushed, {pulled} pulled).",
                PushedRecords = pushed,
                PulledRecords = pulled
            };
        }
        catch (Exception ex)
        {
            _logger.LogError(ex, "Error during Neon Cloud sync.");
            State = CloudSyncState.Error;
            LastError = ex.Message;
            NotifyChanged();

            return new SyncResult
            {
                Success = false,
                Message = $"Sync failed: {ex.Message}"
            };
        }
        finally
        {
            _syncLock.Release();
        }
    }

    private async Task<bool> TestNeonConnectivityAsync()
    {
        try
        {
            var neonConnStr = _config.GetConnectionString("NeonPostgres");
            if (string.IsNullOrWhiteSpace(neonConnStr)) return false;

            var builder = new NpgsqlConnectionStringBuilder(neonConnStr)
            {
                Timeout = 5,
                CommandTimeout = 5
            };

            await using var conn = new NpgsqlConnection(builder.ConnectionString);
            await conn.OpenAsync();
            await using var cmd = conn.CreateCommand();
            cmd.CommandText = "SELECT 1;";
            var res = await cmd.ExecuteScalarAsync();
            return Convert.ToInt32(res) == 1;
        }
        catch
        {
            return false;
        }
    }

    private void NotifyChanged()
    {
        try
        {
            OnStatusChanged?.Invoke();
        }
        catch { }
    }

    // --- PUSH IMPLEMENTATIONS ---

    private static async Task<int> PushShopSettingsAsync(AppDbContext local, NeonDbContext neon)
    {
        var localSettings = await local.ShopSettings.AsNoTracking().FirstOrDefaultAsync();
        if (localSettings == null) return 0;

        var remoteSettings = await neon.ShopSettings.FirstOrDefaultAsync(s => s.Id == localSettings.Id);
        if (remoteSettings == null)
        {
            neon.ShopSettings.Add(localSettings);
            await neon.SaveChangesAsync();
            return 1;
        }
        else if (localSettings.UpdatedAt > remoteSettings.UpdatedAt)
        {
            neon.Entry(remoteSettings).CurrentValues.SetValues(localSettings);
            await neon.SaveChangesAsync();
            return 1;
        }
        return 0;
    }

    private static async Task<int> PushProductsAsync(AppDbContext local, NeonDbContext neon)
    {
        var localProducts = await local.Products.AsNoTracking().ToListAsync();
        var remoteIds = await neon.Products.Select(p => p.Id).ToHashSetAsync();

        var newProds = localProducts.Where(p => !remoteIds.Contains(p.Id)).ToList();
        if (newProds.Count > 0)
        {
            await neon.Products.AddRangeAsync(newProds);
            await neon.SaveChangesAsync();
        }

        // Sync stock updates
        int updated = 0;
        var existingRemote = await neon.Products.Where(p => remoteIds.Contains(p.Id)).ToListAsync();
        var localMap = localProducts.ToDictionary(p => p.Id);
        foreach (var r in existingRemote)
        {
            if (localMap.TryGetValue(r.Id, out var loc) && (r.StockPieces != loc.StockPieces || r.DefaultPrice != loc.DefaultPrice))
            {
                r.StockPieces = loc.StockPieces;
                r.DefaultPrice = loc.DefaultPrice;
                r.LastPurchaseCost = loc.LastPurchaseCost;
                updated++;
            }
        }
        if (updated > 0)
        {
            await neon.SaveChangesAsync();
        }

        return newProds.Count + updated;
    }

    private static async Task<int> PushCustomersAsync(AppDbContext local, NeonDbContext neon)
    {
        var localCusts = await local.Customers.AsNoTracking().ToListAsync();
        var remoteIds = await neon.Customers.Select(c => c.Id).ToHashSetAsync();

        var newCusts = localCusts.Where(c => !remoteIds.Contains(c.Id)).ToList();
        if (newCusts.Count > 0)
        {
            await neon.Customers.AddRangeAsync(newCusts);
            await neon.SaveChangesAsync();
        }
        return newCusts.Count;
    }

    private static async Task<int> PushVendorsAsync(AppDbContext local, NeonDbContext neon)
    {
        var localVendors = await local.Vendors.AsNoTracking().ToListAsync();
        var remoteIds = await neon.Vendors.Select(v => v.Id).ToHashSetAsync();

        var newVendors = localVendors.Where(v => !remoteIds.Contains(v.Id)).ToList();
        if (newVendors.Count > 0)
        {
            await neon.Vendors.AddRangeAsync(newVendors);
            await neon.SaveChangesAsync();
        }
        return newVendors.Count;
    }

    private static async Task<int> PushInvoicesAsync(AppDbContext local, NeonDbContext neon)
    {
        var remoteInvIds = await neon.Invoices.Select(i => i.Id).ToHashSetAsync();
        var newInvoices = await local.Invoices
            .AsNoTracking()
            .Include(i => i.Items)
            .Where(i => !remoteInvIds.Contains(i.Id))
            .OrderBy(i => i.Id)
            .ToListAsync();

        if (newInvoices.Count == 0) return 0;

        foreach (var inv in newInvoices)
        {
            var invoiceItems = inv.Items.ToList();
            inv.Items = new List<InvoiceItem>();

            await neon.Invoices.AddAsync(inv);
            await neon.SaveChangesAsync();

            if (invoiceItems.Count > 0)
            {
                foreach (var item in invoiceItems)
                {
                    item.InvoiceId = inv.Id;
                }
                await neon.InvoiceItems.AddRangeAsync(invoiceItems);
                await neon.SaveChangesAsync();
            }
        }

        return newInvoices.Count;
    }

    private static async Task<int> PushCustomerPaymentsAsync(AppDbContext local, NeonDbContext neon)
    {
        var remoteIds = await neon.CustomerPayments.Select(p => p.Id).ToHashSetAsync();
        var newPayments = await local.CustomerPayments
            .AsNoTracking()
            .Where(p => !remoteIds.Contains(p.Id))
            .OrderBy(p => p.Id)
            .ToListAsync();

        if (newPayments.Count > 0)
        {
            await neon.CustomerPayments.AddRangeAsync(newPayments);
            await neon.SaveChangesAsync();
        }
        return newPayments.Count;
    }

    private static async Task<int> PushPurchaseBillsAsync(AppDbContext local, NeonDbContext neon)
    {
        var remoteIds = await neon.PurchaseBills.Select(b => b.Id).ToHashSetAsync();
        var newBills = await local.PurchaseBills
            .AsNoTracking()
            .Include(b => b.Items)
            .Where(b => !remoteIds.Contains(b.Id))
            .OrderBy(b => b.Id)
            .ToListAsync();

        if (newBills.Count == 0) return 0;

        foreach (var bill in newBills)
        {
            var billItems = bill.Items.ToList();
            bill.Items = new List<PurchaseBillItem>();

            await neon.PurchaseBills.AddAsync(bill);
            await neon.SaveChangesAsync();

            if (billItems.Count > 0)
            {
                foreach (var itm in billItems)
                {
                    itm.PurchaseBillId = bill.Id;
                }
                await neon.PurchaseBillItems.AddRangeAsync(billItems);
                await neon.SaveChangesAsync();
            }
        }

        return newBills.Count;
    }

    private static async Task<int> PushVendorPaymentsAsync(AppDbContext local, NeonDbContext neon)
    {
        var remoteIds = await neon.VendorPayments.Select(p => p.Id).ToHashSetAsync();
        var newPayments = await local.VendorPayments
            .AsNoTracking()
            .Where(p => !remoteIds.Contains(p.Id))
            .OrderBy(p => p.Id)
            .ToListAsync();

        if (newPayments.Count > 0)
        {
            await neon.VendorPayments.AddRangeAsync(newPayments);
            await neon.SaveChangesAsync();
        }
        return newPayments.Count;
    }

    private static async Task<int> PushSalesReturnsAsync(AppDbContext local, NeonDbContext neon)
    {
        var remoteIds = await neon.SalesReturns.Select(r => r.Id).ToHashSetAsync();
        var newReturns = await local.SalesReturns
            .AsNoTracking()
            .Include(r => r.Items)
            .Where(r => !remoteIds.Contains(r.Id))
            .OrderBy(r => r.Id)
            .ToListAsync();

        if (newReturns.Count == 0) return 0;

        foreach (var ret in newReturns)
        {
            var items = ret.Items.ToList();
            ret.Items = new List<SalesReturnItem>();

            await neon.SalesReturns.AddAsync(ret);
            await neon.SaveChangesAsync();

            if (items.Count > 0)
            {
                foreach (var itm in items)
                {
                    itm.SalesReturnId = ret.Id;
                }
                await neon.SalesReturnItems.AddRangeAsync(items);
                await neon.SaveChangesAsync();
            }
        }

        return newReturns.Count;
    }

    private static async Task<int> PushPurchaseReturnsAsync(AppDbContext local, NeonDbContext neon)
    {
        var remoteIds = await neon.PurchaseReturns.Select(r => r.Id).ToHashSetAsync();
        var newReturns = await local.PurchaseReturns
            .AsNoTracking()
            .Include(r => r.Items)
            .Where(r => !remoteIds.Contains(r.Id))
            .OrderBy(r => r.Id)
            .ToListAsync();

        if (newReturns.Count == 0) return 0;

        foreach (var ret in newReturns)
        {
            var items = ret.Items.ToList();
            ret.Items = new List<PurchaseReturnItem>();

            await neon.PurchaseReturns.AddAsync(ret);
            await neon.SaveChangesAsync();

            if (items.Count > 0)
            {
                foreach (var itm in items)
                {
                    itm.PurchaseReturnId = ret.Id;
                }
                await neon.PurchaseReturnItems.AddRangeAsync(items);
                await neon.SaveChangesAsync();
            }
        }

        return newReturns.Count;
    }

    private static async Task<int> PushStockAdjustmentsAsync(AppDbContext local, NeonDbContext neon)
    {
        var remoteIds = await neon.StockAdjustments.Select(s => s.Id).ToHashSetAsync();
        var newAdjustments = await local.StockAdjustments
            .AsNoTracking()
            .Where(s => !remoteIds.Contains(s.Id))
            .OrderBy(s => s.Id)
            .ToListAsync();

        if (newAdjustments.Count > 0)
        {
            await neon.StockAdjustments.AddRangeAsync(newAdjustments);
            await neon.SaveChangesAsync();
        }
        return newAdjustments.Count;
    }

    private static async Task<int> PushExpensesAsync(AppDbContext local, NeonDbContext neon)
    {
        var remoteIds = await neon.Expenses.Select(e => e.Id).ToHashSetAsync();
        var newExpenses = await local.Expenses
            .AsNoTracking()
            .Where(e => !remoteIds.Contains(e.Id))
            .OrderBy(e => e.Id)
            .ToListAsync();

        if (newExpenses.Count > 0)
        {
            await neon.Expenses.AddRangeAsync(newExpenses);
            await neon.SaveChangesAsync();
        }
        return newExpenses.Count;
    }

    // --- PULL IMPLEMENTATIONS ---

    private static async Task<int> PullRemoteProductsAsync(AppDbContext local, NeonDbContext neon)
    {
        var localIds = await local.Products.Select(p => p.Id).ToHashSetAsync();
        var remoteNew = await neon.Products.AsNoTracking().Where(p => !localIds.Contains(p.Id)).ToListAsync();

        if (remoteNew.Count > 0)
        {
            await local.Products.AddRangeAsync(remoteNew);
            await local.SaveChangesAsync();
        }
        return remoteNew.Count;
    }

    private static async Task<int> PullRemoteCustomersAsync(AppDbContext local, NeonDbContext neon)
    {
        var localIds = await local.Customers.Select(c => c.Id).ToHashSetAsync();
        var remoteNew = await neon.Customers.AsNoTracking().Where(c => !localIds.Contains(c.Id)).ToListAsync();

        if (remoteNew.Count > 0)
        {
            await local.Customers.AddRangeAsync(remoteNew);
            await local.SaveChangesAsync();
        }
        return remoteNew.Count;
    }

    private static async Task SynchronizePostgreSqlSequencesAsync(NeonDbContext neon)
    {
        var tables = new[]
        {
            "ShopSettings", "Products", "Customers", "Vendors",
            "Invoices", "InvoiceItems", "CustomerPayments",
            "PurchaseBills", "PurchaseBillItems", "VendorPayments",
            "SalesReturns", "SalesReturnItems", "PurchaseReturns", "PurchaseReturnItems",
            "Returns", "StockAdjustments", "Expenses"
        };

        var conn = (NpgsqlConnection)neon.Database.GetDbConnection();
        if (conn.State != ConnectionState.Open) await conn.OpenAsync();

        foreach (var tbl in tables)
        {
            try
            {
                await using var cmd = conn.CreateCommand();
                cmd.CommandText = $@"
                    DO $$
                    DECLARE
                        max_id integer;
                        seq_name text;
                    BEGIN
                        seq_name := pg_get_serial_sequence('""{tbl}""', 'Id');
                        IF seq_name IS NOT NULL THEN
                            EXECUTE 'SELECT COALESCE(MAX(""Id""), 0) FROM ""{tbl}""' INTO max_id;
                            IF max_id > 0 THEN
                                PERFORM setval(seq_name, max_id, true);
                            ELSE
                                PERFORM setval(seq_name, 1, false);
                            END IF;
                        END IF;
                    END $$;
                ";
                await cmd.ExecuteNonQueryAsync();
            }
            catch { }
        }
    }

    public async ValueTask DisposeAsync()
    {
        if (_periodicTimer != null)
        {
            await _periodicTimer.DisposeAsync();
        }
        _syncLock.Dispose();
    }
}

internal static class QueryableExtensions
{
    public static async Task<HashSet<T>> ToHashSetAsync<T>(this IQueryable<T> source, CancellationToken cancellationToken = default)
    {
        var list = await source.ToListAsync(cancellationToken);
        return list.ToHashSet();
    }
}

