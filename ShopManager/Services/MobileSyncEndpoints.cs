using Microsoft.EntityFrameworkCore;
using ShopManager.Data;
using ShopManager.Models;

namespace ShopManager.Services;

public static class MobileSyncEndpoints
{
    public static void MapMobileSyncEndpoints(this WebApplication app)
    {
        // 1. Ping / Health check
        app.MapGet("/api/sync/ping", () => Results.Ok(new
        {
            status = "online",
            server = "Nadeem Traders Desktop Server",
            version = "1.0",
            timestamp = DateTime.UtcNow.ToString("o")
        }));

        // 2. Pull latest data to mobile
        app.MapGet("/api/sync/pull", async (AppDbContext db, ShopSettingsService settingsService) =>
        {
            var settings = await settingsService.GetSettingsAsync();

            var products = await db.Products
                .AsNoTracking()
                .OrderBy(p => p.Name)
                .Select(p => new MobileProductDto
                {
                    Id = p.Id,
                    Name = p.Name,
                    Sku = p.Sku,
                    Category = p.Category,
                    PiecesPerCarton = p.PiecesPerCarton,
                    DefaultPrice = p.DefaultPrice,
                    StockPieces = p.StockPieces
                })
                .ToListAsync();

            var rawCustomers = await db.Customers
                .AsNoTracking()
                .Include(c => c.Invoices)
                .Include(c => c.Payments)
                .Include(c => c.SalesReturns)
                .OrderBy(c => c.Name)
                .ToListAsync();

            var customers = rawCustomers.Select(c =>
            {
                var invDue = c.Invoices.Sum(i => i.Total - i.AmountPaid);
                var paid = c.Payments.Sum(p => p.Amount);
                var retCred = c.SalesReturns.Sum(r => r.CreditReductionAmount);
                var balance = c.StartingBalance + invDue - paid - retCred;

                return new MobileCustomerDto
                {
                    Id = c.Id,
                    Name = c.Name,
                    Phone = c.Phone,
                    Area = c.Area,
                    Address = c.Address,
                    StartingBalance = c.StartingBalance,
                    CurrentBalance = balance
                };
            }).ToList();

            return Results.Ok(new MobileSyncPullResponse
            {
                ServerTime = DateTime.UtcNow.ToString("o"),
                ShopSettings = new
                {
                    settings.ShopName,
                    settings.Tagline,
                    settings.Address,
                    settings.City,
                    settings.Phone1,
                    settings.Phone2,
                    settings.WhatsAppNumber,
                    settings.InvoiceFooterNote
                },
                Products = products,
                Customers = customers
            });
        });

        // 3. Push mobile transactions to server
        app.MapPost("/api/sync/push", async (AppDbContext db, MobileSyncPushRequest request) =>
        {
            var response = new MobileSyncPushResponse
            {
                Success = true,
                SyncedAt = DateTime.UtcNow.ToString("o")
            };

            await using var transaction = await db.Database.BeginTransactionAsync();
            try
            {
                // A. Insert New Products
                foreach (var p in request.NewProducts)
                {
                    var product = new Product
                    {
                        Name = p.Name.Trim(),
                        Category = string.IsNullOrWhiteSpace(p.Category) ? "General" : p.Category.Trim(),
                        Sku = string.IsNullOrWhiteSpace(p.Sku) ? null : p.Sku.Trim(),
                        PiecesPerCarton = Math.Max(1, p.PiecesPerCarton),
                        DefaultPrice = Math.Max(0m, p.DefaultPrice),
                        LastPurchaseCost = Math.Max(0m, p.LastPurchaseCost),
                        StockPieces = Math.Max(0, p.StockPieces),
                        LowStockThreshold = 10
                    };
                    db.Products.Add(product);
                    await db.SaveChangesAsync();

                    response.ProductMap[p.LocalId] = product.Id;
                }

                // B. Insert New Customers
                foreach (var c in request.NewCustomers)
                {
                    Customer? existing = null;
                    if (!string.IsNullOrWhiteSpace(c.Phone))
                    {
                        existing = await db.Customers.FirstOrDefaultAsync(x => x.Phone == c.Phone.Trim());
                    }

                    if (existing != null)
                    {
                        response.CustomerMap[c.LocalId] = existing.Id;
                    }
                    else
                    {
                        var customer = new Customer
                        {
                            Name = c.Name.Trim(),
                            Phone = string.IsNullOrWhiteSpace(c.Phone) ? null : c.Phone.Trim(),
                            Area = string.IsNullOrWhiteSpace(c.Area) ? null : c.Area.Trim(),
                            Address = string.IsNullOrWhiteSpace(c.Address) ? null : c.Address.Trim(),
                            StartingBalance = Math.Max(0m, c.StartingBalance)
                        };
                        db.Customers.Add(customer);
                        await db.SaveChangesAsync();

                        response.CustomerMap[c.LocalId] = customer.Id;
                    }
                }

                // C. Process Stock Adjustments (Restocks)
                foreach (var adj in request.StockAdjustments)
                {
                    var prodId = await ResolveProductIdAsync(db, response.ProductMap, adj.ServerProductId, adj.ProductId, adj.ProductName);
                    var prod = await db.Products.FindAsync(prodId);
                    if (prod != null)
                    {
                        var pieces = Math.Max(0, adj.QuantityPieces);
                        prod.StockPieces += pieces;

                        var record = new StockAdjustment
                        {
                            ProductId = prodId,
                            QuantityPieces = pieces,
                            Date = adj.Date == default ? DateTime.Now : adj.Date,
                            Reason = string.IsNullOrWhiteSpace(adj.Reason) ? "Mobile Restock" : adj.Reason,
                            Notes = adj.Notes
                        };
                        db.StockAdjustments.Add(record);
                        await db.SaveChangesAsync();

                        response.StockAdjustmentMap[adj.LocalId] = record.Id;
                    }
                }

                // D. Process Customer Payments
                foreach (var p in request.CustomerPayments)
                {
                    var custId = await ResolveCustomerIdAsync(db, response.CustomerMap, p.ServerCustomerId, p.CustomerId, p.CustomerPhone, p.CustomerName);

                    var payment = new CustomerPayment
                    {
                        CustomerId = custId,
                        Amount = Math.Max(0m, p.Amount),
                        Date = p.Date == default ? DateTime.Now : p.Date,
                        Note = string.IsNullOrWhiteSpace(p.Note) ? "Mobile Payment" : p.Note
                    };
                    db.CustomerPayments.Add(payment);
                    await db.SaveChangesAsync();

                    response.PaymentMap[p.LocalId] = payment.Id;
                }

                // E. Process Invoices and deduct stock
                foreach (var invDto in request.NewInvoices)
                {
                    var custId = await ResolveCustomerIdAsync(db, response.CustomerMap, invDto.ServerCustomerId, invDto.CustomerId, invDto.CustomerPhone, invDto.CustomerName);

                    var invoice = new Invoice
                    {
                        CustomerId = custId,
                        Date = invDto.Date == default ? DateTime.Now : invDto.Date,
                        Total = Math.Max(0m, invDto.Total),
                        AmountPaid = Math.Max(0m, invDto.AmountPaid)
                    };

                    foreach (var itemDto in invDto.Items)
                    {
                        var prodId = await ResolveProductIdAsync(db, response.ProductMap, itemDto.ServerProductId, itemDto.ProductId, itemDto.ProductName);

                        var soldPieces = Math.Max(0, itemDto.QuantityPieces);
                        invoice.Items.Add(new InvoiceItem
                        {
                            ProductId = prodId,
                            QuantityPieces = soldPieces,
                            UnitPrice = Math.Max(0m, itemDto.UnitPrice)
                        });

                        var prod = await db.Products.FindAsync(prodId);
                        if (prod != null)
                        {
                            prod.StockPieces = Math.Max(0, prod.StockPieces - soldPieces);
                        }
                    }

                    db.Invoices.Add(invoice);
                    await db.SaveChangesAsync();

                    response.InvoiceMap[invDto.LocalId] = invoice.Id;
                }

                await transaction.CommitAsync();
                return Results.Ok(response);
            }
            catch (Exception ex)
            {
                await transaction.RollbackAsync();
                return Results.Problem($"Sync push failed: {ex.Message}");
            }
        });
    }

