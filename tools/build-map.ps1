param([string]$PointsJson, [string]$DaysJson, [string]$OutSvg, [string]$OutLegsJson, [string]$CacheDir, [double]$PxPerKm = 26, [switch]$Pins)
# DaysJson: [{ "name":"Day 1", "color":"#7cc493", "route":["a","b",...], "inbound":"bkk>farmvillage", "outbound":"" }]
# Points: { key: { "lat":.., "lng":.., "label":"..", "dx":8, "dy":4, "anchor":"start" } }
$ErrorActionPreference = 'Stop'
New-Item -ItemType Directory -Force $CacheDir | Out-Null
$P = Get-Content $PointsJson -Raw -Encoding UTF8 | ConvertFrom-Json
$Days = @(); foreach ($dd in (Get-Content $DaysJson -Raw -Encoding UTF8 | ConvertFrom-Json)) { $Days += $dd }
$inv = [Globalization.CultureInfo]::InvariantCulture
$unit = [string][char]0x0E01 + [char]0x0E21 + "."
function Get-Leg($a, $b) {
  $f = Join-Path $CacheDir "$a`_$b.json"
  if (-not (Test-Path $f)) {
    $A = $P.$a; $B = $P.$b
    $url = "https://router.project-osrm.org/route/v1/driving/$($A.lng.ToString($inv)),$($A.lat.ToString($inv));$($B.lng.ToString($inv)),$($B.lat.ToString($inv))?overview=full&geometries=geojson"
    $r = Invoke-RestMethod -Uri $url -TimeoutSec 30 -UserAgent 'trip-planner-script'
    $o = @{ km = [Math]::Round($r.routes[0].distance / 1000, 1); min = [Math]::Round($r.routes[0].duration / 60); coords = $r.routes[0].geometry.coordinates }
    $o | ConvertTo-Json -Depth 5 -Compress | Set-Content $f -Encoding UTF8
    Start-Sleep -Milliseconds 400
  }
  Get-Content $f -Raw -Encoding UTF8 | ConvertFrom-Json
}
# collect legs
$legs = @()
foreach ($d in $Days) { for ($i = 0; $i -lt $d.route.Count - 1; $i++) { $legs += [pscustomobject]@{ day = $d.name; color = $d.color; a = $d.route[$i]; b = $d.route[$i+1] } } }
foreach ($l in $legs) { $g = Get-Leg $l.a $l.b; $l | Add-Member km $g.km; $l | Add-Member min $g.min; $l | Add-Member coords $g.coords }
# bounds (only points used in routes)
$keys = $legs | ForEach-Object { $_.a; $_.b } | Select-Object -Unique
$lats = @(); $lngs = @()
foreach ($k in $keys) { $lats += $P.$k.lat; $lngs += $P.$k.lng }
foreach ($l in $legs) { foreach ($c in $l.coords) { $lngs += $c[0]; $lats += $c[1] } }
$minLat = ($lats | Measure-Object -Minimum).Minimum; $maxLat = ($lats | Measure-Object -Maximum).Maximum
$minLng = ($lngs | Measure-Object -Minimum).Minimum; $maxLng = ($lngs | Measure-Object -Maximum).Maximum
$lat0 = ($minLat + $maxLat) / 2
$kmX = 111.32 * [Math]::Cos($lat0 * [Math]::PI / 180); $kmY = 110.57
$pxPerKm = $PxPerKm; $padL = 190; $padR = 230; $padT = 50; $padB = 60
$W = [int](($maxLng - $minLng) * $kmX * $pxPerKm + $padL + $padR)
$H = [int](($maxLat - $minLat) * $kmY * $pxPerKm + $padT + $padB)
function X($lng) { (($lng - $minLng) * $kmX * $pxPerKm + $padL).ToString('0.0', $inv) }
function Y($lat) { (($maxLat - $lat) * $kmY * $pxPerKm + $padT).ToString('0.0', $inv) }
$sb = New-Object Text.StringBuilder
[void]$sb.Append("<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 $W $H' width='100%' style='background:#111916;border-radius:12px;font-family:Sarabun,Segoe UI,sans-serif'>")
# grid every 2 km
for ($gx = 0; $gx -le ($W - $padL); $gx += 2 * $pxPerKm) { [void]$sb.Append("<line x1='$($padL + $gx)' y1='0' x2='$($padL + $gx)' y2='$H' stroke='#1c2622' stroke-width='1'/>") }
for ($gy = 0; $gy -le $H; $gy += 2 * $pxPerKm) { [void]$sb.Append("<line x1='0' y1='$($padT + $gy)' x2='$W' y2='$($padT + $gy)' stroke='#1c2622' stroke-width='1'/>") }
# routes
foreach ($l in $legs) {
  $pts = ($l.coords | ForEach-Object { "$(X $_[0]),$(Y $_[1])" }) -join ' '
  [void]$sb.Append("<polyline points='$pts' fill='none' stroke='$($l.color)' stroke-width='3.5' stroke-opacity='.85' stroke-linejoin='round' stroke-linecap='round'/>")
}
# km labels at route midpoint
foreach ($l in $legs) {
  $mid = $l.coords[[int]($l.coords.Count / 2)]
  $x = X $mid[0]; $y = Y $mid[1]
  $txt = "$($l.km.ToString('0.0', $inv)) $unit"
  [void]$sb.Append("<g><rect x='$(([double]$x - 26).ToString('0.0',$inv))' y='$(([double]$y - 9).ToString('0.0',$inv))' width='52' height='18' rx='9' fill='#0d1210' stroke='$($l.color)' stroke-width='1'/><text x='$x' y='$(([double]$y + 4).ToString('0.0',$inv))' font-size='11' fill='$($l.color)' text-anchor='middle'>$txt</text></g>")
}
# sequence letters (first day route)
$seq = @{}; if ($Pins) { for ($i = 0; $i -lt $Days[0].route.Count; $i++) { $kk = $Days[0].route[$i]; if (-not $seq[$kk]) { $seq[$kk] = @() }; $seq[$kk] += [string][char](65 + $i) } }
# points
$n = 0
foreach ($k in $keys) {
  $pt = $P.$k; $x = X $pt.lng; $y = Y $pt.lat
  $dx = if ($pt.dx -ne $null) { $pt.dx } else { 10 }; $dy = if ($pt.dy -ne $null) { $pt.dy } else { 4 }
  $anc = if ($pt.anchor) { $pt.anchor } else { 'start' }
  $fill = if ($k -eq 'chill') { '#ffd166' } else { '#f2f6f3' }
  $r = if ($k -eq 'chill') { 7 } else { 5 }
  if ($Pins) {
    $col = if ($k -eq 'chill') { '#ffd166' } else { $Days[0].color }
    $let = ($seq[$k] -join '/')
    $pw = [Math]::Max(11, 5 + 4 * $let.Length)
    [void]$sb.Append("<g transform='translate($x,$y)'><g class='pin pin-$k'><ellipse class='pulse' cx='0' cy='0' rx='9' ry='3.5' fill='$col' opacity='.5'/><path d='M0,0 C-4,-8 -$pw,-12 -$pw,-21 A$pw,11 0 1 1 $pw,-21 C$pw,-12 4,-8 0,0 Z' fill='$col' stroke='#0d1210' stroke-width='1.5'/><text x='0' y='-17' text-anchor='middle' font-size='12' font-weight='700' fill='#0d1210'>$let</text></g></g>")
  } else {
    [void]$sb.Append("<circle cx='$x' cy='$y' r='$r' fill='$fill' stroke='#0d1210' stroke-width='2'/>")
  }
  [void]$sb.Append("<text x='$(([double]$x + $dx).ToString('0.0',$inv))' y='$(([double]$y + $dy).ToString('0.0',$inv))' font-size='12.5' fill='$fill' text-anchor='$anc' stroke='#111916' stroke-width='3' paint-order='stroke'>$($pt.label)</text>")
}
# scale bar 5 km + north arrow + legend
$sbY = $H - 25
[void]$sb.Append("<line x1='$padL' y1='$sbY' x2='$($padL + 5 * $pxPerKm)' y2='$sbY' stroke='#dfe8e2' stroke-width='3'/><text x='$padL' y='$($sbY - 8)' font-size='11' fill='#dfe8e2'>0</text><text x='$($padL + 5 * $pxPerKm)' y='$($sbY - 8)' font-size='11' fill='#dfe8e2' text-anchor='middle'>5 $unit</text>")
[void]$sb.Append("<g transform='translate($($W - 30),34)'><polygon points='0,-18 7,4 0,0 -7,4' fill='#dfe8e2'/><text y='18' font-size='12' fill='#dfe8e2' text-anchor='middle'>N</text></g>")
$ly = 18
foreach ($d in $Days) { [void]$sb.Append("<line x1='$($W - 200)' y1='$ly' x2='$($W - 175)' y2='$ly' stroke='$($d.color)' stroke-width='4'/><text x='$($W - 168)' y='$($ly + 4)' font-size='12' fill='$($d.color)'>$($d.name)</text>"); $ly += 18 }
[void]$sb.Append("</svg>")
[IO.File]::WriteAllText($OutSvg, $sb.ToString(), (New-Object Text.UTF8Encoding $false))
$legs | Select-Object day, a, b, km, min | ConvertTo-Json | Set-Content $OutLegsJson -Encoding UTF8
"SVG ${W}x${H}, legs: $($legs.Count)"
