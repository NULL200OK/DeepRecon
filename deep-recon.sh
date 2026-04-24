#!/usr/bin/env bash
# Advanced Recon Script with Deep JavaScript Collection
# Usage: ./deep-recon.sh -d example.com [--deep] [--fast]
#        ./deep-recon.sh -l domains.txt [--deep]

set -euo pipefail

# --- Configuration ---
THREADS=50
RESOLVERS="$HOME/tools/resolvers.txt"
OUTPUT_BASE="deep_recon"
TIMESTAMP=$(date +%Y%m%d_%H%M%S)
DEEP_MODE=false
FAST_MODE=false

# --- Colors ---
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

# --- Usage ---
usage() {
    cat << EOF
Usage: $0 [OPTIONS] <domain>
       $0 -l <domains.txt> [OPTIONS]

Advanced Recon with Comprehensive JavaScript Discovery.

OPTIONS:
    -d, --domain      Single target domain
    -l, --list        File containing list of domains (one per line)
    -o, --output      Output directory (default: deep_recon_TIMESTAMP)
    --deep            Enable deep JS collection (Wayback + GAU + OTX) [slower but thorough]
    --fast            Fast mode: skip historical JS sources (only Katana crawl)
    -h, --help        Show this help

REQUIRED TOOLS:
    subfinder, assetfinder, jq, anew, httpx, katana, waybackurls, gau
    (Optional: chaos, trufflehog, subjs for post-processing)

EXAMPLES:
    $0 -d example.com --deep          # Full recon with historical JS
    $0 -l targets.txt --fast          # Quick scan on multiple domains
EOF
    exit 0
}

