# Existing updater compatibility bridge; no persistent PowerShell process.
$ErrorActionPreference='Stop'
$root=$PSScriptRoot
$runtime=Join-Path $root 'rust-runtime'
$embedded=[pscustomobject]@{version='3.0.0';url='https://github.com/C13ANK1LL01/Afterdark-Gaming-Hub/releases/download/rust-v3.0.0/AfterdarkGamingHub.exe';sha256='9f539c7979c1ebce57194fe584b4751b477da15d52284923f38e48646e6686ee';bytes=14351360}
$manifest=$embedded
try {
  [void][IO.Directory]::CreateDirectory($runtime)
  $pointer=Join-Path $runtime 'current.json'
  if(Test-Path -LiteralPath $pointer){
    try{
      $saved=Get-Content -LiteralPath $pointer -Raw | ConvertFrom-Json
      if($saved.version -cmatch '\A[0-9]+\.[0-9]+\.[0-9]+\z' -and [version]$saved.version -ge [version]$embedded.version -and $saved.sha256 -match '\A[0-9a-fA-F]{64}\z'){
        $file=Join-Path (Join-Path $runtime $saved.version) 'AfterdarkGamingHub.exe'
        if((Test-Path -LiteralPath $file -PathType Leaf) -and (Get-Item -LiteralPath $file).Length -eq $saved.bytes -and (Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash -ieq $saved.sha256){$manifest=$saved}
      }
    }catch{}
  }
  $dir=Join-Path $runtime $manifest.version
  [void][IO.Directory]::CreateDirectory($dir)
  $exe=Join-Path $dir 'AfterdarkGamingHub.exe'
  if(!(Test-Path -LiteralPath $exe -PathType Leaf) -or (Get-Item -LiteralPath $exe).Length -ne $manifest.bytes -or (Get-FileHash -LiteralPath $exe -Algorithm SHA256).Hash -ine $manifest.sha256){
    if($manifest.version -ne $embedded.version){throw 'Saved executable failed verification.'}
    $stage=Join-Path $dir ('download-'+[guid]::NewGuid().ToString('N')+'.tmp')
    try{
      [Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12
      Invoke-WebRequest -Uri $embedded.url -UseBasicParsing -TimeoutSec 120 -OutFile $stage
      if((Get-Item -LiteralPath $stage).Length -ne $embedded.bytes -or (Get-FileHash -LiteralPath $stage -Algorithm SHA256).Hash -ine $embedded.sha256){throw 'Rust executable verification failed.'}
      Move-Item -LiteralPath $stage -Destination $exe -Force
    }finally{if(Test-Path -LiteralPath $stage){Remove-Item -LiteralPath $stage -Force}}
  }
  $ready=Join-Path $runtime ('ready-legacy-'+[guid]::NewGuid().ToString('N')+'.txt')
  $arguments='--root "'+$root.TrimEnd('\')+'" --ready-file "'+$ready+'"'
  $child=Start-Process -FilePath $exe -ArgumentList $arguments -WorkingDirectory $root -PassThru
  $until=(Get-Date).AddSeconds(35)
  while(!(Test-Path -LiteralPath $ready)){
    if($child.HasExited -or (Get-Date) -gt $until){if(!$child.HasExited){$child.Kill()};throw 'Rust app did not report a successful library startup.'}
    Start-Sleep -Milliseconds 200
  }
  Remove-Item -LiteralPath $ready -Force
  Start-Sleep -Seconds 3
} catch {
  Add-Type -AssemblyName System.Windows.Forms
  [void][Windows.Forms.MessageBox]::Show("Rust migration did not open. Your library is unchanged. Use the saved GamingHub.backup.*.ps1 file to restore the previous version, or retry the launcher. "+$_.Exception.Message,'Afterdark Gaming Hub')
}

