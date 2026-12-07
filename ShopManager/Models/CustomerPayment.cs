namespace ShopManager.Models;

// A lump-sum ledger payment, applied against the customer's total outstanding
// balance rather than matched to one specific invoice.
public class CustomerPayment
{
    public int Id { get; set; }

    public int CustomerId { get; set; }
    public Customer? Customer { get; set; }

    public decimal Amount { get; set; }
    public DateTime Date { get; set; } = DateTime.Now;
    public string? Note { get; set; }
}