    private static async Task<int> ResolveCustomerIdAsync(
        AppDbContext db,
        Dictionary<int, int> customerMap,
        int? serverCustId,
        int localCustId,
        string? phone,
        string? name)
    {
        // 1. In customerMap from this push batch?
        if (customerMap.TryGetValue(localCustId, out var mappedId) && mappedId > 0)
        {
            return mappedId;
        }

        // 2. Explicit serverCustId provided and exists in DB?
        if (serverCustId.HasValue && serverCustId.Value > 0)
        {
            if (await db.Customers.AnyAsync(c => c.Id == serverCustId.Value))
            {
                return serverCustId.Value;
            }
        }

        // 3. Match by phone if present
        if (!string.IsNullOrWhiteSpace(phone))
        {
            var cleanPhone = phone.Trim();
            var matchByPhone = await db.Customers.FirstOrDefaultAsync(c => c.Phone == cleanPhone);
            if (matchByPhone != null)
            {
                return matchByPhone.Id;
            }
        }

        // 4. Match by name if present
        if (!string.IsNullOrWhiteSpace(name))
        {
            var cleanName = name.Trim().ToLower();
            var matchByName = await db.Customers.FirstOrDefaultAsync(c => c.Name.ToLower() == cleanName);
            if (matchByName != null)
            {
                return matchByName.Id;
            }
        }

        // 5. Does localCustId directly match a server customer ID?
        if (await db.Customers.AnyAsync(c => c.Id == localCustId))
        {
            return localCustId;
        }

        // 6. Fallback: Create customer on server to preserve financial records and prevent FK failure
        var newCust = new Customer
        {
            Name = !string.IsNullOrWhiteSpace(name) ? name.Trim() : $"Customer #{localCustId}",
            Phone = !string.IsNullOrWhiteSpace(phone) ? phone.Trim() : null,
            StartingBalance = 0
        };
        db.Customers.Add(newCust);
        await db.SaveChangesAsync();
        customerMap[localCustId] = newCust.Id;
        return newCust.Id;
    }