# --- Dependency Check ---
check_deps() {
    local missing=()
    local required=("subfinder" "assetfinder" "jq" "anew" "httpx" "katana")
    
    # Add deep mode dependencies
    if [[ "$DEEP_MODE" == true ]]; then
        required+=("waybackurls" "gau")
    fi
    
    for tool in "${required[@]}"; do
        if ! command -v "$tool" &> /dev/null; then
            missing+=("$tool")
        fi
    done
    
    if [[ ${#missing[@]} -gt 0 ]]; then
        echo -e "${RED}[!] Missing required tools: ${missing[*]}${NC}"
        exit 1
    fi
    
    # Optional tools
    if command -v chaos &> /dev/null; then
        CHAOS_AVAILABLE=true
    else
        CHAOS_AVAILABLE=false
        echo -e "${YELLOW}[*] Chaos not found - skipping${NC}"
    fi
}

# --- Process a single domain ---
process_domain() {
    local domain="$1"
    local outdir="$OUTPUT_BASE/$domain"
    mkdir -p "$outdir"

    echo -e "${GREEN}[+] Processing: $domain${NC}"
    echo "[*] Mode: $([ "$DEEP_MODE" == true ] && echo "Deep (historical JS)" || echo "Fast (crawl only)")"
    echo "[*] Output: $outdir"

    # ---------------------------
    # 1. Passive Subdomain Enumeration
    # ---------------------------
    echo -e "${BLUE}[1/4] Subdomain Enumeration${NC}"
    {
        subfinder -d "$domain" -silent &
        assetfinder --subs-only "$domain" &
        curl -s "https://crt.sh/?q=%25.$domain&output=json" | jq -r '.[].name_value' 2>/dev/null | sed 's/\*\.//g' &
        if [[ "$CHAOS_AVAILABLE" == true ]]; then
            chaos -d "$domain" -silent 2>/dev/null &
        fi
        wait
    } | anew "$outdir/subs.tmp" > /dev/null

    sub_count=$(wc -l < "$outdir/subs.tmp" | tr -d ' ')
    echo "    → Found $sub_count unique subdomains"

    # ---------------------------
    # 2. Alive Host Probing
    # ---------------------------
    echo -e "${BLUE}[2/4] Probing Alive Hosts${NC}"
    cat "$outdir/subs.tmp" | httpx -silent -threads "$THREADS" -status-code -title -tech-detect \
        -follow-redirects -no-color -o "$outdir/alive.full"

    grep -E '\[200|301|302|403' "$outdir/alive.full" | cut -d' ' -f1 > "$outdir/alive.txt"
    alive_count=$(wc -l < "$outdir/alive.txt" | tr -d ' ')
    echo "    → $alive_count hosts alive"

    # ---------------------------
    # 3. URL & Endpoint Discovery
    # ---------------------------
    echo -e "${BLUE}[3/4] Collecting URLs${NC}"
    
    # 3a. Katana crawl (always run)
    echo "    → Crawling with Katana (depth=3)..."
    cat "$outdir/alive.txt" | katana -silent -d 3 -jc -kf all -c "$THREADS" \
        | anew "$outdir/urls.raw" > /dev/null

    # 3b. Historical sources (if deep mode)
    if [[ "$DEEP_MODE" == true ]]; then
        echo "    → Fetching historical URLs from Wayback Machine..."
        cat "$outdir/alive.txt" | waybackurls 2>/dev/null | anew "$outdir/urls.raw" > /dev/null
        
        echo "    → Fetching URLs from Common Crawl (GAU)..."
        cat "$outdir/alive.txt" | gau --subs --threads "$THREADS" 2>/dev/null | anew "$outdir/urls.raw" > /dev/null
        
        # Optional: AlienVault OTX (uncomment if you want it)
        # echo "    → Fetching from AlienVault OTX..."
        # cat "$outdir/alive.txt" | while read url; do
        #     curl -s "https://otx.alienvault.com/api/v1/indicators/domain/$url/url_list?limit=500" \
        #         | jq -r '.url_list[].url' 2>/dev/null
        # done | anew "$outdir/urls.raw" > /dev/null
    fi

    url_count=$(wc -l < "$outdir/urls.raw" | tr -d ' ')
    echo "    → Total URLs collected: $url_count"

    # ---------------------------
    # 4. Enhanced JavaScript Extraction
    # ---------------------------
    echo -e "${BLUE}[4/4] Extracting JavaScript Files${NC}"
    
    # Extract all .js URLs (including those with query params)
    grep -E "\.js(\?|$)" "$outdir/urls.raw" | sort -u > "$outdir/js_urls_all.txt"
    
    # Additional extraction from live HTTP responses (optional but powerful)
    echo "    → Extracting JS from script tags in live pages..."
    cat "$outdir/alive.txt" | while read host; do
        curl -s -L "$host" | grep -oE 'src="[^"]*\.js[^"]*"' | sed 's/src="//;s/"$//' | while read js_path; do
            if [[ "$js_path" == http* ]]; then
                echo "$js_path"
            elif [[ "$js_path" == /* ]]; then
                echo "$host$js_path"
            else
                echo "$host/$js_path"
            fi
        done
    done 2>/dev/null | anew "$outdir/js_urls_all.txt" > /dev/null

    js_count=$(wc -l < "$outdir/js_urls_all.txt" | tr -d ' ')
    echo "    → Total JavaScript files: $js_count"

    # Categorize other interesting endpoints
    echo "    → Categorizing endpoints..."
    grep -E "api|\.json|\.xml|graphql|\.env|\.config|\.bak|\.sql" "$outdir/urls.raw" \
        | anew "$outdir/interesting.txt" > /dev/null
    grep -E "admin|login|dashboard|manage|internal" "$outdir/urls.raw" \
        | anew "$outdir/admin_panels.txt" > /dev/null
    grep -E "upload|file|download|image|media" "$outdir/urls.raw" \
        | anew "$outdir/upload_endpoints.txt" > /dev/null

    # ---------------------------
    # Summary
    # ---------------------------
    echo -e "${GREEN}[+] Recon complete for $domain${NC}"
    echo "    Subdomains:       $sub_count"
    echo "    Alive Hosts:      $alive_count"
    echo "    URLs Total:       $url_count"
    echo "    JavaScript Files: $js_count"
    echo "    Output:           $outdir/"
    echo ""
}

# --- Main ---
main() {
    local input_domain=""
    local input_list=""

    # Parse arguments
    while [[ $# -gt 0 ]]; do
        case $1 in
            -d|--domain)
                input_domain="$2"
                shift 2
                ;;
            -l|--list)
                input_list="$2"
                shift 2
                ;;
            -o|--output)
                OUTPUT_BASE="$2"
                shift 2
                ;;
            --deep)
                DEEP_MODE=true
                shift
                ;;
            --fast)
                FAST_MODE=true
                DEEP_MODE=false
                shift
                ;;
            -h|--help)
                usage
                ;;
            *)
                if [[ -z "$input_domain" ]]; then
                    input_domain="$1"
                    shift
                else
                    echo -e "${RED}[!] Unknown option: $1${NC}"
                    usage
                fi
                ;;
        esac
    done

    # Validate input
    if [[ -z "$input_domain" && -z "$input_list" ]]; then
        echo -e "${RED}[!] No target provided${NC}"
        usage
    fi

    # Set output directory with timestamp
    OUTPUT_BASE="${OUTPUT_BASE}_${TIMESTAMP}"
    mkdir -p "$OUTPUT_BASE"

    # Check dependencies based on mode
    check_deps

    # Process targets
    if [[ -n "$input_list" ]]; then
        if [[ ! -f "$input_list" ]]; then
            echo -e "${RED}[!] File not found: $input_list${NC}"
            exit 1
        fi
        echo -e "${GREEN}[*] Processing domains from: $input_list${NC}"
        while IFS= read -r domain || [[ -n "$domain" ]]; do
            [[ -z "$domain" || "$domain" =~ ^# ]] && continue
            process_domain "$domain"
        done < "$input_list"
    else
        process_domain "$input_domain"
    fi

    echo -e "${GREEN}[*] All scans finished. Master directory: $OUTPUT_BASE/${NC}"
    echo -e "${YELLOW}[*] Next steps:${NC}"
    echo "    - Run secret scanning on js_urls_all.txt:  cat $OUTPUT_BASE/*/js_urls_all.txt | subjs | httpx -silent | tee live_js.txt"
    echo "    - Run Nuclei on alive hosts:               nuclei -l $OUTPUT_BASE/*/alive.txt -t ~/nuclei-templates"
    echo "    - Check admin panels:                      cat $OUTPUT_BASE/*/admin_panels.txt"
}

# --- Run ---
main "$@"
