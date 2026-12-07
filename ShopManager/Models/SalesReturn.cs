namespace ShopManager.Models;

public class SalesReturn
{
    public int Id { get; set; }

    public int CustomerId { get; set; }
    public Customer? Customer { get; set; }

    public int? InvoiceId { get; set; }
    public Invoice? Invoice { get; set; }

    public DateTime Date { get; set; } = DateTime.Now;

    public decimal TotalAmount { get; set; }

    // "CreditNote" (reduces customer ledger balance) or "CashRefund" (paid back in cash)
    public string RefundType { get; set; } = "CreditNote";

    public decimal CreditReductionAmount { get; set; }
    public decimal CashRefundAmount { get; set; }

    public string? Reason { get; set; }
    public string? Notes { get; set; }

    public ICollection<SalesReturnItem> Items { get; set; } = new List<SalesReturnItem>();
}
