param([string]$PointsJson, [string]$Legs, [string]$OutJson)
# Legs: "a>b,b>c,..."; points: { key: [lat,lng] }
$p = Get-Content $PointsJson -Raw -Encoding UTF8 | ConvertFrom-Json
$res = [ordered]@{}
foreach ($leg in $Legs.Split(',')) {
  $a, $b = $leg.Split('>')
  $A = $p.$a; $B = $p.$b
  $url = "https://router.project-osrm.org/route/v1/driving/$($A[1]),$($A[0]);$($B[1]),$($B[0])?overview=false"
  try {
    $r = Invoke-RestMethod -Uri $url -TimeoutSec 30 -UserAgent 'trip-planner-script'
    $res[$leg] = @{ km = [Math]::Round($r.routes[0].distance / 1000, 1); min = [Math]::Round($r.routes[0].duration / 60) }
  } catch { $res[$leg] = @{ km = $null; err = $_.Exception.Message } }
  Write-Output ("{0}: {1} km, {2} min" -f $leg, $res[$leg].km, $res[$leg].min)
  Start-Sleep -Milliseconds 400
}
$res | ConvertTo-Json -Depth 3 | Set-Content $OutJson -Encoding UTF8
