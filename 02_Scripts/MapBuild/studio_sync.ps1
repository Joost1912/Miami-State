# Studio-Abgleich (nur localhost:34872, einziger in Studio freigegebener Port):
#   GET  /<Pfad>                -> liefert Dateien aus 02_Scripts (wie serve.ps1, fuer Runner/Installationsschritte)
#   POST /save?path=<Pfad>      -> schreibt den Quelltext eines Studio-Skripts nach 02_Scripts/<Pfad> (Export)
#   GET  /stop                  -> beendet den Dienst
# Start:  powershell -NoProfile -ExecutionPolicy Bypass -File 02_Scripts\MapBuild\studio_sync.ps1
param([string]$Root = (Split-Path -Parent $PSScriptRoot))
$l = New-Object System.Net.HttpListener
$l.Prefixes.Add("http://localhost:34872/")
$l.Start()
Write-Output "Studio-Abgleich bereit: $Root"
$utf8 = New-Object System.Text.UTF8Encoding($false)
while ($l.IsListening) {
	$ctx = $l.GetContext()
	try {
		$path = $ctx.Request.Url.AbsolutePath.TrimStart("/")
		if ($path -eq "stop") { $ctx.Response.Close(); break }
		if ($ctx.Request.HttpMethod -eq "POST" -and $path -eq "save") {
			$rel = $ctx.Request.QueryString["path"]
			if (-not $rel -or $rel.Contains("..")) { throw "ungueltiger Pfad" }
			$target = Join-Path $Root $rel
			New-Item -ItemType Directory -Force -Path (Split-Path $target) | Out-Null
			$reader = New-Object System.IO.StreamReader($ctx.Request.InputStream, [System.Text.Encoding]::UTF8)
			$body = $reader.ReadToEnd()
			[System.IO.File]::WriteAllText($target, $body, $utf8)
			$out = $utf8.GetBytes("ok " + $body.Length)
		} else {
			$rel = [System.Uri]::UnescapeDataString($path)
			if ($rel.Contains("..")) { throw "ungueltiger Pfad" }
			$file = Join-Path $Root $rel
			if (-not (Test-Path $file -PathType Leaf)) { $ctx.Response.StatusCode = 404; $ctx.Response.Close(); continue }
			$out = [System.IO.File]::ReadAllBytes($file)
		}
		$ctx.Response.OutputStream.Write($out, 0, $out.Length)
	} catch {
		$ctx.Response.StatusCode = 500
	}
	$ctx.Response.Close()
}
$l.Stop()
