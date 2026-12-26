param(
    [string]$Url
)

$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
Set-Location $ScriptDir

# Auto-install dependencies on first run if missing
if (-not (Get-Command python -ErrorAction SilentlyContinue)) {
    Write-Host "Python pawa jayni. Age Python 3 install korun: https://www.python.org/downloads/" -ForegroundColor Red
    exit 1
}

python -m gallery_dl --version *> $null
if ($LASTEXITCODE -ne 0) {
    Write-Host "First-time setup: Installing required packages..." -ForegroundColor Cyan
    python -m pip install --quiet -r (Join-Path $ScriptDir "requirements.txt")
    if ($LASTEXITCODE -ne 0) {
        Write-Host "Auto-install failed. Internet connection check korun." -ForegroundColor Red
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

function Get-NormalizedFolderName([string]$ResolvedUrl) {
    $name = python -c "
import re, sys, datetime, urllib.parse as up
u = sys.argv[1]
p = up.urlparse(u)
q = up.parse_qs(p.query)
parts = [x for x in p.path.split('/') if x]
def slug(s):
    s = re.sub(r'[^A-Za-z0-9_-]+', '_', s).strip('_')
    return s

user = ''
post_id = ''
if 'posts' in parts:
    idx = parts.index('posts')
    if idx > 0: user = slug(parts[idx-1])
    if idx + 1 < len(parts): post_id = slug(parts[idx+1])[:16]
elif 'videos' in parts:
    idx = parts.index('videos')
    if idx > 0: user = slug(parts[idx-1])
    if idx + 1 < len(parts): post_id = slug(parts[idx+1])[:16]
elif 'set' in q:
    post_id = slug(q['set'][0])[:24]
elif 'fbid' in q:
    post_id = slug(q['fbid'][0])[:24]
elif 'story_fbid' in q:
    post_id = slug(q['story_fbid'][0])[:24]
    if 'id' in q: user = slug(q['id'][0])
elif parts:
    user = slug(parts[0])
    if len(parts) > 1: post_id = slug(parts[-1])[:16]

if user in ('share', 'photo', 'photo_php', 'permalink_php', 'watch', 'groups'):
    user = ''

combined = '_'.join([x for x in (user, post_id) if x]).lower()
if not combined:
    combined = 'fb_post_' + datetime.datetime.now().strftime('%Y%m%d_%H%M%S')
print(combined[:60])
" $ResolvedUrl 2>$null

    if ($LASTEXITCODE -eq 0 -and $name) {
        return $name.Trim()
    }
    return "fb_post_$(Get-Date -Format 'yyyyMMdd_HHmmss')"
}

function Invoke-FbDownload([string]$TargetUrl) {
    $FinalUrl = Resolve-FbUrl $TargetUrl
    $AutoFolder = Get-NormalizedFolderName $FinalUrl
    $OutDir = Join-Path $ScriptDir "downloads\$AutoFolder"

    Write-Host "Auto Folder -> $AutoFolder" -ForegroundColor Cyan

    $BaseArgs = @("-m", "gallery_dl", "--config", "$ScriptDir\gallery-dl.conf", "-D", $OutDir)
    $CookiesTxt = Join-Path $ScriptDir "cookies.txt"

    if (Test-Path $CookiesTxt) {
        python @($BaseArgs + @("--cookies", $CookiesTxt, $FinalUrl))
    } else {
        python @($BaseArgs + @($FinalUrl))
        if ($LASTEXITCODE -ne 0) {
            Write-Host "`nPublic download-e login lagte pare, Chrome cookies diye try korchi..." -ForegroundColor Yellow
            python @($BaseArgs + @("--cookies-from-browser", "chrome", $FinalUrl))
        }
    }

    if ($LASTEXITCODE -ne 0) {
        Write-Host "`n[Tip] Jodi login/cookie error dey:" -ForegroundColor Yellow
        Write-Host "1. Chrome extension 'Get cookies.txt LOCALLY' diye Facebook-er cookies.txt export korun."
        Write-Host "2. File-ti '$CookiesTxt' hisebe save korun, tarpor abar run korun."
    }
}

if (-not $Url) {
    Write-Host "1) Ekta Facebook URL paste korun" -ForegroundColor Cyan
    Write-Host "2) Athoba 'batch' likhe Enter din (urls.txt theke sob link ek sathe download hobe)" -ForegroundColor Cyan
    $Url = Read-Host "`nURL ba 'batch'"
}

if (-not $Url) {
    Write-Host "Kichu deya hoyni. Exit korchi." -ForegroundColor Red
    exit 1
}

$IsBatch = ($Url.Trim().ToLower() -eq "batch")
if ($IsBatch) {
    if (-not (Test-Path $UrlsFile)) {
        New-Item -ItemType File -Path $UrlsFile -Force | Out-Null
        Write-Host "Notun '$UrlsFile' toiri kora hoyeche. Oikhane protiti line-e Facebook URL rekhe abar run korun." -ForegroundColor Yellow
        exit 0
    }
    $lines = Get-Content $UrlsFile | Where-Object { $_.Trim() -ne "" -and -not $_.Trim().StartsWith("#") }
    Write-Host "`nBatch download shuru hocche ($($lines.Count) ti post)..." -ForegroundColor Green
    foreach ($line in $lines) {
        Write-Host "`n----------------------------------------" -ForegroundColor DarkGray
        Invoke-FbDownload $line
    }
} else {
    Write-Host "`nSuperfast download shuru hocche..." -ForegroundColor Green
    Invoke-FbDownload $Url
}

Write-Host "`nDownloads folder: $ScriptDir\downloads" -ForegroundColor Cyan
