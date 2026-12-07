using System.Globalization;

namespace ShopManager.Services;

internal readonly record struct ReportPeriod(DateTime From, DateTime Through)
{
    public static ReportPeriod ForPreset(string preset, DateTime today)
    {
        var monthStart = new DateTime(today.Year, today.Month, 1);
        var monday = today.AddDays(-((7 + (int)today.DayOfWeek - (int)DayOfWeek.Monday) % 7));
        return preset switch
        {
            "today" => new(today, today),
            "yesterday" => new(today.AddDays(-1), today.AddDays(-1)),
            "this_week" => new(monday, today),
            "this_year" => new(new DateTime(today.Year, 1, 1), today),
            "last_month" => new(monthStart.AddMonths(-1), monthStart.AddDays(-1)),
            "all_time" => new(DateTime.MinValue, today),
            _ => new(monthStart, today)
        };
    }

    public bool IsValid => From <= Through && Through < DateTime.MaxValue.Date;
    public string FromText => From.ToString("yyyy-MM-dd", CultureInfo.InvariantCulture);
    public string ThroughText => Through.ToString("yyyy-MM-dd", CultureInfo.InvariantCulture);
    public string ReportUrl(string tab) => $"/reports/{tab}?from={FromText}&to={ThroughText}";

    public static bool TryParseDate(string? value, out DateTime date) =>
        DateTime.TryParseExact(value, "yyyy-MM-dd", CultureInfo.InvariantCulture, DateTimeStyles.None, out date);
}
