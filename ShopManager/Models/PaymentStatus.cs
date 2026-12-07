namespace ShopManager.Models;

// Computed status for both Invoice and PurchaseBill — never stored directly,
// always derived from AmountPaid vs Total.
public enum PaymentStatus
{
    Credit,
    Partial,
    Paid
}
