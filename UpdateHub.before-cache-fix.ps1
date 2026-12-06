param([int]$ParentId,[string]$Signal,[version]$CurrentVersion)
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.Windows.Forms
$root=$PSScriptRoot
$stage=$null
try {
 $cfg=Join-Path $root 'update-feed.txt'
 if(!(Test-Path -LiteralPath $cfg)){throw 'No update feed configured yet. See UPDATE-README.txt.'}
 $url=(Get-Content -LiteralPath $cfg -Raw).Trim()
 if($url -notmatch '^https://'){throw 'The update feed must use HTTPS.'}
 $builder=New-Object System.UriBuilder($url)
 $builder.Query='afterdark_refresh='+[guid]::NewGuid().ToString('N')
 $release=Invoke-RestMethod -Uri $builder.Uri.AbsoluteUri -Headers @{'Cache-Control'='no-cache';'Pragma'='no-cache'} -TimeoutSec 20
 if([version]$release.version -le $CurrentVersion){[void][Windows.Forms.MessageBox]::Show('You are up to date.','Afterdark Updates');return}
 if($release.url -notmatch '^https://' -or $release.sha256 -notmatch '^[a-fA-F0-9]{64}$'){throw 'Invalid update manifest.'}
 if([Windows.Forms.MessageBox]::Show("Install version $($release.version) and restart Gaming Hub?",'Afterdark Updates','YesNo') -ne 'Yes'){return}
 $stage=Join-Path $root ('GamingHub.'+[guid]::NewGuid().ToString()+'.tmp')
 Invoke-WebRequest -Uri $release.url -UseBasicParsing -OutFile $stage -TimeoutSec 90
 if((Get-FileHash -LiteralPath $stage -Algorithm SHA256).Hash -ne $release.sha256){throw 'Update checksum mismatch.'}
 $tokens=$null;$errors=$null
 [void][System.Management.Automation.Language.Parser]::ParseFile($stage,[ref]$tokens,[ref]$errors)
 if($errors.Count){throw 'Downloaded script has syntax errors.'}
 $parent=Get-Process -Id $ParentId -ErrorAction Stop
 $target=Join-Path $root 'GamingHub.ps1'
 $backup=Join-Path $root ('GamingHub.backup.'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.ps1')
 Copy-Item -LiteralPath $target -Destination $backup
 Set-Content -LiteralPath $Signal -Value 'ready'
 if(!$parent.WaitForExit(30000)){throw 'Gaming Hub did not close. No update installed.'}
 try {
  [IO.File]::Replace($stage,$target,($backup + ".replace"))
  $restartLog=Join-Path $root 'restart.log'
  try {
   $exe=Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
   $argsLine='-NoProfile -ExecutionPolicy Bypass -STA -File "'+$target+'"'
   Add-Content -LiteralPath $restartLog -Value ("$(Get-Date -Format o) Starting $target")
   $psi=New-Object System.Diagnostics.ProcessStartInfo
   $psi.FileName=$exe
   $psi.Arguments=$argsLine
   $psi.WorkingDirectory=$root
   $psi.UseShellExecute=$false
   $psi.CreateNoWindow=$true
   $child=[System.Diagnostics.Process]::Start($psi)
   if($child.WaitForExit(3000)){
    Add-Content -LiteralPath $restartLog -Value ("$(Get-Date -Format o) Process exited early: "+$child.ExitCode)
    [void][Windows.Forms.MessageBox]::Show('Update installed, but automatic restart exited early. Open Gaming Hub manually and send restart.log.','Afterdark Updates')
   }else{Add-Content -LiteralPath $restartLog -Value ("$(Get-Date -Format o) Restart process running: "+$child.Id)}
  }catch{
   Add-Content -LiteralPath $restartLog -Value ("$(Get-Date -Format o) Restart error: "+$_.Exception.Message) -ErrorAction SilentlyContinue
   [void][Windows.Forms.MessageBox]::Show('Update installed, but restart failed: '+$_.Exception.Message,'Afterdark Updates')
  }
 } catch {Copy-Item -LiteralPath $backup -Destination $target -Force;throw}
} catch {[void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'Afterdark update failed')}
finally {if($stage -and (Test-Path -LiteralPath $stage)){Remove-Item -LiteralPath $stage -Force};if(Test-Path -LiteralPath $Signal){Remove-Item -LiteralPath $Signal -Force}}
