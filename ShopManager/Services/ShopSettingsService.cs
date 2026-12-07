using Microsoft.EntityFrameworkCore;
using ShopManager.Data;
using ShopManager.Models;

namespace ShopManager.Services;

public class ShopSettingsService
{
    private readonly IDbContextFactory<AppDbContext> _dbFactory;
    private ShopSetting? _cachedSettings;

    public ShopSettingsService(IDbContextFactory<AppDbContext> dbFactory)
    {
        _dbFactory = dbFactory;
    }

    public async Task<ShopSetting> GetSettingsAsync(bool forceReload = false)
    {
        if (!forceReload && _cachedSettings != null)
        {
            return _cachedSettings;
        }

        using var db = await _dbFactory.CreateDbContextAsync();
        var setting = await db.ShopSettings.FirstOrDefaultAsync();
        if (setting == null)
        {
            setting = new ShopSetting();
            db.ShopSettings.Add(setting);
            await db.SaveChangesAsync();
        }
        else
        {
            bool changed = false;
            if (!string.IsNullOrEmpty(setting.InvoiceFooterNote) &&
                (setting.InvoiceFooterNote.Contains("Bika hua maal", StringComparison.OrdinalIgnoreCase) ||
                 setting.InvoiceFooterNote.Contains("tabdeel", StringComparison.OrdinalIgnoreCase)))
            {
                setting.InvoiceFooterNote = "Sold goods can be exchanged within 24 hours. Broken or opened cartons are non-refundable.";
                changed = true;
            }

            if (!string.IsNullOrEmpty(setting.CreditNotePolicy) &&
                (setting.CreditNotePolicy.Contains("Khata", StringComparison.OrdinalIgnoreCase) ||
                 setting.CreditNotePolicy.Contains("Udhaar", StringComparison.OrdinalIgnoreCase)))
            {
                setting.CreditNotePolicy = "Goods returned as per Nadeem Traders return policy (defective/damaged units verified within 24 hours of delivery). Amount credited to Customer Ledger account.";
                changed = true;
            }

            if (!string.IsNullOrEmpty(setting.CustomerStatementNote) &&
                (setting.CustomerStatementNote.Contains("Khata", StringComparison.OrdinalIgnoreCase) ||
                 setting.CustomerStatementNote.Contains("Udhaar", StringComparison.OrdinalIgnoreCase)))
            {
                setting.CustomerStatementNote = setting.CustomerStatementNote
                    .Replace("Khata", "Ledger", StringComparison.OrdinalIgnoreCase)
                    .Replace("Udhaar", "credit balance", StringComparison.OrdinalIgnoreCase);
                changed = true;
            }

            if (!string.IsNullOrEmpty(setting.EasyPaisaNumber))
            {
                setting.EasyPaisaNumber = null;
                changed = true;
            }

            if (changed)
            {
                setting.UpdatedAt = DateTime.Now;
                await db.SaveChangesAsync();
            }
        }

        _cachedSettings = setting;
        return _cachedSettings;
    }

    public async Task<ShopSetting> SaveSettingsAsync(ShopSetting updated)
    {
        updated.EasyPaisaNumber = null;
        using var db = await _dbFactory.CreateDbContextAsync();
        var existing = await db.ShopSettings.FirstOrDefaultAsync();
        if (existing == null)
        {
            db.ShopSettings.Add(updated);
        }
        else
        {
            db.Entry(existing).CurrentValues.SetValues(updated);
            existing.UpdatedAt = DateTime.Now;
        }

        await db.SaveChangesAsync();
        _cachedSettings = updated;
        return _cachedSettings;
    }
}
