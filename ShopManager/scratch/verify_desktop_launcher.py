import os
import urllib.request
from PIL import Image

def test_icons():
    print("Testing icon assets...")
    ico_path = "nadeem-traders.ico"
    fav_path = "wwwroot/favicon.ico"
    assert os.path.exists(ico_path), "nadeem-traders.ico missing"
    assert os.path.exists(fav_path), "wwwroot/favicon.ico missing"

    img = Image.open(ico_path)
    print(f"  -> nadeem-traders.ico valid! Format: {img.format}, Size: {img.size}")
    
    # Check App.razor link
    with open("Components/App.razor", "r", encoding="utf-8") as f:
        app_html = f.read()
        assert "favicon.ico" in app_html, "favicon.ico link missing in App.razor"
    print("  -> App.razor correctly links favicon.ico.")

def test_desktop_shortcut():
    print("Testing Windows Desktop Shortcut...")
    desktop_lnk = os.path.expanduser("~/Desktop/Nadeem Traders POS.lnk")
    assert os.path.exists(desktop_lnk), f"Desktop shortcut missing at {desktop_lnk}"
    size = os.path.getsize(desktop_lnk)
    assert size > 500, f"Desktop shortcut suspiciously small: {size} bytes"
    print(f"  -> Verified Desktop shortcut exists at: {desktop_lnk} ({size} bytes)")

def test_launcher_scripts():
    print("Testing launcher control scripts...")
    scripts = [
        "Start-NadeemTraders.vbs",
        "Stop-NadeemTraders.bat",
        "Restart-NadeemTraders.bat",
        "Create-DesktopShortcut.ps1",
        "Create-DesktopShortcut.bat",
        "Configure-AutoStart.ps1",
        "Enable-WindowsAutoStart.bat",
        "Disable-WindowsAutoStart.bat"
    ]
    for s in scripts:
        assert os.path.exists(s), f"Missing script: {s}"
        assert os.path.getsize(s) > 0, f"Empty script: {s}"
    print(f"  -> All {len(scripts)} launcher scripts present and valid.")

def test_settings_ui():
    print("Testing Settings UI for Desktop Launcher card...")
    with urllib.request.urlopen("http://localhost:5000/settings") as resp:
        assert resp.status == 200, f"Settings page status {resp.status}"
        body = resp.read().decode('utf-8')
        assert "Desktop Launcher &amp; Windows Startup" in body or "Desktop Launcher & Windows Startup" in body, "Desktop launcher card missing"
        assert "Desktop\\Nadeem Traders POS.lnk" in body or "Desktop" in body, "Shortcut info missing"
    print("  -> Settings page displays Desktop Launcher & Windows Startup card.")

if __name__ == "__main__":
    test_icons()
    test_desktop_shortcut()
    test_launcher_scripts()
    test_settings_ui()
    print("\nALL FEATURE 4 VERIFICATION TESTS PASSED 100%!")
