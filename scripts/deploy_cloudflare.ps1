param(
  [ValidateSet("all", "backend", "customer", "technician", "admin")]
  [string]$Target = "all",
  [switch]$SkipTests,
  [switch]$DryRun
)

$ErrorActionPreference = "Stop"
$Root = Split-Path -Parent $PSScriptRoot
Set-Location $Root

Write-Host "==> Verifying Wrangler CLI authentication..." -ForegroundColor Cyan
npx --yes wrangler@4.101.0 whoami
if ($LASTEXITCODE -ne 0) {
  throw "Wrangler is not logged in. Run: wrangler login"
}

function Invoke-Checked([string]$Label, [scriptblock]$Block) {
  Write-Host "`n==> $Label" -ForegroundColor Yellow
  & $Block
  if ($LASTEXITCODE -ne 0) {
    throw "Step failed ($LASTEXITCODE): $Label"
  }
}

if ($Target -in @("all", "backend")) {
  Invoke-Checked "Backend: Prisma validate + generate + tsc" {
    Push-Location backend
    try {
      npx prisma validate; if ($LASTEXITCODE -ne 0) { return }
      npx prisma generate; if ($LASTEXITCODE -ne 0) { return }
      npm run build
    } finally {
      Pop-Location
    }
  }

  Invoke-Checked "Backend: Worker bundle dry-run" {
    Push-Location backend
    try {
      npx --yes wrangler@4.101.0 deploy --dry-run --outdir dist-dry
      Remove-Item -Recurse -Force dist-dry -ErrorAction SilentlyContinue
    } finally {
      Pop-Location
    }
  }

  if (-not $DryRun) {
    Invoke-Checked "Backend: Deploy Cloudflare Worker (kaptonlab-api)" {
      Push-Location backend
      try { npx --yes wrangler@4.101.0 deploy } finally { Pop-Location }
    }
  }
}

if ($Target -in @("all", "customer")) {
  if (-not $SkipTests) {
    Invoke-Checked "Customer: flutter analyze + test" {
      C:\flutter\bin\flutter.bat analyze --no-fatal-infos; if ($LASTEXITCODE -ne 0) { return }
      C:\flutter\bin\flutter.bat test --no-pub
    }
  }

  Invoke-Checked "Customer: Build Web (--wasm) & sync webapp/" {
    C:\flutter\bin\flutter.bat build web --release --wasm --base-href / --no-pub
    if ($LASTEXITCODE -ne 0) { return }
    robocopy build\web webapp /E /XD .vercel /XF vercel.json | Out-Null
    robocopy build\web webapp\dist /E /XD .vercel /XF vercel.json | Out-Null
    $global:LASTEXITCODE = 0
  }

  if (-not $DryRun) {
    Invoke-Checked "Customer: Deploy Cloudflare Pages (kaptonlab)" {
      npx --yes wrangler@4.101.0 pages deploy build\web --project-name=kaptonlab --branch=main --commit-dirty=true
    }
  }
}

if ($Target -in @("all", "technician")) {
  Invoke-Checked "Technician: analyze + build web" {
    Push-Location technician_app
    try {
      if (-not $SkipTests) {
        C:\flutter\bin\flutter.bat analyze --no-fatal-infos; if ($LASTEXITCODE -ne 0) { return }
      }
      C:\flutter\bin\flutter.bat build web --release --base-href / --no-pub
    } finally {
      Pop-Location
    }
  }

  if (-not $DryRun) {
    Invoke-Checked "Technician: Deploy Cloudflare Pages (kaptonlab-pro)" {
      npx --yes wrangler@4.101.0 pages deploy technician_app\build\web --project-name=kaptonlab-pro --branch=main --commit-dirty=true
    }
  }
}

if ($Target -in @("all", "admin")) {
  Invoke-Checked "Admin: analyze + build web" {
    Push-Location admin_app
    try {
      if (-not $SkipTests) {
        C:\flutter\bin\flutter.bat analyze --no-fatal-infos; if ($LASTEXITCODE -ne 0) { return }
      }
      C:\flutter\bin\flutter.bat build web --release --base-href / --no-pub
    } finally {
      Pop-Location
    }
  }

  if (-not $DryRun) {
    Invoke-Checked "Admin: Deploy Cloudflare Pages (kaptonlab-ops)" {
      npx --yes wrangler@4.101.0 pages deploy admin_app\build\web --project-name=kaptonlab-ops --branch=main --commit-dirty=true
    }
  }
}

if (-not $DryRun) {
  Invoke-Checked "Smoke Check: Live Cloudflare endpoints" {
    @'
const urls = [
  { url: "https://kaptonlab-api.akashhga.workers.dev/api/health", checkDb: true },
  { url: "https://kaptonlab.pages.dev/" },
  { url: "https://kaptonlab-pro.pages.dev/" },
  { url: "https://kaptonlab-ops.pages.dev/" },
];
for (const u of urls) {
  const r = await fetch(u.url, { signal: AbortSignal.timeout(20000) });
  if (!r.ok) throw new Error(`${u.url} returned ${r.status}`);
  if (u.checkDb) {
    const j = await r.json();
    if (j.db !== "connected") throw new Error(`DB not connected: ${JSON.stringify(j)}`);
    console.log("OK:", u.url, r.status, j.db, j.dbLatencyMs + "ms");
  } else {
    console.log("OK:", u.url, r.status, "XFO=" + r.headers.get("x-frame-options"));
  }
}
'@ | node --input-type=module
  }
}

Write-Host "`nAll requested Cloudflare CI/CD steps completed cleanly." -ForegroundColor Green
