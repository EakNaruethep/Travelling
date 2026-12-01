param([string]$Template, [string]$PhotosJson, [string]$MapSvg, [string]$ScriptsDir, [string]$PointsJson, [string]$DaysJson, [string]$Out)
$data = Get-Content $PhotosJson -Raw -Encoding UTF8 | ConvertFrom-Json
$P = Get-Content $PointsJson -Raw -Encoding UTF8 | ConvertFrom-Json
$days = @(); foreach ($x in (Get-Content $DaysJson -Raw -Encoding UTF8 | ConvertFrom-Json)) { $days += $x }
$skip = @{ 'umm' = @(2); 'yungkhao' = @(2) }
$html = [IO.File]::ReadAllText($Template, [Text.Encoding]::UTF8)
$html = $html.Replace('(ฉบับ 4)', '(ฉบับ 7)')
# sequence badges per day (before PICS tokens are replaced)
$alias = @{ 'market' = 'midwinter' }
$parts = $html -split '<div class="dayrow">'
$pinCss = New-Object Text.StringBuilder
for ($n = 1; $n -lt $parts.Count -and $n -le $days.Count; $n++) {
  $d = $days[$n - 1]; $seq = @{}
  for ($i = 0; $i -lt $d.route.Count; $i++) { $kk = $d.route[$i]; if (-not $seq[$kk]) { $seq[$kk] = @() }; $seq[$kk] += [string][char](65 + $i) }
  $parts[$n] = [regex]::Replace($parts[$n], '(<div class="time">[^<]*</div><div>)((?:(?!<div class="row).)*?\{\{PICS:(\w+)\|)', {
    param($m) $k = $m.Groups[3].Value; $pk = if ($alias[$k]) { $alias[$k] } else { $k }
    if (-not $seq[$pk]) { return $m.Value }
    $col = if ($pk -eq 'chill') { '#ffd166' } else { $d.color }
    [void]$pinCss.Append(".dayrow:has(.row:hover .k-$k) .pin-$pk > path, .dayrow:has(.row:hover .k-$k) .pin-$pk > text{animation:pinb .55s ease-in-out infinite}`n.dayrow:has(.row:hover .k-$k) .pin-$pk > .pulse{animation:pinpulse 1.1s ease-out infinite}`n")
    $m.Groups[1].Value + "<span class='seq' style='background:$col'>" + ($seq[$pk] -join '/') + '</span>' + $m.Groups[2].Value }, 'Singleline')
}
$html = $parts -join '<div class="dayrow">'
$html = [regex]::Replace($html, '\{\{PICS:([a-z]+)\|([^}]+)\}\}', {
  param($m) $k = $m.Groups[1].Value; $t = $m.Groups[2].Value
  $imgs = @($data.$k); $s = '<div class="pics k-' + $k + '"><div class="pt">📷 ' + $t + '</div>'
  for ($i = 0; $i -lt $imgs.Count; $i++) { if ($skip[$k] -and ($skip[$k] -contains $i)) { continue }; $s += '<img alt="' + $t + '" src="' + $imgs[$i] + '">' }
  $s + '</div>' })
$html = $html.Replace('{{MAP}}', '<div style="margin:12px 0">' + [IO.File]::ReadAllText($MapSvg, [Text.Encoding]::UTF8) + '</div>')
$bkkIn = '<div class="leg"><span>กรุงเทพฯ → Khao Yai Farm Village</span><span>170.4 กม. · ~2 ชม.+</span></div>'
$bkkOut = '<div class="leg"><span>อืมม!..มิลค์ → กรุงเทพฯ</span><span>155.5 กม. · ~2 ชม.+</span></div>'
for ($n = 1; $n -le $days.Count; $n++) {
  $d = $days[$n - 1]
  $legs = @(); foreach ($x in (Get-Content (Join-Path $ScriptsDir "map-legs-day$n.json") -Raw -Encoding UTF8 | ConvertFrom-Json)) { $legs += $x }
  $svg = [IO.File]::ReadAllText((Join-Path $ScriptsDir "map-day$n.svg"), [Text.Encoding]::UTF8)
  $sb = New-Object Text.StringBuilder
  [void]$sb.Append("<div class='daymap'><h3 style='color:$($d.color)'>🗺️ เส้นทาง$($d.name)</h3>$svg<div class='legday'>")
  $tot = 0.0
  if ($d.route[0] -eq 'farmvillage') { [void]$sb.Append($bkkIn) }
  foreach ($l in $legs) {
    $tot += $l.km
    [void]$sb.Append("<div class='leg'><span>$($P.($l.a).label) → $($P.($l.b).label)</span><span>$($l.km) กม. · ~$($l.min) นาที</span></div>")
  }
  if ($d.route[-1] -eq 'umm') { [void]$sb.Append($bkkOut) }
  [void]$sb.Append("<div class='leg tot'><span>รวมขับในพื้นที่เขาใหญ่</span><span>$([Math]::Round($tot,1)) กม.</span></div></div><small>เวลาขับตอนรถไม่ติด ช่วงปีใหม่เผื่อเพิ่ม 30–50%</small></div>")
  $html = $html.Replace("{{DAYMAP:$n}}", $sb.ToString())
}
$css = '  .legday{background:#121a16;border:1px solid #26332c;border-radius:10px;padding:8px 12px;margin:10px 0 6px}' + "`n" +
       '  .leg{display:flex;justify-content:space-between;gap:8px;font-size:13px;padding:3px 0;border-bottom:1px dashed #26332c}' + "`n" +
       '  .leg span:last-child{white-space:nowrap;color:#9fdcb4}' + "`n" +
       '  .leg.tot{border-bottom:none;font-weight:700}' + "`n" +
       '  .seq{display:inline-block;min-width:20px;height:20px;padding:0 5px;box-sizing:border-box;border-radius:10px 10px 10px 2px;color:#0d1210;font-weight:700;font-size:12px;text-align:center;line-height:20px;margin-right:6px;vertical-align:1px}' + "`n" +
       '  .pin > path, .pin > text{transform-box:fill-box;transform-origin:50% 100%}' + "`n" +
       '  .pin > text{transform-origin:50% 0}' + "`n" +
       '  .pin > .pulse{transform-box:fill-box;transform-origin:center;opacity:0}' + "`n" +
       '  @keyframes pinb{0%,100%{transform:translateY(0)}45%{transform:translateY(-14px)}60%{transform:translateY(-14px)}}' + "`n" +
       '  @keyframes pinpulse{0%{transform:scale(.6);opacity:.8}100%{transform:scale(3.2);opacity:0}}' + "`n" +
       $pinCss.ToString() + '</style>'
$html = $html.Replace('</style>', $css)
[IO.File]::WriteAllText($Out, $html, (New-Object Text.UTF8Encoding $false))
"{0:N0} bytes; tokens left: {1}; imgs: {2}; pics: {3}; svg: {4}; daymaps: {5}" -f (Get-Item $Out).Length, ([regex]::Matches($html,'\{\{')).Count, ([regex]::Matches($html,'<img ')).Count, ([regex]::Matches($html,'class="pics"')).Count, ([regex]::Matches($html,'<svg')).Count, ([regex]::Matches($html,"class='daymap'")).Count
