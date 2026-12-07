using System.Data;
using Microsoft.Data.Sqlite;
using Npgsql;
using NpgsqlTypes;

namespace ShopManager.Data;

public static class SqliteToPostgresMigrator
{
    public static async Task RunAsync(string sqliteDbPath, string postgresConnectionString)
    {
        Console.WriteLine("================================================================");
        Console.WriteLine("  NADEEM TRADERS: SQLite -> PostgreSQL Cloud Data Migration");
        Console.WriteLine("================================================================");
        Console.WriteLine($"[1/5] Source SQLite DB: {sqliteDbPath}");
        Console.WriteLine($"[1/5] Destination: Neon PostgreSQL Cloud");

        if (!File.Exists(sqliteDbPath))
        {
            throw new FileNotFoundException($"SQLite database not found at: {sqliteDbPath}");
        }

        using var sqliteConn = new SqliteConnection($"Data Source={sqliteDbPath}");
        await sqliteConn.OpenAsync();

        await using var pgConn = new NpgsqlConnection(postgresConnectionString);
        await pgConn.OpenAsync();

        Console.WriteLine("\n[2/5] Inspecting source SQLite database tables & records...");
        var tables = new[]
        {
            "ShopSettings",
            "Products",
            "Customers",
            "Vendors",
            "Invoices",
            "InvoiceItems",
            "CustomerPayments",
            "PurchaseBills",
            "PurchaseBillItems",
            "VendorPayments",
            "SalesReturns",
            "SalesReturnItems",
            "PurchaseReturns",
            "PurchaseReturnItems",
            "Returns",
            "StockAdjustments",
            "Expenses"
        };

        var counts = new Dictionary<string, int>();
        foreach (var tbl in tables)
        {
            counts[tbl] = await GetSqliteCountAsync(sqliteConn, tbl);
            Console.WriteLine($"  * SQLite table '{tbl}': {counts[tbl]} records");
        }

        Console.WriteLine("\n[3/5] Migrating records in relational foreign key order into Neon PostgreSQL...");

        await using var tx = await pgConn.BeginTransactionAsync();
        try
        {
            // 1. ShopSettings
            await MigrateShopSettingsAsync(sqliteConn, pgConn, tx);

            // 2. Products
            await MigrateProductsAsync(sqliteConn, pgConn, tx);

            // 3. Customers
            await MigrateCustomersAsync(sqliteConn, pgConn, tx);

            // 4. Vendors
            await MigrateVendorsAsync(sqliteConn, pgConn, tx);

            // 5. Invoices
            await MigrateInvoicesAsync(sqliteConn, pgConn, tx);

            // 6. InvoiceItems
            await MigrateInvoiceItemsAsync(sqliteConn, pgConn, tx);

            // 7. CustomerPayments
            await MigrateCustomerPaymentsAsync(sqliteConn, pgConn, tx);

            // 8. PurchaseBills
            await MigratePurchaseBillsAsync(sqliteConn, pgConn, tx);

            // 9. PurchaseBillItems
            await MigratePurchaseBillItemsAsync(sqliteConn, pgConn, tx);

            // 10. VendorPayments
            await MigrateVendorPaymentsAsync(sqliteConn, pgConn, tx);

            // 11. SalesReturns
            await MigrateSalesReturnsAsync(sqliteConn, pgConn, tx);

            // 12. SalesReturnItems
            await MigrateSalesReturnItemsAsync(sqliteConn, pgConn, tx);

            // 13. PurchaseReturns
            await MigratePurchaseReturnsAsync(sqliteConn, pgConn, tx);

            // 14. PurchaseReturnItems
            await MigratePurchaseReturnItemsAsync(sqliteConn, pgConn, tx);

            // 15. Returns
            await MigrateReturnsAsync(sqliteConn, pgConn, tx);

            // 16. StockAdjustments
            await MigrateStockAdjustmentsAsync(sqliteConn, pgConn, tx);

            // 17. Expenses
            await MigrateExpensesAsync(sqliteConn, pgConn, tx);

            await tx.CommitAsync();
            Console.WriteLine("Transaction committed successfully to PostgreSQL.");
        }
        catch (Exception ex)
        {
            await tx.RollbackAsync();
            Console.ForegroundColor = ConsoleColor.Red;
            Console.WriteLine($"Migration transaction rolled back due to error: {ex.Message}");
            Console.ResetColor();
            throw;
        }

        Console.WriteLine("\n[4/5] Synchronizing PostgreSQL identity sequences (auto-increment counters)...");
        foreach (var tbl in tables)
        {
            await ResetPostgreSqlSequenceAsync(pgConn, tbl);
        }

        Console.WriteLine("\n[5/5] Auditing migration integrity (Source SQLite vs Destination PostgreSQL)...");
        bool allMatch = true;
        foreach (var tbl in tables)
        {
            var sqliteCount = counts[tbl];
            var pgCount = await GetPostgresCountAsync(pgConn, tbl);
            var status = sqliteCount == pgCount ? "MATCH [OK]" : "MISMATCH [FAILED]";
            if (sqliteCount != pgCount) allMatch = false;

            Console.WriteLine($"  {tbl.PadRight(22)} : SQLite={sqliteCount,5} | Postgres={pgCount,5} -> {status}");
        }

        if (!allMatch)
        {
            throw new InvalidOperationException("Migration audit failed: Row counts between SQLite and PostgreSQL do not match!");
        }

        Console.WriteLine("\n================================================================");
        Console.WriteLine("  SUCCESS: ALL DATA MIGRATED & VERIFIED 100% TO NEON POSTGRESQL");
        Console.WriteLine("================================================================\n");
    }

