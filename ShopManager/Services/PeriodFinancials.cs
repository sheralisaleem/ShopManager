using Microsoft.EntityFrameworkCore;
using ShopManager.Data;
using ShopManager.Models;

namespace ShopManager.Services;

internal sealed class PeriodFinancials
{
    public IReadOnlyList<Invoice> Invoices { get; private init; } = [];
    public IReadOnlyList<Expense> Expenses { get; private init; } = [];
    public IReadOnlyList<ProductSales> Products { get; private init; } = [];
    public decimal GrossSales { get; private init; }
    public decimal SalesReturns { get; private init; }
    public decimal PaidAtBilling { get; private init; }
    public decimal CustomerPayments { get; private init; }
    public decimal PaidOnPurchase { get; private init; }
    public decimal VendorPayments { get; private init; }
    public decimal CustomerRefunds { get; private init; }
    public decimal SupplierRefunds { get; private init; }

    public decimal NetSales => GrossSales - SalesReturns;
    public decimal EstimatedCostOfSales => Products.Sum(product => product.CostOfSales);
    public decimal GrossProfit => NetSales - EstimatedCostOfSales;
    public decimal OperatingExpenses => Expenses.Sum(expense => expense.Amount);
    public decimal OperatingProfit => GrossProfit - OperatingExpenses;
    public decimal? OperatingMargin => NetSales > 0 ? OperatingProfit / NetSales : null;
    public decimal MoneyIn => PaidAtBilling + CustomerPayments + SupplierRefunds;
    public decimal MoneyOut => PaidOnPurchase + VendorPayments + OperatingExpenses + CustomerRefunds;
    public decimal NetCashMovement => MoneyIn - MoneyOut;

    public static async Task<PeriodFinancials> LoadAsync(AppDbContext db, ReportPeriod period)
    {
        var from = period.From;
        var through = period.Through.AddDays(1);
        var invoices = await db.Invoices.AsNoTracking()
            .Include(invoice => invoice.Customer)
            .Include(invoice => invoice.Items).ThenInclude(item => item.Product)
            .Where(invoice => invoice.Date >= from && invoice.Date < through)
            .OrderByDescending(invoice => invoice.Date).ToListAsync();
        var returns = await db.SalesReturns.AsNoTracking()
            .Include(saleReturn => saleReturn.Items).ThenInclude(item => item.Product)
            .Where(saleReturn => saleReturn.Date >= from && saleReturn.Date < through).ToListAsync();
        var expenses = await db.Expenses.AsNoTracking()
            .Where(expense => expense.Date >= from && expense.Date < through)
            .OrderByDescending(expense => expense.Date).ToListAsync();

        var productSales = invoices.SelectMany(invoice => invoice.Items)
            .Select(item => new ProductMovement(item.Product!, item.QuantityPieces, item.QuantityPieces,
                item.UnitPrice * item.QuantityPieces))
            .Concat(returns.SelectMany(saleReturn => saleReturn.Items)
                .Select(item => new ProductMovement(item.Product!, -item.QuantityPieces,
                    item.IsRestocked ? -item.QuantityPieces : 0, -item.UnitPrice * item.QuantityPieces)))
            .Where(item => item.Product != null)
            .GroupBy(item => item.Product.Id)
            .Select(group =>
            {
                var product = group.First().Product;
                // Invoice lines do not record the sale-time cost.
                var unitCost = product.LastPurchaseCost > 0 ? product.LastPurchaseCost : product.DefaultPrice * 0.8m;
                return new ProductSales(product, group.Sum(item => item.SoldPieces), group.Sum(item => item.Revenue),
                    group.Sum(item => item.CostedPieces) * unitCost);
            })
            .OrderBy(item => item.Product.Name)
            .ToList();

        return new PeriodFinancials
        {
            Invoices = invoices,
            Expenses = expenses,
            Products = productSales,
            GrossSales = invoices.Sum(invoice => invoice.Total),
            SalesReturns = returns.Sum(saleReturn => saleReturn.TotalAmount),
            PaidAtBilling = invoices.Sum(invoice => invoice.AmountPaid),
            CustomerPayments = (await db.CustomerPayments.AsNoTracking()
                .Where(payment => payment.Date >= from && payment.Date < through).Select(payment => payment.Amount).ToListAsync()).Sum(),
            PaidOnPurchase = (await db.PurchaseBills.AsNoTracking()
                .Where(bill => bill.Date >= from && bill.Date < through).Select(bill => bill.AmountPaid).ToListAsync()).Sum(),
            VendorPayments = (await db.VendorPayments.AsNoTracking()
                .Where(payment => payment.Date >= from && payment.Date < through).Select(payment => payment.Amount).ToListAsync()).Sum(),
            CustomerRefunds = returns.Sum(saleReturn => saleReturn.CashRefundAmount),
            SupplierRefunds = (await db.PurchaseReturns.AsNoTracking()
                .Where(purchaseReturn => purchaseReturn.Date >= from && purchaseReturn.Date < through)
                .Select(purchaseReturn => purchaseReturn.CashRefundAmount).ToListAsync()).Sum()
        };
    }

    internal sealed record ProductSales(Product Product, int NetPieces, decimal Revenue, decimal CostOfSales);
    private sealed record ProductMovement(Product Product, int SoldPieces, int CostedPieces, decimal Revenue);
}
