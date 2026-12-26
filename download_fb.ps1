param(
    [string]$Url,
    [string]$Tag,
    [switch]$NoOpen
)

$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
Set-Location $ScriptDir

# Auto-install dependencies on first run if missing
if (-not (Get-Command python -ErrorAction SilentlyContinue)) {
    Write-Host "Python not found. Please install Python 3 first: https://www.python.org/downloads/" -ForegroundColor Red
    exit 1
}

python -m gallery_dl --version *> $null
if ($LASTEXITCODE -ne 0) {
    Write-Host "First-time setup: Installing required packages..." -ForegroundColor Cyan
    python -m pip install --quiet -r (Join-Path $ScriptDir "requirements.txt")
    if ($LASTEXITCODE -ne 0) {
        Write-Host "Auto-install failed. Please check your internet connection." -ForegroundColor Red
        exit 1
    }
    Write-Host "Setup complete!" -ForegroundColor Green
}

$UrlsFile = Join-Path $ScriptDir "urls.txt"

function Resolve-FbUrl([string]$InputUrl) {
    $u = $InputUrl.Trim()
    if (-not $u) { return $u }
    if ($u -match "facebook\.com/share/") {
        Write-Host "Resolving Facebook share link..." -ForegroundColor Cyan
        $resolved = python -c "import requests, sys, urllib.parse as up; r = requests.get(sys.argv[1], allow_redirects=True, headers={'User-Agent': 'Mozilla/5.0'}, timeout=15); p = up.urlparse(r.url); q = up.parse_qs(p.query); clean_q = {k: v for k, v in q.items() if k not in ('rdid', 'share_url')}; print(up.urlunparse(p._replace(query=up.urlencode(clean_q, doseq=True))))" $u 2>$null
        if ($LASTEXITCODE -eq 0 -and $resolved) {
            Write-Host "Resolved -> $resolved" -ForegroundColor DarkCyan
            return $resolved.Trim()
        }
    }
    return $u
}

function Get-NormalizedFolderName([string]$ResolvedUrl, [string]$TagValue = "") {
    $cleanTag = ($TagValue.ToLower() -replace '[^a-z0-9_-]+', '_').Trim('_')
    $name = python -c "
import re, sys, datetime, urllib.parse as up
u = sys.argv[1]
p = up.urlparse(u)
q = up.parse_qs(p.query)
parts = [x for x in p.path.split('/') if x]

def clean_user(s):
    # Remove trailing numeric suffixes like '.94' or '_94' unless the whole name is digits
    s = re.sub(r'[._-]+\d+$', '', s)
    s = re.sub(r'[^A-Za-z0-9_-]+', '_', s).strip('_').lower()
    return s

user = ''
if 'posts' in parts:
    idx = parts.index('posts')
    if idx > 0: user = clean_user(parts[idx-1])
elif 'videos' in parts:
    idx = parts.index('videos')
    if idx > 0: user = clean_user(parts[idx-1])
elif 'id' in q:
    user = 'fb_' + re.sub(r'\D+', '', q['id'][0])
elif parts:
    user = clean_user(parts[0])

if user in ('share', 'photo', 'photo_php', 'permalink_php', 'watch', 'groups', 'profile_php'):
    user = ''

if not user:
    user = 'fb_post_' + datetime.datetime.now().strftime('%Y%m%d_%H%M%S')
print(user[:40])
" $ResolvedUrl 2>$null

    $baseName = if ($LASTEXITCODE -eq 0 -and $name) { $name.Trim() } else { "fb_post_$(Get-Date -Format 'yyyyMMdd_HHmmss')" }
    if ($cleanTag) {
        $baseName = "${baseName}_${cleanTag}".Substring(0, [Math]::Min(60, "${baseName}_${cleanTag}".Length))
    }

    # Avoid overwriting an existing non-empty folder from another post
    $candidate = $baseName
    $suffix = 2
    while (Test-Path (Join-Path $ScriptDir "downloads\$candidate")) {
        $existingFiles = Get-ChildItem -Path (Join-Path $ScriptDir "downloads\$candidate") -File -ErrorAction SilentlyContinue
        if ($existingFiles.Count -eq 0) { break }
        $candidate = "${baseName}_${suffix}"
        $suffix++
    }
    return $candidate
}

