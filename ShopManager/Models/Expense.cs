namespace ShopManager.Models;

public class Expense
{
    public int Id { get; set; }

    public DateTime Date { get; set; } = DateTime.Now;

    // e.g. "Chai / Refreshments", "Staff", "Suzuki Carriage / Freight",
    // "Shop Rent & Utilities", "Packaging Tape & Stationery", "Vehicle Fuel / Maintenance",
    // "Repair & Maintenance", "Miscellaneous"
    public string Category { get; set; } = "Chai / Refreshments";

    public decimal Amount { get; set; }

    // Optional: Recipient name (e.g. "Rashid Suzuki", "Chai Wala", "Tariq Loader")
    public string? PaidTo { get; set; }

    // Optional: Specific reason/description
    public string? Notes { get; set; }

    public DateTime CreatedAt { get; set; } = DateTime.Now;
}
