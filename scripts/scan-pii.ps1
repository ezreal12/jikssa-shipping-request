param(
  [string]$Root = (Split-Path -Parent $PSScriptRoot)
)

# Scan repository files for personal-data patterns before publishing.
# This script intentionally contains only generic patterns, no real values.

$patterns = @(
  @{ Name = 'phone (dashed)';   Regex = '\b0\d{1,2}-\d{3,4}-\d{4}\b' },
  @{ Name = 'mobile (11digits)'; Regex = '(?<!\d)01\d{9}(?!\d)' },
  @{ Name = 'customs code';      Regex = '\bP\d{12}\b' },
  @{ Name = 'mailbox number';    Regex = '#?JS_[A-Za-z]?\d{4,}' }
)

$exts = @('.md', '.ps1', '.json', '.txt', '.yml', '.yaml')
$files = Get-ChildItem -Path $Root -Recurse -File | Where-Object {
  $_.Extension -in $exts -and
  $_.FullName -notmatch '\\node_modules\\' -and
  $_.FullName -ne $PSCommandPath
}

$hits = 0
foreach ($f in $files) {
  $text = Get-Content -LiteralPath $f.FullName -Raw -ErrorAction SilentlyContinue
  if ($null -eq $text) { continue }
  foreach ($p in $patterns) {
    $m = [regex]::Matches($text, $p.Regex)
    if ($m.Count -gt 0) {
      $hits += $m.Count
      Write-Output ("HIT [{0}] {1}" -f $p.Name, $f.FullName)
    }
  }
}

if ($hits -eq 0) {
  Write-Output 'OK: no PII patterns found'
} else {
  Write-Output ("TOTAL HITS: {0}" -f $hits)
  exit 1
}
