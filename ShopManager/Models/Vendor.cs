namespace ShopManager.Models;

public class Vendor
{
    public int Id { get; set; }
    public string Name { get; set; } = string.Empty;
    public string? Phone { get; set; }
    public string? Address { get; set; }

    public decimal StartingBalance { get; set; } = 0m;

    public ICollection<PurchaseBill> PurchaseBills { get; set; } = new List<PurchaseBill>();
    public ICollection<VendorPayment> Payments { get; set; } = new List<VendorPayment>();
    public ICollection<PurchaseReturn> PurchaseReturns { get; set; } = new List<PurchaseReturn>();

    // Same as Customer — payable balance is derived, not stored.
}
