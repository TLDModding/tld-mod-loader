# Zips the loader and the example mods into dist\. The two loader files are what a release on the Workshop needs, as "game" files.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem

function New-Zip([string]$Path, [string]$Root, [string]$Folder) {
	if (Test-Path $Path) { Remove-Item $Path }

	# A fixed date, so the same source always gives the same zip and the same hash.
	$date = [DateTimeOffset]::new(2000, 1, 1, 0, 0, 0, [TimeSpan]::Zero)
	$zip = [IO.Compression.ZipFile]::Open($Path, 'Create')
	try {
		Get-ChildItem (Join-Path $Root $Folder) -Recurse -File |
			Where-Object { $_.Extension -notin '.uid', '.import' } |
			Sort-Object FullName |
			ForEach-Object {
				# Godot needs forward slashes, which Compress-Archive doesn't write in Windows PowerShell.
				$name = $_.FullName.Substring($Root.Length + 1).Replace('\', '/')
				$entry = $zip.CreateEntry($name)
				$entry.LastWriteTime = $date
				$stream = $entry.Open()
				try {
					$bytes = [IO.File]::ReadAllBytes($_.FullName)
					$stream.Write($bytes, 0, $bytes.Length)
				}
				finally { $stream.Dispose() }
			}
	}
	finally { $zip.Dispose() }
}

$dist = Join-Path $PSScriptRoot 'dist'
$mods = Join-Path $dist 'mods'
New-Item -ItemType Directory -Force $mods | Out-Null

New-Zip (Join-Path $dist 'godot-mod-loader.zip') $PSScriptRoot 'addons'
Copy-Item (Join-Path $PSScriptRoot 'bootstrap.gd') $dist

Get-ChildItem (Join-Path $PSScriptRoot 'example-mods') -Directory | ForEach-Object {
	New-Zip (Join-Path $mods "$($_.Name).zip") $_.FullName 'mods-unpacked'
}

Get-ChildItem $dist -Recurse -File | Select-Object Length, FullName
