namespace ShopManager.Models;

public class InvoiceItem
{
    public int Id { get; set; }

    public int InvoiceId { get; set; }
    public Invoice? Invoice { get; set; }

    public int ProductId { get; set; }
    public Product? Product { get; set; }

    // Quantity sold, always in base units (pieces) — carton/piece entry on the
    // POS screen converts to this before saving.
    public int QuantityPieces { get; set; }

    // Price actually charged per piece for THIS sale (dynamic pricing —
    // can differ from Product.DefaultPrice).
    public decimal UnitPrice { get; set; }

    public ICollection<Return> Returns { get; set; } = new List<Return>();
}
