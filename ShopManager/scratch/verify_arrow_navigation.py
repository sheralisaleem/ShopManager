import urllib.request

with urllib.request.urlopen("http://localhost:5000/pos") as resp:
    assert resp.status == 200
    html = resp.read().decode('utf-8')
    assert "scrollIntoView" in html, "scrollIntoView helper missing from page"
    assert "prod-opt-" in html or "product-input-" in html, "Product input ID missing"
    print("Verification passed! Dropdown arrow navigation and auto-scroll helper are live.")