    private static async Task<int> ResolveProductIdAsync(
        AppDbContext db,
        Dictionary<int, int> productMap,
        int? serverProdId,
        int localProdId,
        string? name)
    {
        // 1. In productMap from this push batch?
        if (productMap.TryGetValue(localProdId, out var mappedId) && mappedId > 0)
        {
            return mappedId;
        }

        // 2. Explicit serverProdId provided and exists in DB?
        if (serverProdId.HasValue && serverProdId.Value > 0)
        {
            if (await db.Products.AnyAsync(p => p.Id == serverProdId.Value))
            {
                return serverProdId.Value;
            }
        }

        // 3. Match by name if present
        if (!string.IsNullOrWhiteSpace(name))
        {
            var cleanName = name.Trim().ToLower();
            var matchByName = await db.Products.FirstOrDefaultAsync(p => p.Name.ToLower() == cleanName);
            if (matchByName != null)
            {
                return matchByName.Id;
            }
        }

        // 4. Does localProdId directly match a server product ID?
        if (await db.Products.AnyAsync(p => p.Id == localProdId))
        {
            return localProdId;
        }

        // 5. Fallback: Create product on server to preserve transaction integrity
        var newProd = new Product
        {
            Name = !string.IsNullOrWhiteSpace(name) ? name.Trim() : $"Product #{localProdId}",
            Category = "General",
            PiecesPerCarton = 1,
            DefaultPrice = 0,
            StockPieces = 0,
            LowStockThreshold = 10
        };
        db.Products.Add(newProd);
        await db.SaveChangesAsync();
        productMap[localProdId] = newProd.Id;
        return newProd.Id;
    }
}

