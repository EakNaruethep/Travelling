param([string]$File, [int]$Port = 8765, [int]$Requests = 6)
$l = New-Object System.Net.HttpListener
$l.Prefixes.Add("http://127.0.0.1:$Port/")
$l.Start()
$bytes = [IO.File]::ReadAllBytes($File)
for ($i = 0; $i -lt $Requests; $i++) {
  $c = $l.GetContext()
  $c.Response.ContentType = 'text/html; charset=utf-8'
  $c.Response.ContentLength64 = $bytes.Length
  $c.Response.OutputStream.Write($bytes, 0, $bytes.Length)
  $c.Response.Close()
}
$l.Stop()
