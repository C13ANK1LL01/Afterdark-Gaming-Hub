param([int]$ParentId,[string]$Signal,[version]$CurrentVersion)
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.Windows.Forms
$root=$PSScriptRoot
$stage=$null
try {
 $url='https://raw.githubusercontent.com/C13ANK1LL01/Afterdark-Gaming-Hub/main/update.json'
 $builder=New-Object System.UriBuilder($url)
 $builder.Query='afterdark_refresh='+[guid]::NewGuid().ToString('N')
 $release=Invoke-RestMethod -Uri $builder.Uri.AbsoluteUri -Headers @{'Cache-Control'='no-cache, no-store';'Pragma'='no-cache'} -TimeoutSec 20
 if(!$release.version){throw 'Update feed returned no version.'}
 $remote=[version]$release.version
 Add-Content -LiteralPath (Join-Path $root 'update.log') -Value ("$(Get-Date -Format o) Installed=$CurrentVersion Remote=$remote Feed=$url")
 if($remote -le $CurrentVersion){[void][Windows.Forms.MessageBox]::Show("Installed: $CurrentVersion`nAvailable: $remote",'Afterdark Updates');return}
 if($release.url -notmatch '^https://' -or $release.sha256 -notmatch '^[a-fA-F0-9]{64}$'){throw 'Invalid update manifest.'}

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
   $exe=Join-Path $root 'Afterdark Gaming Hub.exe'
   if(!(Test-Path -LiteralPath $exe)){throw 'Dedicated launcher missing.'}
   $argsLine=''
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