    private static async Task<int> GetSqliteCountAsync(SqliteConnection conn, string tableName)
    {
        try
        {
            using var cmd = conn.CreateCommand();
            cmd.CommandText = $"SELECT COUNT(*) FROM \"{tableName}\";";
            var result = await cmd.ExecuteScalarAsync();
            return Convert.ToInt32(result);
        }
        catch
        {
            return 0;
        }
    }

    private static async Task<int> GetPostgresCountAsync(NpgsqlConnection conn, string tableName)
    {
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = $"SELECT COUNT(*) FROM \"{tableName}\";";
        var result = await cmd.ExecuteScalarAsync();
        return Convert.ToInt32(result);
    }

    private static async Task ResetPostgreSqlSequenceAsync(NpgsqlConnection conn, string tableName)
    {
        try
        {
            await using var cmd = conn.CreateCommand();
            cmd.CommandText = $@"
                DO $$
                DECLARE
                    max_id integer;
                    seq_name text;
                BEGIN
                    seq_name := pg_get_serial_sequence('""{tableName}""', 'Id');
                    IF seq_name IS NOT NULL THEN
                        EXECUTE 'SELECT COALESCE(MAX(""Id""), 0) FROM ""{tableName}""' INTO max_id;
                        IF max_id > 0 THEN
                            PERFORM setval(seq_name, max_id, true);
                        ELSE
                            PERFORM setval(seq_name, 1, false);
                        END IF;
                    END IF;
                END $$;
            ";
            await cmd.ExecuteNonQueryAsync();
            Console.WriteLine($"  * Sequence for '{tableName}' synchronized successfully.");
        }
        catch (Exception ex)
        {
            Console.WriteLine($"  ! Warning resetting sequence for '{tableName}': {ex.Message}");
        }
    }

    private static DateTime ParseDateTime(object value)
    {
        if (value == null || value == DBNull.Value) return DateTime.Now;
        if (value is DateTime dt) return dt;
        if (DateTime.TryParse(value.ToString(), out var parsed)) return parsed;
        return DateTime.Now;
    }

    private static decimal ParseDecimal(object value)
    {
        if (value == null || value == DBNull.Value) return 0m;
        if (value is decimal d) return d;
        if (decimal.TryParse(value.ToString(), out var parsed)) return parsed;
        return 0m;
    }

    private static int ParseInt(object value)
    {
        if (value == null || value == DBNull.Value) return 0;
        return Convert.ToInt32(value);
    }

    private static bool ParseBool(object value)
    {
        if (value == null || value == DBNull.Value) return false;
        if (value is bool b) return b;
        var s = value.ToString();
        return s == "1" || s?.Equals("true", StringComparison.OrdinalIgnoreCase) == true;
    }

    private static string? ParseString(object value)
    {
        if (value == null || value == DBNull.Value) return null;
        return value.ToString();
    }

