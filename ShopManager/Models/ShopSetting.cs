namespace ShopManager.Models;

public class ShopSetting
{
    public int Id { get; set; } = 1;

    // 1. Business Branding & Physical Location
    public string ShopName { get; set; } = "Nadeem Traders";
    public string Tagline { get; set; } = "Tissue Wholesale & Retail Distribution";
    public string Address { get; set; } = "Hajvery Market Islam Road Pakki Thatti Samanabad, Lahore";
    public string City { get; set; } = "Lahore";
    public string Phone1 { get; set; } = "0324-4166322";
    public string Phone2 { get; set; } = "0319-8794064";
    public string WhatsAppNumber { get; set; } = "0324-4166322";
    public string? Email { get; set; }
    public string? TaxNumber { get; set; } // NTN / STRN

    // 2. Bank & Digital Payment Accounts (For Invoices & Thermal Slips)
    public string? BankName { get; set; } = "Bank AL Habib";
    public string? AccountTitle { get; set; } = "Nadeem Traders";
    public string? AccountNumber { get; set; }
    public string? Iban { get; set; }
    public string? EasyPaisaNumber { get; set; }
    public string? JazzCashNumber { get; set; } = "0319-8794064";
    public bool ShowBankDetailsOnInvoice { get; set; } = true;

    // 3. Invoice & Ledger Policies / Notes
    public string InvoiceFooterNote { get; set; } = "Sold goods can be exchanged within 24 hours. Broken or opened cartons are non-refundable.";
    public string CustomerStatementNote { get; set; } = "Thank you for doing business with Nadeem Traders! Please clear outstanding balances within agreed credit terms.";
    public string CreditNotePolicy { get; set; } = "Goods returned as per Nadeem Traders return policy (defective/damaged units verified within 24 hours of delivery). Amount credited to Customer Ledger account.";

    // 4. Hardware & Thermal Printer Preferences
    public string ThermalPaperWidth { get; set; } = "80mm"; // "80mm" or "58mm"
    public bool ShowLogoOnPrint { get; set; } = true;

    public DateTime UpdatedAt { get; set; } = DateTime.Now;
}
