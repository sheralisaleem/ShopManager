namespace ShopManager.Models;

public class PurchaseReturnItem
{
    public int Id { get; set; }

    public int PurchaseReturnId { get; set; }
    public PurchaseReturn? PurchaseReturn { get; set; }

    public int ProductId { get; set; }
    public Product? Product { get; set; }

    // Quantity returned in base units (pieces)
    public int QuantityPieces { get; set; }

    // Cost per piece
    public decimal UnitCost { get; set; }

    public decimal Subtotal => QuantityPieces * UnitCost;

    public string? Reason { get; set; }
}