public class MobileSyncPullResponse
{
    public string ServerTime { get; set; } = string.Empty;
    public object? ShopSettings { get; set; }
    public List<MobileProductDto> Products { get; set; } = new();
    public List<MobileCustomerDto> Customers { get; set; } = new();
}

public class MobileProductDto
{
    public int Id { get; set; }
    public string Name { get; set; } = string.Empty;
    public string? Sku { get; set; }
    public string? Category { get; set; }
    public int PiecesPerCarton { get; set; }
    public decimal DefaultPrice { get; set; }
    public int StockPieces { get; set; }
}

public class MobileCustomerDto
{
    public int Id { get; set; }
    public string Name { get; set; } = string.Empty;
    public string? Phone { get; set; }
    public string? Area { get; set; }
    public string? Address { get; set; }
    public decimal StartingBalance { get; set; }
    public decimal CurrentBalance { get; set; }
}

public class MobileSyncPushRequest
{
    public List<MobileNewProductDto> NewProducts { get; set; } = new();
    public List<MobileNewCustomerDto> NewCustomers { get; set; } = new();
    public List<MobileNewInvoiceDto> NewInvoices { get; set; } = new();
    public List<MobileStockAdjustmentDto> StockAdjustments { get; set; } = new();
    public List<MobileCustomerPaymentDto> CustomerPayments { get; set; } = new();
}

public class MobileNewProductDto
{
    public int LocalId { get; set; }
    public string Name { get; set; } = string.Empty;
    public string? Sku { get; set; }
    public string? Category { get; set; }
    public int PiecesPerCarton { get; set; } = 1;
    public decimal DefaultPrice { get; set; }
    public decimal LastPurchaseCost { get; set; }
    public int StockPieces { get; set; }
}

public class MobileNewCustomerDto
{
    public int LocalId { get; set; }
    public string Name { get; set; } = string.Empty;
    public string? Phone { get; set; }
    public string? Area { get; set; }
    public string? Address { get; set; }
    public decimal StartingBalance { get; set; }
}

public class MobileNewInvoiceDto
{
    public int LocalId { get; set; }
    public int CustomerId { get; set; }
    public int? ServerCustomerId { get; set; }
    public string? CustomerName { get; set; }
    public string? CustomerPhone { get; set; }
    public DateTime Date { get; set; }
    public decimal Total { get; set; }
    public decimal AmountPaid { get; set; }
    public List<MobileInvoiceItemDto> Items { get; set; } = new();
}

public class MobileInvoiceItemDto
{
    public int ProductId { get; set; }
    public int? ServerProductId { get; set; }
    public string? ProductName { get; set; }
    public int QuantityPieces { get; set; }
    public decimal UnitPrice { get; set; }
}

public class MobileStockAdjustmentDto
{
    public int LocalId { get; set; }
    public int ProductId { get; set; }
    public int? ServerProductId { get; set; }
    public string? ProductName { get; set; }
    public int QuantityPieces { get; set; }
    public DateTime Date { get; set; }
    public string Reason { get; set; } = "Restock";
    public string? Notes { get; set; }
}

public class MobileCustomerPaymentDto
{
    public int LocalId { get; set; }
    public int CustomerId { get; set; }
    public int? ServerCustomerId { get; set; }
    public string? CustomerName { get; set; }
    public string? CustomerPhone { get; set; }
    public decimal Amount { get; set; }
    public DateTime Date { get; set; }
    public string? Note { get; set; }
}

public class MobileSyncPushResponse
{
    public bool Success { get; set; }
    public string SyncedAt { get; set; } = string.Empty;
    public Dictionary<int, int> ProductMap { get; set; } = new();
    public Dictionary<int, int> CustomerMap { get; set; } = new();
    public Dictionary<int, int> InvoiceMap { get; set; } = new();
    public Dictionary<int, int> StockAdjustmentMap { get; set; } = new();
    public Dictionary<int, int> PaymentMap { get; set; } = new();
}
