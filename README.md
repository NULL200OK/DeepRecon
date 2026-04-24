# 🕸️ DeepRecon

**DeepRecon** is an advanced, modular reconnaissance script that automates the discovery of subdomains, live hosts, endpoints, and **JavaScript files** from a target domain.  
It blends passive enumeration, active crawling, and historical data sources into one clean pipeline — perfect for bug bounty hunters and security researchers who want deep visibility without the manual grind.

![Version](https://img.shields.io/badge/version-1.0-blue)
![Bash](https://img.shields.io/badge/made%20with-bash-1f425f.svg)
![License](https://img.shields.io/badge/license-MIT-green)
![PRs Welcome](https://img.shields.io/badge/PRs-welcome-brightgreen)

> **Author:** [@NULL200OK](https://github.com/NULL200OK)  
> **Inspired by:** The need for fast, thorough JS‑focused recon.

---

## ✨ Features

- 🔍 **Multi‑source subdomain enumeration** – `subfinder`, `assetfinder`, `crt.sh`, `chaos`.
- 🌐 **Live host probing** – `httpx` with status codes, titles, and tech detection.
- 🐾 **URL crawling** – `katana` (depth 3, JavaScript crawling, all file types).
- ⏳ **Historical URL collection** (optional `--deep` mode) – Wayback Machine (`waybackurls`) & Common Crawl (`gau`).
- 📜 **Enhanced JavaScript extraction** – finds `.js` files from URLs **and** by scraping `<script>` tags directly from live pages.
- 🗂️ **Automatic categorisation** – API endpoints, admin panels, upload endpoints, and more.
- 🧹 **Deduplication everywhere** – uses `anew` to keep output clean.
- ⚡ **Parallel execution** – fast; you control thread count.
- 📁 **Structured output** – per‑domain folders, ready for manual review or piping into `nuclei` / `dalfox` / `trufflehog`.

---

## 🧰 Prerequisites

Install the following tools before running DeepRecon. On Kali Linux or any Go‑ready system, use the commands below.

| Tool | Required | Install |
|------|----------|---------|
| `subfinder` | ✅ | `go install -v github.com/projectdiscovery/subfinder/v2/cmd/subfinder@latest` |
| `assetfinder` | ✅ | `go install -v github.com/tomnomnom/assetfinder@latest` |
| `jq` | ✅ | `sudo apt install jq` |
| `anew` | ✅ | `go install -v github.com/tomnomnom/anew@latest` |
| `httpx` | ✅ | `go install -v github.com/projectdiscovery/httpx/cmd/httpx@latest` |
| `katana` | ✅ | `go install -v github.com/projectdiscovery/katana/cmd/katana@latest` |
| `waybackurls` | ✅ (--deep) | `go install -v github.com/tomnomnom/waybackurls@latest` |
| `gau` | ✅ (--deep) | `go install -v github.com/lc/gau/v2/cmd/gau@latest` |
| `chaos` | ⚪️ optional | `go install -v github.com/projectdiscovery/chaos-client/cmd/chaos@latest` |

> 💡 Make sure your `$GOPATH/bin` or `$HOME/go/bin` is in your `PATH`.  
> For `chaos`, you’ll need an API key – if missing, the script simply skips it.

---

## 📥 Installation

```bash
# Clone the repo
git clone https://github.com/NULL200OK/DeepRecon.git
cd DeepRecon

# Make the script executable
chmod +x deep-recon.sh
 ```
# 🚀 Usage
```bash
./deep-recon.sh -d example.com [--deep] [--fast]

./deep-recon.sh -l domains.txt --deep -o my_scan

# Examples

./deep-recon.sh -d tesla.com

./deep-recon.sh -d tesla.com --deep

./deep-recon.sh -l bug_bounty_scope.txt --deep -o mass_recon
```
# Output Structure
```bash
deep_recon_20250424_153000/
└── example.com/
    ├── subs.tmp               # Unique subdomains
    ├── alive.full             # httpx output with status, title, tech
    ├── alive.txt              # Live hosts only (200,301,302,403)
    ├── urls.raw               # All collected URLs
    ├── js_urls_all.txt        # JavaScript file URLs
    ├── interesting.txt        # API, .json, .xml, .env, .config...
    ├── admin_panels.txt       # admin, login, dashboard, etc.

    └── upload_endpoints.txt   # upload, file, download, media
```
# 🔗 Next Steps (Post‑Recon)
```bash
# Find live JavaScript files and run secret scanning
cat deep_recon_*/example.com/js_urls_all.txt | subjs | httpx -silent | tee live_js.txt
# Then use trufflehog or nuclei:
trufflehog filesystem live_js.txt

# Run Nuclei on alive hosts
nuclei -l deep_recon_*/example.com/alive.txt -t ~/nuclei-templates

# Scan for XSS with Dalfox
dalfox file deep_recon_*/example.com/urls.raw

# Check admin panels manually
cat deep_recon_*/example.com/admin_panels.txt
```
# 🧑‍💻 Contributing
Pull requests are welcome! If you add a new source or feature, please keep the code clean and update the dependency check when necessary.

Fork the repository

Create a branch (git checkout -b feature/NewSource)

Commit your changes (git commit -m 'Add AlienVault OTX source')

Push to the branch (git push origin feature/NewSource)

Open a Pull Request
# 📄 License
MIT – see LICENSE.

TL;DR: do whatever you want, just keep the credit.
# 🌟 Star History
If you find DeepRecon useful, a ⭐ on the repo means the world!