    // 1. ShopSettings
    private static async Task MigrateShopSettingsAsync(SqliteConnection src, NpgsqlConnection dst, NpgsqlTransaction tx)
    {
        using var readCmd = src.CreateCommand();
        readCmd.CommandText = "SELECT * FROM \"ShopSettings\";";
        using var reader = await readCmd.ExecuteReaderAsync();

        int count = 0;
        while (await reader.ReadAsync())
        {
            await using var insCmd = dst.CreateCommand();
            insCmd.Transaction = tx;
            insCmd.CommandText = @"
                INSERT INTO ""ShopSettings"" (
                    ""Id"", ""ShopName"", ""Tagline"", ""Address"", ""City"", ""Phone1"", ""Phone2"",
                    ""WhatsAppNumber"", ""Email"", ""TaxNumber"", ""BankName"", ""AccountTitle"",
                    ""AccountNumber"", ""Iban"", ""EasyPaisaNumber"", ""JazzCashNumber"",
                    ""ShowBankDetailsOnInvoice"", ""InvoiceFooterNote"", ""CustomerStatementNote"",
                    ""CreditNotePolicy"", ""ThermalPaperWidth"", ""ShowLogoOnPrint"", ""UpdatedAt""
                ) VALUES (
                    @Id, @ShopName, @Tagline, @Address, @City, @Phone1, @Phone2,
                    @WhatsAppNumber, @Email, @TaxNumber, @BankName, @AccountTitle,
                    @AccountNumber, @Iban, @EasyPaisaNumber, @JazzCashNumber,
                    @ShowBankDetailsOnInvoice, @InvoiceFooterNote, @CustomerStatementNote,
                    @CreditNotePolicy, @ThermalPaperWidth, @ShowLogoOnPrint, @UpdatedAt
                ) ON CONFLICT (""Id"") DO UPDATE SET
                    ""ShopName"" = EXCLUDED.""ShopName"",
                    ""Tagline"" = EXCLUDED.""Tagline"",
                    ""Address"" = EXCLUDED.""Address"",
                    ""City"" = EXCLUDED.""City"",
                    ""Phone1"" = EXCLUDED.""Phone1"",
                    ""Phone2"" = EXCLUDED.""Phone2"",
                    ""WhatsAppNumber"" = EXCLUDED.""WhatsAppNumber"",
                    ""Email"" = EXCLUDED.""Email"",
                    ""TaxNumber"" = EXCLUDED.""TaxNumber"",
                    ""BankName"" = EXCLUDED.""BankName"",
                    ""AccountTitle"" = EXCLUDED.""AccountTitle"",
                    ""AccountNumber"" = EXCLUDED.""AccountNumber"",
                    ""Iban"" = EXCLUDED.""Iban"",
                    ""EasyPaisaNumber"" = EXCLUDED.""EasyPaisaNumber"",
                    ""JazzCashNumber"" = EXCLUDED.""JazzCashNumber"",
                    ""ShowBankDetailsOnInvoice"" = EXCLUDED.""ShowBankDetailsOnInvoice"",
                    ""InvoiceFooterNote"" = EXCLUDED.""InvoiceFooterNote"",
                    ""CustomerStatementNote"" = EXCLUDED.""CustomerStatementNote"",
                    ""CreditNotePolicy"" = EXCLUDED.""CreditNotePolicy"",
                    ""ThermalPaperWidth"" = EXCLUDED.""ThermalPaperWidth"",
                    ""ShowLogoOnPrint"" = EXCLUDED.""ShowLogoOnPrint"",
                    ""UpdatedAt"" = EXCLUDED.""UpdatedAt"";";

            insCmd.Parameters.AddWithValue("Id", ParseInt(reader["Id"]));
            insCmd.Parameters.AddWithValue("ShopName", ParseString(reader["ShopName"]) ?? "Nadeem Traders");
            insCmd.Parameters.AddWithValue("Tagline", ParseString(reader["Tagline"]) ?? "");
            insCmd.Parameters.AddWithValue("Address", ParseString(reader["Address"]) ?? "");
            insCmd.Parameters.AddWithValue("City", ParseString(reader["City"]) ?? "");
            insCmd.Parameters.AddWithValue("Phone1", ParseString(reader["Phone1"]) ?? "");
            insCmd.Parameters.AddWithValue("Phone2", ParseString(reader["Phone2"]) ?? "");
            insCmd.Parameters.AddWithValue("WhatsAppNumber", ParseString(reader["WhatsAppNumber"]) ?? "");
            insCmd.Parameters.AddWithValue("Email", (object?)ParseString(reader["Email"]) ?? DBNull.Value);
            insCmd.Parameters.AddWithValue("TaxNumber", (object?)ParseString(reader["TaxNumber"]) ?? DBNull.Value);
            insCmd.Parameters.AddWithValue("BankName", (object?)ParseString(reader["BankName"]) ?? DBNull.Value);
            insCmd.Parameters.AddWithValue("AccountTitle", (object?)ParseString(reader["AccountTitle"]) ?? DBNull.Value);
            insCmd.Parameters.AddWithValue("AccountNumber", (object?)ParseString(reader["AccountNumber"]) ?? DBNull.Value);
            insCmd.Parameters.AddWithValue("Iban", (object?)ParseString(reader["Iban"]) ?? DBNull.Value);
            insCmd.Parameters.AddWithValue("EasyPaisaNumber", (object?)ParseString(reader["EasyPaisaNumber"]) ?? DBNull.Value);
            insCmd.Parameters.AddWithValue("JazzCashNumber", (object?)ParseString(reader["JazzCashNumber"]) ?? DBNull.Value);
            insCmd.Parameters.AddWithValue("ShowBankDetailsOnInvoice", ParseBool(reader["ShowBankDetailsOnInvoice"]));
            insCmd.Parameters.AddWithValue("InvoiceFooterNote", ParseString(reader["InvoiceFooterNote"]) ?? "");
            insCmd.Parameters.AddWithValue("CustomerStatementNote", ParseString(reader["CustomerStatementNote"]) ?? "");
            insCmd.Parameters.AddWithValue("CreditNotePolicy", ParseString(reader["CreditNotePolicy"]) ?? "");
            insCmd.Parameters.AddWithValue("ThermalPaperWidth", ParseString(reader["ThermalPaperWidth"]) ?? "80mm");
            insCmd.Parameters.AddWithValue("ShowLogoOnPrint", ParseBool(reader["ShowLogoOnPrint"]));
            insCmd.Parameters.AddWithValue("UpdatedAt", ParseDateTime(reader["UpdatedAt"]));

            await insCmd.ExecuteNonQueryAsync();
            count++;
        }
        Console.WriteLine($"  -> Migrated {count} ShopSettings records.");
    }

    // 2. Products
    private static async Task MigrateProductsAsync(SqliteConnection src, NpgsqlConnection dst, NpgsqlTransaction tx)
    {
        using var readCmd = src.CreateCommand();
        readCmd.CommandText = "SELECT * FROM \"Products\" ORDER BY \"Id\";";
        using var reader = await readCmd.ExecuteReaderAsync();

        int count = 0;
        while (await reader.ReadAsync())
        {
            await using var insCmd = dst.CreateCommand();
            insCmd.Transaction = tx;
            insCmd.CommandText = @"
                INSERT INTO ""Products"" (
                    ""Id"", ""Name"", ""Sku"", ""Category"", ""PiecesPerCarton"",
                    ""DefaultPrice"", ""LastPurchaseCost"", ""StockPieces"", ""LowStockThreshold""
                ) VALUES (
                    @Id, @Name, @Sku, @Category, @PiecesPerCarton,
                    @DefaultPrice, @LastPurchaseCost, @StockPieces, @LowStockThreshold
                ) ON CONFLICT (""Id"") DO NOTHING;";

            insCmd.Parameters.AddWithValue("Id", ParseInt(reader["Id"]));
            insCmd.Parameters.AddWithValue("Name", ParseString(reader["Name"]) ?? "");
            insCmd.Parameters.AddWithValue("Sku", (object?)ParseString(reader["Sku"]) ?? DBNull.Value);
            insCmd.Parameters.AddWithValue("Category", (object?)ParseString(reader["Category"]) ?? DBNull.Value);
            insCmd.Parameters.AddWithValue("PiecesPerCarton", ParseInt(reader["PiecesPerCarton"]));
            insCmd.Parameters.AddWithValue("DefaultPrice", ParseDecimal(reader["DefaultPrice"]));
            insCmd.Parameters.AddWithValue("LastPurchaseCost", ParseDecimal(reader["LastPurchaseCost"]));
            insCmd.Parameters.AddWithValue("StockPieces", ParseInt(reader["StockPieces"]));
            insCmd.Parameters.AddWithValue("LowStockThreshold", ParseInt(reader["LowStockThreshold"]));

            await insCmd.ExecuteNonQueryAsync();
            count++;
        }
        Console.WriteLine($"  -> Migrated {count} Products records.");
    }

