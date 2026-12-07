namespace ShopManager.Models;

public class PurchaseReturn
{
    public int Id { get; set; }

    public int VendorId { get; set; }
    public Vendor? Vendor { get; set; }

    public int? PurchaseBillId { get; set; }
    public PurchaseBill? PurchaseBill { get; set; }

    public DateTime Date { get; set; } = DateTime.Now;

    public decimal TotalAmount { get; set; }

    // "DebitNote" (reduces payable debt owed to supplier) or "CashRefund" (cash received from supplier)
    public string RefundType { get; set; } = "DebitNote";

    public decimal DebitReductionAmount { get; set; }
    public decimal CashRefundAmount { get; set; }

    public string? ReferenceNo { get; set; } // Gate Pass / Bilty #
    public string? Reason { get; set; }
    public string? Notes { get; set; }

    public ICollection<PurchaseReturnItem> Items { get; set; } = new List<PurchaseReturnItem>();
}
