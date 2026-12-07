namespace ShopManager.Models;

public class PurchaseBillItem
{
    public int Id { get; set; }

    public int PurchaseBillId { get; set; }
    public PurchaseBill? PurchaseBill { get; set; }

    public int ProductId { get; set; }
    public Product? Product { get; set; }

    // Quantity received, in base units (pieces) — carton/piece entry converts
    // to this before saving, same as InvoiceItem.
    public int QuantityPieces { get; set; }

    public decimal UnitCost { get; set; }
}