    // 3. Customers
    private static async Task MigrateCustomersAsync(SqliteConnection src, NpgsqlConnection dst, NpgsqlTransaction tx)
    {
        using var readCmd = src.CreateCommand();
        readCmd.CommandText = "SELECT * FROM \"Customers\" ORDER BY \"Id\";";
        using var reader = await readCmd.ExecuteReaderAsync();

        int count = 0;
        while (await reader.ReadAsync())
        {
            await using var insCmd = dst.CreateCommand();
            insCmd.Transaction = tx;
            insCmd.CommandText = @"
                INSERT INTO ""Customers"" (""Id"", ""Name"", ""Phone"", ""Area"", ""Address"", ""StartingBalance"")
                VALUES (@Id, @Name, @Phone, @Area, @Address, @StartingBalance)
                ON CONFLICT (""Id"") DO NOTHING;";

            insCmd.Parameters.AddWithValue("Id", ParseInt(reader["Id"]));
            insCmd.Parameters.AddWithValue("Name", ParseString(reader["Name"]) ?? "");
            insCmd.Parameters.AddWithValue("Phone", (object?)ParseString(reader["Phone"]) ?? DBNull.Value);
            insCmd.Parameters.AddWithValue("Area", (object?)ParseString(reader["Area"]) ?? DBNull.Value);
            insCmd.Parameters.AddWithValue("Address", (object?)ParseString(reader["Address"]) ?? DBNull.Value);
            insCmd.Parameters.AddWithValue("StartingBalance", ParseDecimal(reader["StartingBalance"]));

            await insCmd.ExecuteNonQueryAsync();
            count++;
        }
        Console.WriteLine($"  -> Migrated {count} Customers records.");
    }

    // 4. Vendors
    private static async Task MigrateVendorsAsync(SqliteConnection src, NpgsqlConnection dst, NpgsqlTransaction tx)
    {
        using var readCmd = src.CreateCommand();
        readCmd.CommandText = "SELECT * FROM \"Vendors\" ORDER BY \"Id\";";
        using var reader = await readCmd.ExecuteReaderAsync();

        int count = 0;
        while (await reader.ReadAsync())
        {
            await using var insCmd = dst.CreateCommand();
            insCmd.Transaction = tx;
            insCmd.CommandText = @"
                INSERT INTO ""Vendors"" (""Id"", ""Name"", ""Phone"", ""Address"", ""StartingBalance"")
                VALUES (@Id, @Name, @Phone, @Address, @StartingBalance)
                ON CONFLICT (""Id"") DO NOTHING;";

            insCmd.Parameters.AddWithValue("Id", ParseInt(reader["Id"]));
            insCmd.Parameters.AddWithValue("Name", ParseString(reader["Name"]) ?? "");
            insCmd.Parameters.AddWithValue("Phone", (object?)ParseString(reader["Phone"]) ?? DBNull.Value);
            insCmd.Parameters.AddWithValue("Address", (object?)ParseString(reader["Address"]) ?? DBNull.Value);
            insCmd.Parameters.AddWithValue("StartingBalance", ParseDecimal(reader["StartingBalance"]));

            await insCmd.ExecuteNonQueryAsync();
            count++;
        }
        Console.WriteLine($"  -> Migrated {count} Vendors records.");
    }

    // 5. Invoices
    private static async Task MigrateInvoicesAsync(SqliteConnection src, NpgsqlConnection dst, NpgsqlTransaction tx)
    {
        using var readCmd = src.CreateCommand();
        readCmd.CommandText = "SELECT * FROM \"Invoices\" ORDER BY \"Id\";";
        using var reader = await readCmd.ExecuteReaderAsync();

        int count = 0;
        while (await reader.ReadAsync())
        {
            await using var insCmd = dst.CreateCommand();
            insCmd.Transaction = tx;
            insCmd.CommandText = @"
                INSERT INTO ""Invoices"" (""Id"", ""CustomerId"", ""Date"", ""Total"", ""AmountPaid"")
                VALUES (@Id, @CustomerId, @Date, @Total, @AmountPaid)
                ON CONFLICT (""Id"") DO NOTHING;";

            insCmd.Parameters.AddWithValue("Id", ParseInt(reader["Id"]));
            insCmd.Parameters.AddWithValue("CustomerId", ParseInt(reader["CustomerId"]));
            insCmd.Parameters.AddWithValue("Date", ParseDateTime(reader["Date"]));
            insCmd.Parameters.AddWithValue("Total", ParseDecimal(reader["Total"]));
            insCmd.Parameters.AddWithValue("AmountPaid", ParseDecimal(reader["AmountPaid"]));

            await insCmd.ExecuteNonQueryAsync();
            count++;
        }
        Console.WriteLine($"  -> Migrated {count} Invoices records.");
    }

