param([string]$UrlsJson, [string]$DownloadDir, [string]$OutJson, [int]$PerPlace = 3, [int]$MaxW = 640)
Add-Type -AssemblyName System.Drawing
$ErrorActionPreference = 'Continue'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
New-Item -ItemType Directory -Force $DownloadDir | Out-Null
$map = Get-Content $UrlsJson -Raw -Encoding UTF8 | ConvertFrom-Json
$codec = [System.Drawing.Imaging.ImageCodecInfo]::GetImageEncoders() | Where-Object { $_.MimeType -eq 'image/jpeg' }
$ep = New-Object System.Drawing.Imaging.EncoderParameters 1
$ep.Param[0] = New-Object System.Drawing.Imaging.EncoderParameter ([System.Drawing.Imaging.Encoder]::Quality), 72L
$result = [ordered]@{}
foreach ($p in $map.PSObject.Properties) {
  $key = $p.Name; $list = @(); $i = 0
  foreach ($u in $p.Value) {
    if ($list.Count -ge $PerPlace) { break }
    $i++
    $f = Join-Path $DownloadDir "$key-$i.bin"
    try {
      Invoke-WebRequest -Uri $u -OutFile $f -UseBasicParsing -TimeoutSec 20 -UserAgent 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 Chrome/120 Safari/537.36' -ErrorAction Stop
      $img = [System.Drawing.Image]::FromFile($f)
      $w = [Math]::Min($MaxW, $img.Width); $h = [int]($img.Height * $w / $img.Width)
      $bmp = New-Object System.Drawing.Bitmap $w, $h
      $g = [System.Drawing.Graphics]::FromImage($bmp)
      $g.InterpolationMode = 'HighQualityBicubic'; $g.DrawImage($img, 0, 0, $w, $h)
      $ms = New-Object System.IO.MemoryStream
      $bmp.Save($ms, $codec, $ep)
      $list += 'data:image/jpeg;base64,' + [Convert]::ToBase64String($ms.ToArray())
      $g.Dispose(); $bmp.Dispose(); $img.Dispose(); $ms.Dispose()
    } catch { Write-Output "skip $key #$i : $($_.Exception.Message)" }
  }
  $result[$key] = $list
  Write-Output "$key : $($list.Count) photos"
}
$result | ConvertTo-Json -Depth 3 -Compress | Set-Content -Path $OutJson -Encoding UTF8
