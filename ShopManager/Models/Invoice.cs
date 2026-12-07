using System.ComponentModel.DataAnnotations.Schema;

namespace ShopManager.Models;

public class Invoice
{
    public int Id { get; set; }

    public int CustomerId { get; set; }
    public Customer? Customer { get; set; }

    public DateTime Date { get; set; } = DateTime.Now;

    public decimal Total { get; set; }

    // How much was collected at the moment of sale. 0 = full Credit,
    // >= Total = fully Paid, anything between = Partial.
    public decimal AmountPaid { get; set; }

    public ICollection<InvoiceItem> Items { get; set; } = new List<InvoiceItem>();

    [NotMapped]
    public PaymentStatus Status =>
        AmountPaid <= 0m ? PaymentStatus.Credit :
        AmountPaid >= Total ? PaymentStatus.Paid :
        PaymentStatus.Partial;

    [NotMapped]
    public decimal OutstandingAmount => Math.Max(0m, Total - AmountPaid);
}
