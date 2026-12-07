using Microsoft.EntityFrameworkCore;
using ShopManager.Models;

namespace ShopManager.Data;

public static class DbInitializer
{
    public static async Task SeedAsync(AppDbContext db)
    {
        if (db.Database.IsSqlite())
        {
            await db.Database.EnsureCreatedAsync();
        }
        else
        {
            await db.Database.MigrateAsync();
        }

        if (!await db.Products.AnyAsync())
        {
            var products = new List<Product>
            {
                new()
                {
                    Name = "Lilly Popup 150 Ply",
                    Sku = "LP-150",
                    Category = "Pop-Up Tissues",
                    PiecesPerCarton = 48,
                    DefaultPrice = 165.00m,
                    LastPurchaseCost = 135.00m,
                    StockPieces = 144, // 3 cartons (48 * 3)
                    LowStockThreshold = 48
                },
                new()
                {
                    Name = "Triple Horse Pink Roll",
                    Sku = "TH-PR",
                    Category = "Toilet Rolls",
                    PiecesPerCarton = 72,
                    DefaultPrice = 90.00m,
                    LastPurchaseCost = 70.00m,
                    StockPieces = 216, // 3 cartons (72 * 3)
                    LowStockThreshold = 72
                },
                new()
                {
                    Name = "White Rose Party White",
                    Sku = "WR-PW",
                    Category = "Party Napkins",
                    PiecesPerCarton = 36,
                    DefaultPrice = 120.00m,
                    LastPurchaseCost = 95.00m,
                    StockPieces = 72, // 2 cartons (36 * 2)
                    LowStockThreshold = 36
                },
                new()
                {
                    Name = "White Rose Party Pink",
                    Sku = "WR-PP",
                    Category = "Party Napkins",
                    PiecesPerCarton = 36,
                    DefaultPrice = 125.00m,
                    LastPurchaseCost = 98.00m,
                    StockPieces = 50, // 1 carton + 14 loose pieces
                    LowStockThreshold = 36
                }
            };

            await db.Products.AddRangeAsync(products);
        }

        if (!await db.Customers.AnyAsync())
        {
            var customers = new List<Customer>
            {
                new()
                {
                    Name = "Al-Madina Cash & Carry",
                    Phone = "0321-4567890",
                    Area = "Main Bazaar",
                    Address = "Shop # 12, Main Bazaar, Lahore"
                },
                new()
                {
                    Name = "Bismillah General Store",
                    Phone = "0301-9876543",
                    Area = "Anarkali",
                    Address = "Shop # 45, Bano Bazaar, Anarkali, Lahore"
                },
                new()
                {
                    Name = "Kashmir Super Store",
                    Phone = "0333-5551234",
                    Area = "DHA Phase 5",
                    Address = "Commercial Area, DHA Phase 5, Lahore"
                }
            };

            await db.Customers.AddRangeAsync(customers);
        }
        else
        {
            // Backfill area for already seeded customers if missing
            var customersWithoutArea = await db.Customers.Where(c => c.Area == null).ToListAsync();
            foreach (var c in customersWithoutArea)
            {
                if (c.Name.Contains("Al-Madina")) c.Area = "Main Bazaar";
                else if (c.Name.Contains("Bismillah")) c.Area = "Anarkali";
                else if (c.Name.Contains("Kashmir")) c.Area = "DHA Phase 5";
                else c.Area = "General Market";
            }
        }

        if (!await db.Vendors.AnyAsync())
        {
            var vendors = new List<Vendor>
            {
                new()
                {
                    Name = "Universal Paper Factory",
                    Phone = "042-35800000",
                    Address = "Sundar Industrial Estate, Lahore"
                },
                new()
                {
                    Name = "Packages Ltd Distributor",
                    Phone = "042-35811111",
                    Address = "Walton Road, Lahore"
                }
            };

            await db.Vendors.AddRangeAsync(vendors);
        }
        else
        {
            var existingMillVendors = await db.Vendors.Where(v => v.Name.Contains("Mills") || v.Name.Contains("Mill")).ToListAsync();
            foreach (var v in existingMillVendors)
            {
                v.Name = v.Name.Replace("Mills", "Factory").Replace("Mill", "Factory");
            }
        }

        await db.SaveChangesAsync();

        if (!await db.Invoices.AnyAsync())
        {
            var customer = await db.Customers.FirstOrDefaultAsync(c => c.Name.Contains("Al-Madina"));
            var product1 = await db.Products.FirstOrDefaultAsync(p => p.Sku == "LP-150");
            var product2 = await db.Products.FirstOrDefaultAsync(p => p.Sku == "TH-PR");

            if (customer != null && product1 != null && product2 != null)
            {
                // 1 carton Lilly Popup (48 pcs) @ 165 = 7,920
                // 24 rolls Triple Horse @ 90 = 2,160
                // Total = 10,080. Paid = 5,000. Balance = 5,080 (Partial)
                var sampleInvoice = new Invoice
                {
                    CustomerId = customer.Id,
                    Date = DateTime.Now.AddHours(-3),
                    Total = (48 * 165.00m) + (24 * 90.00m),
                    AmountPaid = 5000.00m,
                    Items = new List<InvoiceItem>
                    {
                        new()
                        {
                            ProductId = product1.Id,
                            QuantityPieces = 48,
                            UnitPrice = 165.00m
                        },
                        new()
                        {
                            ProductId = product2.Id,
                            QuantityPieces = 24,
                            UnitPrice = 90.00m
                        }
                    }
                };

                // Adjust stock
                product1.StockPieces -= 48;
                product2.StockPieces -= 24;

                await db.Invoices.AddAsync(sampleInvoice);
                await db.SaveChangesAsync();
            }
        }

        if (!await db.ShopSettings.AnyAsync())
        {
            await db.ShopSettings.AddAsync(new ShopSetting());
            await db.SaveChangesAsync();
        }

        if (!await db.Expenses.AnyAsync())
        {
            var seedExpenses = new List<Expense>
            {
                new()
                {
                    Date = DateTime.Today.AddHours(9),
                    Category = "Chai / Refreshments",
                    Amount = 350m,
                    PaidTo = "Chai Wala",
                    Notes = "Morning tea and bakery rusk for shop team & visitors"
                },
                new()
                {
                    Date = DateTime.Today.AddHours(11).AddMinutes(30),
                    Category = "Suzuki Carriage / Freight",
                    Amount = 1500m,
                    PaidTo = "Rashid Suzuki",
                    Notes = "Carton loading & delivery to Anarkali wholesale market"
                },
                new()
                {
                    Date = DateTime.Today.AddDays(-1).AddHours(14),
                    Category = "Packaging Tape & Stationery",
                    Amount = 850m,
                    PaidTo = "Iqbal Stationery",
                    Notes = "4 rolls brown tape & invoice marker pens"
                },
                new()
                {
                    Date = DateTime.Today.AddDays(-2).AddHours(18),
                    Category = "Staff",
                    Amount = 2400m,
                    PaidTo = "Tariq & Asif (Loading Helpers)",
                    Notes = "Daily unloading rozina for 2 helpers"
                }
            };

            await db.Expenses.AddRangeAsync(seedExpenses);
            await db.SaveChangesAsync();
        }
    }
}