    // 6. InvoiceItems
    private static async Task MigrateInvoiceItemsAsync(SqliteConnection src, NpgsqlConnection dst, NpgsqlTransaction tx)
    {
        using var readCmd = src.CreateCommand();
        readCmd.CommandText = "SELECT * FROM \"InvoiceItems\" ORDER BY \"Id\";";
        using var reader = await readCmd.ExecuteReaderAsync();

        int count = 0;
        while (await reader.ReadAsync())
        {
            await using var insCmd = dst.CreateCommand();
            insCmd.Transaction = tx;
            insCmd.CommandText = @"
                INSERT INTO ""InvoiceItems"" (""Id"", ""InvoiceId"", ""ProductId"", ""QuantityPieces"", ""UnitPrice"")
                VALUES (@Id, @InvoiceId, @ProductId, @QuantityPieces, @UnitPrice)
                ON CONFLICT (""Id"") DO NOTHING;";

            insCmd.Parameters.AddWithValue("Id", ParseInt(reader["Id"]));
            insCmd.Parameters.AddWithValue("InvoiceId", ParseInt(reader["InvoiceId"]));
            insCmd.Parameters.AddWithValue("ProductId", ParseInt(reader["ProductId"]));
            insCmd.Parameters.AddWithValue("QuantityPieces", ParseInt(reader["QuantityPieces"]));
            insCmd.Parameters.AddWithValue("UnitPrice", ParseDecimal(reader["UnitPrice"]));

            await insCmd.ExecuteNonQueryAsync();
            count++;
        }
        Console.WriteLine($"  -> Migrated {count} InvoiceItems records.");
    }

    // 7. CustomerPayments
    private static async Task MigrateCustomerPaymentsAsync(SqliteConnection src, NpgsqlConnection dst, NpgsqlTransaction tx)
    {
        using var readCmd = src.CreateCommand();
        readCmd.CommandText = "SELECT * FROM \"CustomerPayments\" ORDER BY \"Id\";";
        using var reader = await readCmd.ExecuteReaderAsync();

        int count = 0;
        while (await reader.ReadAsync())
        {
            await using var insCmd = dst.CreateCommand();
            insCmd.Transaction = tx;
            insCmd.CommandText = @"
                INSERT INTO ""CustomerPayments"" (""Id"", ""CustomerId"", ""Amount"", ""Date"", ""Note"")
                VALUES (@Id, @CustomerId, @Amount, @Date, @Note)
                ON CONFLICT (""Id"") DO NOTHING;";

            insCmd.Parameters.AddWithValue("Id", ParseInt(reader["Id"]));
            insCmd.Parameters.AddWithValue("CustomerId", ParseInt(reader["CustomerId"]));
            insCmd.Parameters.AddWithValue("Amount", ParseDecimal(reader["Amount"]));
            insCmd.Parameters.AddWithValue("Date", ParseDateTime(reader["Date"]));
            insCmd.Parameters.AddWithValue("Note", (object?)ParseString(reader["Note"]) ?? DBNull.Value);

            await insCmd.ExecuteNonQueryAsync();
            count++;
        }
        Console.WriteLine($"  -> Migrated {count} CustomerPayments records.");
    }

    // 8. PurchaseBills
    private static async Task MigratePurchaseBillsAsync(SqliteConnection src, NpgsqlConnection dst, NpgsqlTransaction tx)
    {
        using var readCmd = src.CreateCommand();
        readCmd.CommandText = "SELECT * FROM \"PurchaseBills\" ORDER BY \"Id\";";
        using var reader = await readCmd.ExecuteReaderAsync();

        int count = 0;
        while (await reader.ReadAsync())
        {
            await using var insCmd = dst.CreateCommand();
            insCmd.Transaction = tx;
            insCmd.CommandText = @"
                INSERT INTO ""PurchaseBills"" (""Id"", ""VendorId"", ""Date"", ""ReferenceNo"", ""Notes"", ""Total"", ""AmountPaid"")
                VALUES (@Id, @VendorId, @Date, @ReferenceNo, @Notes, @Total, @AmountPaid)
                ON CONFLICT (""Id"") DO NOTHING;";

            insCmd.Parameters.AddWithValue("Id", ParseInt(reader["Id"]));
            insCmd.Parameters.AddWithValue("VendorId", ParseInt(reader["VendorId"]));
            insCmd.Parameters.AddWithValue("Date", ParseDateTime(reader["Date"]));
            insCmd.Parameters.AddWithValue("ReferenceNo", (object?)ParseString(reader["ReferenceNo"]) ?? DBNull.Value);
            insCmd.Parameters.AddWithValue("Notes", (object?)ParseString(reader["Notes"]) ?? DBNull.Value);
            insCmd.Parameters.AddWithValue("Total", ParseDecimal(reader["Total"]));
            insCmd.Parameters.AddWithValue("AmountPaid", ParseDecimal(reader["AmountPaid"]));

            await insCmd.ExecuteNonQueryAsync();
            count++;
        }
        Console.WriteLine($"  -> Migrated {count} PurchaseBills records.");
    }

    // 9. PurchaseBillItems
    private static async Task MigratePurchaseBillItemsAsync(SqliteConnection src, NpgsqlConnection dst, NpgsqlTransaction tx)
    {
        using var readCmd = src.CreateCommand();
        readCmd.CommandText = "SELECT * FROM \"PurchaseBillItems\" ORDER BY \"Id\";";
        using var reader = await readCmd.ExecuteReaderAsync();

        int count = 0;
        while (await reader.ReadAsync())
        {
            await using var insCmd = dst.CreateCommand();
            insCmd.Transaction = tx;
            insCmd.CommandText = @"
                INSERT INTO ""PurchaseBillItems"" (""Id"", ""PurchaseBillId"", ""ProductId"", ""QuantityPieces"", ""UnitCost"")
                VALUES (@Id, @PurchaseBillId, @ProductId, @QuantityPieces, @UnitCost)
                ON CONFLICT (""Id"") DO NOTHING;";

            insCmd.Parameters.AddWithValue("Id", ParseInt(reader["Id"]));
            insCmd.Parameters.AddWithValue("PurchaseBillId", ParseInt(reader["PurchaseBillId"]));
            insCmd.Parameters.AddWithValue("ProductId", ParseInt(reader["ProductId"]));
            insCmd.Parameters.AddWithValue("QuantityPieces", ParseInt(reader["QuantityPieces"]));
            insCmd.Parameters.AddWithValue("UnitCost", ParseDecimal(reader["UnitCost"]));

            await insCmd.ExecuteNonQueryAsync();
            count++;
        }
        Console.WriteLine($"  -> Migrated {count} PurchaseBillItems records.");
    }

