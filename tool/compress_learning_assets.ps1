param(
  [switch]$DeleteOriginals,
  [int]$WordPhraseJobs = 4
)

$ErrorActionPreference = 'Stop'

$repoRoot = Split-Path -Parent $PSScriptRoot
$ffmpegPath = (Get-Command ffmpeg -ErrorAction Stop).Source

function Convert-AnimationFiles {
  param(
    [string[]]$Files,
    [string]$VideoFilter,
    [bool]$DeleteSource = $false
  )

  foreach ($path in $Files) {
    $outputPath = [System.IO.Path]::ChangeExtension($path, '.webp')
    & $ffmpegPath `
      -loglevel error `
      -y `
      -i $path `
      -vf $VideoFilter `
      -loop 0 `
      -quality 55 `
      -compression_level 4 `
      $outputPath

    if ($LASTEXITCODE -ne 0) {
      throw "ffmpeg failed for $path"
    }

    if ($DeleteSource) {
      Remove-Item -LiteralPath $path -Force
    }
  }
}

$letters = Get-ChildItem `
  -LiteralPath (Join-Path $repoRoot 'lib\learnscreens\Letters\videos') `
  -Filter *.gif `
  -File |
  Sort-Object Name |
  ForEach-Object FullName

$numbers = Get-ChildItem `
  -LiteralPath (Join-Path $repoRoot 'lib\learnscreens\numbers\videos') `
  -Filter *.gif `
  -File |
  Sort-Object Name |
  ForEach-Object FullName

$wordPhrases = Get-ChildItem `
  -LiteralPath (Join-Path $repoRoot 'lib\learnscreens\word&phrases') `
  -Filter *.gif `
  -File |
  Sort-Object Name |
  ForEach-Object FullName

Convert-AnimationFiles `
  -Files $letters `
  -VideoFilter "fps=15,scale='min(360,iw)':-2:flags=lanczos" `
  -DeleteSource $DeleteOriginals.IsPresent

Convert-AnimationFiles `
  -Files $numbers `
  -VideoFilter "fps=15,scale='min(360,iw)':-2:flags=lanczos" `
  -DeleteSource $DeleteOriginals.IsPresent

$parallelJobCount = [Math]::Max(1, [Math]::Min($WordPhraseJobs, 8))
$chunks = @()
for ($i = 0; $i -lt $parallelJobCount; $i++) {
  $chunks += ,@()
}

for ($i = 0; $i -lt $wordPhrases.Count; $i++) {
  $bucket = $i % $parallelJobCount
  $chunks[$bucket] += $wordPhrases[$i]
}

$jobs = @()
foreach ($chunk in $chunks) {
  if ($chunk.Count -eq 0) {
    continue
  }

  $jobs += Start-Job -ScriptBlock {
    param($ffmpeg, $files, $deleteSource)

    foreach ($path in $files) {
      $outputPath = [System.IO.Path]::ChangeExtension($path, '.webp')
      & $ffmpeg `
        -loglevel error `
        -y `
        -i $path `
        -vf "fps=15,scale='min(480,iw)':-2:flags=lanczos" `
        -loop 0 `
        -quality 55 `
        -compression_level 4 `
        $outputPath

      if ($LASTEXITCODE -ne 0) {
        throw "ffmpeg failed for $path"
      }

      if ($deleteSource) {
        Remove-Item -LiteralPath $path -Force
      }
    }
  } -ArgumentList $ffmpegPath, $chunk, $DeleteOriginals.IsPresent
}

if ($jobs.Count -gt 0) {
  Wait-Job -Job $jobs | Out-Null

  foreach ($job in $jobs) {
    Receive-Job -Job $job -ErrorAction Stop | Out-Null
    if ($job.State -ne 'Completed') {
      throw "A conversion job ended in state $($job.State)."
    }
  }

  Remove-Job -Job $jobs | Out-Null
}

Write-Host 'Learning animation conversion completed.'
