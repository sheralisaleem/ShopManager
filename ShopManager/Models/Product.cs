namespace ShopManager.Models;

public class Product
{
    public int Id { get; set; }
    public string Name { get; set; } = string.Empty;
    public string? Sku { get; set; }
    public string? Category { get; set; }

    // Carton-to-piece conversion factor for THIS product (e.g. 24 means 1 carton = 24 pieces)
    public int PiecesPerCarton { get; set; } = 1;

    public decimal DefaultPrice { get; set; }
    public decimal LastPurchaseCost { get; set; }

    // Stock is always tracked internally in the smallest base unit (pieces)
    public int StockPieces { get; set; }

    public int LowStockThreshold { get; set; }

    public ICollection<InvoiceItem> InvoiceItems { get; set; } = new List<InvoiceItem>();
    public ICollection<PurchaseBillItem> PurchaseBillItems { get; set; } = new List<PurchaseBillItem>();
    public ICollection<SalesReturnItem> SalesReturnItems { get; set; } = new List<SalesReturnItem>();
    public ICollection<PurchaseReturnItem> PurchaseReturnItems { get; set; } = new List<PurchaseReturnItem>();
    public ICollection<StockAdjustment> StockAdjustments { get; set; } = new List<StockAdjustment>();
}