    // 10. VendorPayments
    private static async Task MigrateVendorPaymentsAsync(SqliteConnection src, NpgsqlConnection dst, NpgsqlTransaction tx)
    {
        using var readCmd = src.CreateCommand();
        readCmd.CommandText = "SELECT * FROM \"VendorPayments\" ORDER BY \"Id\";";
        using var reader = await readCmd.ExecuteReaderAsync();

        int count = 0;
        while (await reader.ReadAsync())
        {
            await using var insCmd = dst.CreateCommand();
            insCmd.Transaction = tx;
            insCmd.CommandText = @"
                INSERT INTO ""VendorPayments"" (""Id"", ""VendorId"", ""Amount"", ""Date"", ""PaymentMethod"", ""ReferenceNo"", ""Note"")
                VALUES (@Id, @VendorId, @Amount, @Date, @PaymentMethod, @ReferenceNo, @Note)
                ON CONFLICT (""Id"") DO NOTHING;";

            insCmd.Parameters.AddWithValue("Id", ParseInt(reader["Id"]));
            insCmd.Parameters.AddWithValue("VendorId", ParseInt(reader["VendorId"]));
            insCmd.Parameters.AddWithValue("Amount", ParseDecimal(reader["Amount"]));
            insCmd.Parameters.AddWithValue("Date", ParseDateTime(reader["Date"]));
            insCmd.Parameters.AddWithValue("PaymentMethod", ParseString(reader["PaymentMethod"]) ?? "Cash");
            insCmd.Parameters.AddWithValue("ReferenceNo", (object?)ParseString(reader["ReferenceNo"]) ?? DBNull.Value);
            insCmd.Parameters.AddWithValue("Note", (object?)ParseString(reader["Note"]) ?? DBNull.Value);

            await insCmd.ExecuteNonQueryAsync();
            count++;
        }
        Console.WriteLine($"  -> Migrated {count} VendorPayments records.");
    }

    // 11. SalesReturns
    private static async Task MigrateSalesReturnsAsync(SqliteConnection src, NpgsqlConnection dst, NpgsqlTransaction tx)
    {
        using var readCmd = src.CreateCommand();
        readCmd.CommandText = "SELECT * FROM \"SalesReturns\" ORDER BY \"Id\";";
        using var reader = await readCmd.ExecuteReaderAsync();

        int count = 0;
        while (await reader.ReadAsync())
        {
            await using var insCmd = dst.CreateCommand();
            insCmd.Transaction = tx;
            insCmd.CommandText = @"
                INSERT INTO ""SalesReturns"" (
                    ""Id"", ""CustomerId"", ""InvoiceId"", ""Date"", ""TotalAmount"",
                    ""RefundType"", ""CreditReductionAmount"", ""CashRefundAmount"", ""Reason"", ""Notes""
                ) VALUES (
                    @Id, @CustomerId, @InvoiceId, @Date, @TotalAmount,
                    @RefundType, @CreditReductionAmount, @CashRefundAmount, @Reason, @Notes
                ) ON CONFLICT (""Id"") DO NOTHING;";

            insCmd.Parameters.AddWithValue("Id", ParseInt(reader["Id"]));
            insCmd.Parameters.AddWithValue("CustomerId", ParseInt(reader["CustomerId"]));
            insCmd.Parameters.AddWithValue("InvoiceId", reader["InvoiceId"] != DBNull.Value && reader["InvoiceId"] != null ? (object)ParseInt(reader["InvoiceId"]) : DBNull.Value);
            insCmd.Parameters.AddWithValue("Date", ParseDateTime(reader["Date"]));
            insCmd.Parameters.AddWithValue("TotalAmount", ParseDecimal(reader["TotalAmount"]));
            insCmd.Parameters.AddWithValue("RefundType", ParseString(reader["RefundType"]) ?? "CreditNote");
            insCmd.Parameters.AddWithValue("CreditReductionAmount", ParseDecimal(reader["CreditReductionAmount"]));
            insCmd.Parameters.AddWithValue("CashRefundAmount", ParseDecimal(reader["CashRefundAmount"]));
            insCmd.Parameters.AddWithValue("Reason", (object?)ParseString(reader["Reason"]) ?? DBNull.Value);
            insCmd.Parameters.AddWithValue("Notes", (object?)ParseString(reader["Notes"]) ?? DBNull.Value);

            await insCmd.ExecuteNonQueryAsync();
            count++;
        }
        Console.WriteLine($"  -> Migrated {count} SalesReturns records.");
    }

