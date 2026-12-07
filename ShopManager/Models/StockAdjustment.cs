namespace ShopManager.Models;

public class StockAdjustment
{
    public int Id { get; set; }

    public int ProductId { get; set; }
    public Product? Product { get; set; }

    // Positive (+ found/surplus) or Negative (- damaged/spoiled/lost) in base units (pieces)
    public int QuantityPieces { get; set; }

    public DateTime Date { get; set; } = DateTime.Now;

    // Reason: e.g. "Damaged / Spoiled", "Physical Audit Discrepancy", "Factory Defect", "Sample / Promotion"
    public string Reason { get; set; } = "Damaged / Spoiled";

    public string? Notes { get; set; }
}
