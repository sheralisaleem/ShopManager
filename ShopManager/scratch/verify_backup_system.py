import urllib.request
import os
import sqlite3

BASE_URL = "http://localhost:5000"

def test_backup_page():
    print("Testing GET /backup...")
    req = urllib.request.Request(f"{BASE_URL}/backup")
    with urllib.request.urlopen(req) as resp:
        assert resp.status == 200, f"Expected 200, got {resp.status}"
        body = resp.read().decode('utf-8')
        assert "DATABASE BACKUP &amp; DISASTER RECOVERY" in body or "DATABASE BACKUP & DISASTER RECOVERY" in body, "Header missing"
        assert "Crash Protection Active" in body, "Badge missing"
        assert "1-Click Safety Download" in body, "Download button missing"
        assert "Saved Backup Snapshots" in body, "Table missing"
        assert "Daily_AutoBackup" in body, "Daily auto backup not found in table"
        print("  -> /backup rendered successfully with daily backup snapshot listed!")

def test_instant_download():
    print("Testing GET /api/backup/instant-download...")
    req = urllib.request.Request(f"{BASE_URL}/api/backup/instant-download")
    with urllib.request.urlopen(req) as resp:
        assert resp.status == 200, f"Expected 200, got {resp.status}"
        content_type = resp.headers.get("Content-Type")
        assert "application/x-sqlite3" in content_type, f"Expected sqlite3 content type, got {content_type}"
        data = resp.read()
        assert len(data) > 50000, f"Downloaded DB unexpectedly small: {len(data)} bytes"
        # Check SQLite header
        assert data[:16] == b"SQLite format 3\x00", "Invalid SQLite header!"
        print(f"  -> Instant safety download succeeded! Size: {len(data)} bytes, valid SQLite magic header.")

        # Save to temp file and verify schema/records
        temp_path = "Backups/test_instant_verify.db"
        with open(temp_path, "wb") as f:
            f.write(data)
        
        conn = sqlite3.connect(temp_path)
        c = conn.cursor()
        c.execute("SELECT COUNT(*) FROM Invoices")
        inv_cnt = c.fetchone()[0]
        c.execute("SELECT COUNT(*) FROM Customers")
        cust_cnt = c.fetchone()[0]
        c.execute("SELECT COUNT(*) FROM Products")
        prod_cnt = c.fetchone()[0]
        print(f"  -> Verified snapshot data integrity: {inv_cnt} Invoices, {cust_cnt} Customers, {prod_cnt} Products.")
        conn.close()
        os.remove(temp_path)

def test_file_download_endpoint():
    print("Testing GET /api/backup/download/{fileName}...")
    # Find a backup file in Backups/
    files = [f for f in os.listdir("Backups") if f.endswith(".db")]
    assert len(files) > 0, "No backup files found in Backups/"
    target = files[0]
    print(f"  Downloading: {target}")

    req = urllib.request.Request(f"{BASE_URL}/api/backup/download/{target}")
    with urllib.request.urlopen(req) as resp:
        assert resp.status == 200, f"Expected 200, got {resp.status}"
        data = resp.read()
        assert data[:16] == b"SQLite format 3\x00", "Invalid SQLite header in downloaded file"
        print(f"  -> Direct file download succeeded! Size: {len(data)} bytes.")

def test_settings_card():
    print("Testing GET /settings for Backup card...")
    req = urllib.request.Request(f"{BASE_URL}/settings")
    with urllib.request.urlopen(req) as resp:
        assert resp.status == 200, f"Expected 200, got {resp.status}"
        body = resp.read().decode('utf-8')
        assert "Database Safety &amp; Backup" in body or "Database Safety & Backup" in body, "Backup card missing from settings"
        assert "/backup" in body, "Link to /backup missing from settings"
        print("  -> /settings contains Database Safety & Backup card and navigation link.")

if __name__ == "__main__":
    test_backup_page()
    test_instant_download()
    test_file_download_endpoint()
    test_settings_card()
    print("\nALL BACKUP & DISASTER RECOVERY TESTS PASSED 100%!")