    // 12. SalesReturnItems
    private static async Task MigrateSalesReturnItemsAsync(SqliteConnection src, NpgsqlConnection dst, NpgsqlTransaction tx)
    {
        using var readCmd = src.CreateCommand();
        readCmd.CommandText = "SELECT * FROM \"SalesReturnItems\" ORDER BY \"Id\";";
        using var reader = await readCmd.ExecuteReaderAsync();

        int count = 0;
        while (await reader.ReadAsync())
        {
            await using var insCmd = dst.CreateCommand();
            insCmd.Transaction = tx;
            insCmd.CommandText = @"
                INSERT INTO ""SalesReturnItems"" (
                    ""Id"", ""SalesReturnId"", ""ProductId"", ""QuantityPieces"", ""UnitPrice"", ""Condition"", ""IsRestocked""
                ) VALUES (
                    @Id, @SalesReturnId, @ProductId, @QuantityPieces, @UnitPrice, @Condition, @IsRestocked
                ) ON CONFLICT (""Id"") DO NOTHING;";

            insCmd.Parameters.AddWithValue("Id", ParseInt(reader["Id"]));
            insCmd.Parameters.AddWithValue("SalesReturnId", ParseInt(reader["SalesReturnId"]));
            insCmd.Parameters.AddWithValue("ProductId", ParseInt(reader["ProductId"]));
            insCmd.Parameters.AddWithValue("QuantityPieces", ParseInt(reader["QuantityPieces"]));
            insCmd.Parameters.AddWithValue("UnitPrice", ParseDecimal(reader["UnitPrice"]));
            insCmd.Parameters.AddWithValue("Condition", ParseString(reader["Condition"]) ?? "Good / Resellable");
            insCmd.Parameters.AddWithValue("IsRestocked", ParseBool(reader["IsRestocked"]));

            await insCmd.ExecuteNonQueryAsync();
            count++;
        }
        Console.WriteLine($"  -> Migrated {count} SalesReturnItems records.");
    }

    // 13. PurchaseReturns
    private static async Task MigratePurchaseReturnsAsync(SqliteConnection src, NpgsqlConnection dst, NpgsqlTransaction tx)
    {
        using var readCmd = src.CreateCommand();
        readCmd.CommandText = "SELECT * FROM \"PurchaseReturns\" ORDER BY \"Id\";";
        using var reader = await readCmd.ExecuteReaderAsync();

        int count = 0;
        while (await reader.ReadAsync())
        {
            await using var insCmd = dst.CreateCommand();
            insCmd.Transaction = tx;
            insCmd.CommandText = @"
                INSERT INTO ""PurchaseReturns"" (
                    ""Id"", ""VendorId"", ""PurchaseBillId"", ""Date"", ""TotalAmount"",
                    ""RefundType"", ""DebitReductionAmount"", ""CashRefundAmount"", ""ReferenceNo"", ""Reason"", ""Notes""
                ) VALUES (
                    @Id, @VendorId, @PurchaseBillId, @Date, @TotalAmount,
                    @RefundType, @DebitReductionAmount, @CashRefundAmount, @ReferenceNo, @Reason, @Notes
                ) ON CONFLICT (""Id"") DO NOTHING;";

            insCmd.Parameters.AddWithValue("Id", ParseInt(reader["Id"]));
            insCmd.Parameters.AddWithValue("VendorId", ParseInt(reader["VendorId"]));
            insCmd.Parameters.AddWithValue("PurchaseBillId", reader["PurchaseBillId"] != DBNull.Value && reader["PurchaseBillId"] != null ? (object)ParseInt(reader["PurchaseBillId"]) : DBNull.Value);
            insCmd.Parameters.AddWithValue("Date", ParseDateTime(reader["Date"]));
            insCmd.Parameters.AddWithValue("TotalAmount", ParseDecimal(reader["TotalAmount"]));
            insCmd.Parameters.AddWithValue("RefundType", ParseString(reader["RefundType"]) ?? "DebitNote");
            insCmd.Parameters.AddWithValue("DebitReductionAmount", ParseDecimal(reader["DebitReductionAmount"]));
            insCmd.Parameters.AddWithValue("CashRefundAmount", ParseDecimal(reader["CashRefundAmount"]));
            insCmd.Parameters.AddWithValue("ReferenceNo", (object?)ParseString(reader["ReferenceNo"]) ?? DBNull.Value);
            insCmd.Parameters.AddWithValue("Reason", (object?)ParseString(reader["Reason"]) ?? DBNull.Value);
            insCmd.Parameters.AddWithValue("Notes", (object?)ParseString(reader["Notes"]) ?? DBNull.Value);

            await insCmd.ExecuteNonQueryAsync();
            count++;
        }
        Console.WriteLine($"  -> Migrated {count} PurchaseReturns records.");
    }

    // 14. PurchaseReturnItems
    private static async Task MigratePurchaseReturnItemsAsync(SqliteConnection src, NpgsqlConnection dst, NpgsqlTransaction tx)
    {
        using var readCmd = src.CreateCommand();
        readCmd.CommandText = "SELECT * FROM \"PurchaseReturnItems\" ORDER BY \"Id\";";
        using var reader = await readCmd.ExecuteReaderAsync();

        int count = 0;
        while (await reader.ReadAsync())
        {
            await using var insCmd = dst.CreateCommand();
            insCmd.Transaction = tx;
            insCmd.CommandText = @"
                INSERT INTO ""PurchaseReturnItems"" (""Id"", ""PurchaseReturnId"", ""ProductId"", ""QuantityPieces"", ""UnitCost"", ""Reason"")
                VALUES (@Id, @PurchaseReturnId, @ProductId, @QuantityPieces, @UnitCost, @Reason)
                ON CONFLICT (""Id"") DO NOTHING;";

            insCmd.Parameters.AddWithValue("Id", ParseInt(reader["Id"]));
            insCmd.Parameters.AddWithValue("PurchaseReturnId", ParseInt(reader["PurchaseReturnId"]));
            insCmd.Parameters.AddWithValue("ProductId", ParseInt(reader["ProductId"]));
            insCmd.Parameters.AddWithValue("QuantityPieces", ParseInt(reader["QuantityPieces"]));
            insCmd.Parameters.AddWithValue("UnitCost", ParseDecimal(reader["UnitCost"]));
            insCmd.Parameters.AddWithValue("Reason", (object?)ParseString(reader["Reason"]) ?? DBNull.Value);

            await insCmd.ExecuteNonQueryAsync();
            count++;
        }
        Console.WriteLine($"  -> Migrated {count} PurchaseReturnItems records.");
    }

