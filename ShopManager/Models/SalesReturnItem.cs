namespace ShopManager.Models;

public class SalesReturnItem
{
    public int Id { get; set; }

    public int SalesReturnId { get; set; }
    public SalesReturn? SalesReturn { get; set; }

    public int ProductId { get; set; }
    public Product? Product { get; set; }

    // Quantity returned in base units (pieces)
    public int QuantityPieces { get; set; }

    // Price credited per piece
    public decimal UnitPrice { get; set; }

    // Subtotal = QuantityPieces * UnitPrice
    public decimal Subtotal => QuantityPieces * UnitPrice;

    // Condition: "Good / Resellable" or "Damaged / Defective"
    public string Condition { get; set; } = "Good / Resellable";

    // True if added back to active inventory (Product.StockPieces)
    public bool IsRestocked { get; set; } = true;
}
