using Microsoft.EntityFrameworkCore;
using ShopManager.Components;
using ShopManager.Data;
using ShopManager.Services;

// Enable Npgsql legacy timestamp behavior so local/unspecified DateTime.Now works seamlessly
AppContext.SetSwitch("Npgsql.EnableLegacyTimestampBehavior", true);

var builder = WebApplication.CreateBuilder(args);

// Check if user requested database migration from SQLite to Cloud PostgreSQL
if (args.Contains("--migrate-from-sqlite"))
{
    var pgConn = builder.Configuration.GetConnectionString("Default")!;
    var sqlitePath = Path.Combine(builder.Environment.ContentRootPath, "shopmanager.db");
    var customPath = args.FirstOrDefault(a => a != "--migrate-from-sqlite" && a.EndsWith(".db"));
    if (!string.IsNullOrEmpty(customPath) && File.Exists(customPath))
    {
        sqlitePath = customPath;
    }
    await SqliteToPostgresMigrator.RunAsync(sqlitePath, pgConn);
    return;
}

// Bind to all network interfaces so mobile devices on the same Wi-Fi can sync
builder.WebHost.UseUrls("http://0.0.0.0:5000");

builder.Services.AddRazorComponents()
    .AddInteractiveServerComponents();

builder.Services.AddDbContextFactory<AppDbContext>(options =>
    options.UseSqlite(builder.Configuration.GetConnectionString("LocalSqlite") ?? "Data Source=shopmanager.db"));
builder.Services.AddDbContext<AppDbContext>(options =>
    options.UseSqlite(builder.Configuration.GetConnectionString("LocalSqlite") ?? "Data Source=shopmanager.db"));

builder.Services.AddDbContextFactory<NeonDbContext>(options =>
    options.UseNpgsql(builder.Configuration.GetConnectionString("NeonPostgres")));
builder.Services.AddDbContext<NeonDbContext>(options =>
    options.UseNpgsql(builder.Configuration.GetConnectionString("NeonPostgres")));

builder.Services.AddScoped<ShopSettingsService>();
builder.Services.AddSingleton<DatabaseBackupService>();
builder.Services.AddSingleton<NeonCloudSyncService>();

builder.Services.AddCors(options =>
{
    options.AddDefaultPolicy(policy =>
    {
        policy.AllowAnyOrigin()
              .AllowAnyMethod()
              .AllowAnyHeader();
    });
});

var app = builder.Build();

app.UseCors();

if (!app.Environment.IsDevelopment())
{
    app.UseExceptionHandler("/Error");
}

app.UseStaticFiles();
app.UseAntiforgery();

app.MapRazorComponents<App>()
    .AddInteractiveServerRenderMode();

// Mobile Offline Sync Endpoints
app.MapMobileSyncEndpoints();

// Backup & Disaster Recovery Endpoints
app.MapGet("/api/backup/download/{fileName}", (string fileName, DatabaseBackupService backupService) =>
{
    var sanitizedName = Path.GetFileName(fileName);
    var filePath = Path.Combine(backupService.BackupDirectory, sanitizedName);
    if (!File.Exists(filePath))
    {
        return Results.NotFound($"Backup file '{sanitizedName}' not found.");
    }
    var contentType = sanitizedName.EndsWith(".gz", StringComparison.OrdinalIgnoreCase)
        ? "application/gzip"
        : sanitizedName.EndsWith(".db", StringComparison.OrdinalIgnoreCase)
            ? "application/x-sqlite3"
            : sanitizedName.EndsWith(".json", StringComparison.OrdinalIgnoreCase)
                ? "application/json"
                : "application/octet-stream";
    return Results.File(filePath, contentType, sanitizedName);
});

app.MapGet("/api/backup/instant-download", async (DatabaseBackupService backupService) =>
{
    var result = await backupService.CreateBackupAsync("ShopManager_InstantSafety", "Manual");
    if (!result.Success || result.Backup == null || !File.Exists(result.Backup.FilePath))
    {
        return Results.Problem("Failed to generate live database snapshot.");
    }
    var contentType = result.Backup.FileName.EndsWith(".gz", StringComparison.OrdinalIgnoreCase)
        ? "application/gzip"
        : "application/json";
    return Results.File(result.Backup.FilePath, contentType, result.Backup.FileName);
});

// Neon Cloud PostgreSQL Sync Endpoints
app.MapPost("/api/sync/cloud-sync", async (NeonCloudSyncService syncService) =>
{
    var result = await syncService.SyncAsync();
    return Results.Ok(result);
});

app.MapGet("/api/sync/cloud-status", (NeonCloudSyncService syncService) =>
{
    return Results.Ok(new
    {
        state = syncService.State.ToString(),
        lastSyncTime = syncService.LastSyncTime?.ToString("o"),
        lastError = syncService.LastError,
        pendingItems = syncService.PendingItemsCount
    });
});

using (var scope = app.Services.CreateScope())
{
    var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
    await DbInitializer.SeedAsync(db);

    var backupService = scope.ServiceProvider.GetRequiredService<DatabaseBackupService>();
    await backupService.EnsureDailyBackupAsync();

    var syncService = scope.ServiceProvider.GetRequiredService<NeonCloudSyncService>();
    syncService.StartPeriodicSync(60);
    syncService.QueueBackgroundSync();
}

app.Run();