    // 15. Returns (Legacy Sales Returns)
    private static async Task MigrateReturnsAsync(SqliteConnection src, NpgsqlConnection dst, NpgsqlTransaction tx)
    {
        using var readCmd = src.CreateCommand();
        readCmd.CommandText = "SELECT * FROM \"Returns\" ORDER BY \"Id\";";
        using var reader = await readCmd.ExecuteReaderAsync();

        int count = 0;
        while (await reader.ReadAsync())
        {
            await using var insCmd = dst.CreateCommand();
            insCmd.Transaction = tx;
            insCmd.CommandText = @"
                INSERT INTO ""Returns"" (""Id"", ""InvoiceItemId"", ""QuantityPieces"", ""Date"", ""CashRefundAmount"", ""CreditReductionAmount"")
                VALUES (@Id, @InvoiceItemId, @QuantityPieces, @Date, @CashRefundAmount, @CreditReductionAmount)
                ON CONFLICT (""Id"") DO NOTHING;";

            insCmd.Parameters.AddWithValue("Id", ParseInt(reader["Id"]));
            insCmd.Parameters.AddWithValue("InvoiceItemId", ParseInt(reader["InvoiceItemId"]));
            insCmd.Parameters.AddWithValue("QuantityPieces", ParseInt(reader["QuantityPieces"]));
            insCmd.Parameters.AddWithValue("Date", ParseDateTime(reader["Date"]));
            insCmd.Parameters.AddWithValue("CashRefundAmount", ParseDecimal(reader["CashRefundAmount"]));
            insCmd.Parameters.AddWithValue("CreditReductionAmount", ParseDecimal(reader["CreditReductionAmount"]));

            await insCmd.ExecuteNonQueryAsync();
            count++;
        }
        Console.WriteLine($"  -> Migrated {count} Returns records.");
    }

    // 16. StockAdjustments
    private static async Task MigrateStockAdjustmentsAsync(SqliteConnection src, NpgsqlConnection dst, NpgsqlTransaction tx)
    {
        using var readCmd = src.CreateCommand();
        readCmd.CommandText = "SELECT * FROM \"StockAdjustments\" ORDER BY \"Id\";";
        using var reader = await readCmd.ExecuteReaderAsync();

        int count = 0;
        while (await reader.ReadAsync())
        {
            await using var insCmd = dst.CreateCommand();
            insCmd.Transaction = tx;
            insCmd.CommandText = @"
                INSERT INTO ""StockAdjustments"" (""Id"", ""ProductId"", ""QuantityPieces"", ""Date"", ""Reason"", ""Notes"")
                VALUES (@Id, @ProductId, @QuantityPieces, @Date, @Reason, @Notes)
                ON CONFLICT (""Id"") DO NOTHING;";

            insCmd.Parameters.AddWithValue("Id", ParseInt(reader["Id"]));
            insCmd.Parameters.AddWithValue("ProductId", ParseInt(reader["ProductId"]));
            insCmd.Parameters.AddWithValue("QuantityPieces", ParseInt(reader["QuantityPieces"]));
            insCmd.Parameters.AddWithValue("Date", ParseDateTime(reader["Date"]));
            insCmd.Parameters.AddWithValue("Reason", ParseString(reader["Reason"]) ?? "Damaged / Spoiled");
            insCmd.Parameters.AddWithValue("Notes", (object?)ParseString(reader["Notes"]) ?? DBNull.Value);

            await insCmd.ExecuteNonQueryAsync();
            count++;
        }
        Console.WriteLine($"  -> Migrated {count} StockAdjustments records.");
    }

    // 17. Expenses
    private static async Task MigrateExpensesAsync(SqliteConnection src, NpgsqlConnection dst, NpgsqlTransaction tx)
    {
        using var readCmd = src.CreateCommand();
        readCmd.CommandText = "SELECT * FROM \"Expenses\" ORDER BY \"Id\";";
        using var reader = await readCmd.ExecuteReaderAsync();

        int count = 0;
        while (await reader.ReadAsync())
        {
            await using var insCmd = dst.CreateCommand();
            insCmd.Transaction = tx;
            insCmd.CommandText = @"
                INSERT INTO ""Expenses"" (""Id"", ""Date"", ""Category"", ""Amount"", ""PaidTo"", ""Notes"", ""CreatedAt"")
                VALUES (@Id, @Date, @Category, @Amount, @PaidTo, @Notes, @CreatedAt)
                ON CONFLICT (""Id"") DO NOTHING;";

            insCmd.Parameters.AddWithValue("Id", ParseInt(reader["Id"]));
            insCmd.Parameters.AddWithValue("Date", ParseDateTime(reader["Date"]));
            insCmd.Parameters.AddWithValue("Category", ParseString(reader["Category"]) ?? "Miscellaneous");
            insCmd.Parameters.AddWithValue("Amount", ParseDecimal(reader["Amount"]));
            insCmd.Parameters.AddWithValue("PaidTo", (object?)ParseString(reader["PaidTo"]) ?? DBNull.Value);
            insCmd.Parameters.AddWithValue("Notes", (object?)ParseString(reader["Notes"]) ?? DBNull.Value);
            insCmd.Parameters.AddWithValue("CreatedAt", ParseDateTime(reader["CreatedAt"]));

            await insCmd.ExecuteNonQueryAsync();
            count++;
        }
        Console.WriteLine($"  -> Migrated {count} Expenses records.");
    }
}
