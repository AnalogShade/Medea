$ErrorActionPreference = 'Stop'
Push-Location -LiteralPath "$PSScriptRoot/dist"
try {
    $fichiers = @('medea.x86_64','medea.pck','medea.service','journald@medea.conf','installer.sh')
    foreach ($source in $fichiers[2..4]) {
        $txt = (Get-Content -LiteralPath "../$source" -Raw).Replace("`r`n", "`n")
        [IO.File]::WriteAllText("$PSScriptRoot/dist/$source", $txt, [Text.UTF8Encoding]::new($false))
    }
    $empreintes = foreach ($nom in $fichiers) {
        (Get-FileHash -LiteralPath $nom -Algorithm SHA256).Hash.ToLower() + '  ' + $nom
    }
    [IO.File]::WriteAllText("$PSScriptRoot/dist/SHA256SUMS", ($empreintes -join "`n") + "`n", [Text.Encoding]::ASCII)
    tar.exe -czf ../medea-linux.tar.gz @fichiers SHA256SUMS
    if ($LASTEXITCODE -ne 0) { throw "Compression impossible" }
    Get-FileHash ../medea-linux.tar.gz -Algorithm SHA256
} finally { Pop-Location }
