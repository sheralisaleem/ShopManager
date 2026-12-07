namespace ShopManager.Models;

// Mirrors CustomerPayment — a lump-sum payment to a vendor, applied against
// their total outstanding payable balance.
public class VendorPayment
{
    public int Id { get; set; }

    public int VendorId { get; set; }
    public Vendor? Vendor { get; set; }

    public decimal Amount { get; set; }
    public DateTime Date { get; set; } = DateTime.Now;
    public string PaymentMethod { get; set; } = "Cash";
    public string? ReferenceNo { get; set; }
    public string? Note { get; set; }
}
