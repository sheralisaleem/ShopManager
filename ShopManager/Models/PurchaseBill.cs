using System.ComponentModel.DataAnnotations.Schema;

namespace ShopManager.Models;

public class PurchaseBill
{
    public int Id { get; set; }

    public int VendorId { get; set; }
    public Vendor? Vendor { get; set; }

    public DateTime Date { get; set; } = DateTime.Now;
    public string? ReferenceNo { get; set; }
    public string? Notes { get; set; }

    public decimal Total { get; set; }

    // Mirrors Invoice.AmountPaid — how much you paid the vendor at the time
    // the bill was recorded.
    public decimal AmountPaid { get; set; }

    public ICollection<PurchaseBillItem> Items { get; set; } = new List<PurchaseBillItem>();

    [NotMapped]
    public PaymentStatus Status =>
        AmountPaid <= 0m ? PaymentStatus.Credit :
        AmountPaid >= Total ? PaymentStatus.Paid :
        PaymentStatus.Partial;

    [NotMapped]
    public decimal OutstandingAmount => Math.Max(0m, Total - AmountPaid);
}
