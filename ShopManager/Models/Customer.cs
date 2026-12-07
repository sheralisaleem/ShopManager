namespace ShopManager.Models;

public class Customer
{
    public int Id { get; set; }
    public string Name { get; set; } = string.Empty;
    public string? Phone { get; set; }
    public string? Area { get; set; }
    public string? Address { get; set; }
    public decimal StartingBalance { get; set; } = 0m;

    public ICollection<Invoice> Invoices { get; set; } = new List<Invoice>();
    public ICollection<CustomerPayment> Payments { get; set; } = new List<CustomerPayment>();
    public ICollection<SalesReturn> SalesReturns { get; set; } = new List<SalesReturn>();

    // NOTE: no stored Balance field on purpose. The running customer ledger balance is
    // derived at query time from (Invoices' unpaid portions) minus (Payments) —
    // this avoids the ledger ever drifting out of sync with the actual records.
}
