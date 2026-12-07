namespace ShopManager.Models;

public class Return
{
    public int Id { get; set; }

    public int InvoiceItemId { get; set; }
    public InvoiceItem? InvoiceItem { get; set; }

    public int QuantityPieces { get; set; }
    public DateTime Date { get; set; } = DateTime.Now;

    // The refund is split by how much of the returned item was actually paid:
    // CashRefundAmount covers the paid portion, CreditReductionAmount reduces
    // the customer's outstanding balance for the unpaid/credit portion.
    public decimal CashRefundAmount { get; set; }
    public decimal CreditReductionAmount { get; set; }
}