function Invoke-FbDownload([string]$RawInput, [string]$ExplicitTag = "", [switch]$OpenFolder) {
    $TargetUrl = $RawInput.Trim()
    $TagToUse = $ExplicitTag

    if ($TargetUrl -match '^(https?://\S+?)\s*\|\s*(.+)$') {
        $TargetUrl = $Matches[1].Trim()
        if (-not $TagToUse) { $TagToUse = $Matches[2].Trim() }
    }

    $FinalUrl = Resolve-FbUrl $TargetUrl
    $AutoFolder = Get-NormalizedFolderName $FinalUrl $TagToUse
    $OutDir = Join-Path $ScriptDir "downloads\$AutoFolder"

    Write-Host "Folder -> $AutoFolder" -ForegroundColor Cyan

    $FastScript = Join-Path $ScriptDir "fast_download.py"
    $ConfPath = Join-Path $ScriptDir "gallery-dl.conf"
    $CookiesTxt = Join-Path $ScriptDir "cookies.txt"

    $BaseArgs = @($FastScript, "--url", $FinalUrl, "--out-dir", $OutDir, "--config", $ConfPath)

    if (Test-Path $CookiesTxt) {
        python @($BaseArgs + @("--cookies", $CookiesTxt))
    } else {
        python @BaseArgs
        if ($LASTEXITCODE -ne 0) {
            Write-Host "`nLogin may be required for this post, retrying with Chrome cookies..." -ForegroundColor Yellow
            python @($BaseArgs + @("--cookies-from-browser", "chrome"))
        }
    }

    if ($LASTEXITCODE -eq 0 -and $OpenFolder -and (Test-Path $OutDir)) {
        Start-Process explorer.exe $OutDir
    }

    if ($LASTEXITCODE -ne 0) {
        Write-Host "`n[Tip] If you get a login or cookie error:" -ForegroundColor Yellow
        Write-Host "1. Export your Facebook cookies using the 'Get cookies.txt LOCALLY' Chrome extension."
        Write-Host "2. Save the file as '$CookiesTxt' and run again."
    }
}

if (-not $Url) {
    Write-Host "1) Paste a Facebook post or share URL" -ForegroundColor Cyan
    Write-Host "2) Or type 'batch' to download all URLs from urls.txt" -ForegroundColor Cyan
    $Url = Read-Host "`nEnter URL or 'batch'"
}

if (-not $Url) {
    Write-Host "No URL provided. Exiting." -ForegroundColor Red
    exit 1
}

$IsBatch = ($Url.Trim().ToLower() -eq "batch")
if ($IsBatch) {
    if (-not (Test-Path $UrlsFile)) {
        New-Item -ItemType File -Path $UrlsFile -Force | Out-Null
        Write-Host "Created '$UrlsFile'. Add one Facebook URL per line and run again." -ForegroundColor Yellow
        exit 0
    }
    $lines = Get-Content $UrlsFile | Where-Object { $_.Trim() -ne "" -and -not $_.Trim().StartsWith("#") }
    Write-Host "`nStarting batch download ($($lines.Count) posts)..." -ForegroundColor Green
    foreach ($line in $lines) {
        Write-Host "`n----------------------------------------" -ForegroundColor DarkGray
        Invoke-FbDownload $line
    }
    if (-not $NoOpen -and (Test-Path (Join-Path $ScriptDir "downloads"))) {
        Start-Process explorer.exe (Join-Path $ScriptDir "downloads")
    }
} else {
    Write-Host "`nStarting download..." -ForegroundColor Green
    Invoke-FbDownload $Url $Tag -OpenFolder:(-not $NoOpen)
}

Write-Host "`nDownloads folder: $ScriptDir\downloads" -ForegroundColor Cyan
