Add-Type -AssemblyName System.Windows.Forms,System.Drawing
[Windows.Forms.Application]::EnableVisualStyles()
$root=$PSScriptRoot
$db=Join-Path $root 'library.json'
$script:games=@()
if(Test-Path $db){$script:games=@((Get-Content $db -Raw -Encoding UTF8 | ConvertFrom-Json) | Where-Object { $_.name -and $_.target })}
$themes=@([pscustomobject]@{name='Afterdark';colors=@('#b78aff','#e6ccff','#21152f')},[pscustomobject]@{name='Vice City';colors=@('#ff77bb','#88ffee','#321933')},[pscustomobject]@{name='Liberty Night';colors=@('#88aaff','#bbccee','#172238')},[pscustomobject]@{name='Tactical';colors=@('#aabb77','#eeeeaa','#22291b')})+@((Get-Content (Join-Path $root 'themes.json') -Raw | ConvertFrom-Json) | ForEach-Object { $_ } | Where-Object { $_.name -and $_.colors.Count -eq 3 })
$themes+=@(
 [pscustomobject]@{name='Halloween';colors=@('#ffad66','#ffd8a8','#24190f')},
 [pscustomobject]@{name='Christmas';colors=@('#78dfa5','#ffb7bc','#14271e')},
 [pscustomobject]@{name='New Year';colors=@('#f9d77b','#fff1bf','#282316')},
 [pscustomobject]@{name='Valentine''s Day';colors=@('#ff8dbb','#ffd1e4','#301522')},
 [pscustomobject]@{name='St Patrick''s Day';colors=@('#91e88d','#d0ffbf','#142819')},
 [pscustomobject]@{name='Easter';colors=@('#c5b0ff','#f5d0ff','#242039')}
)
function Backup-Library([switch]$Manual) {
 if(!(Test-Path -LiteralPath $db)){return}
 $dir=Join-Path $root 'backups'
 [void](New-Item -ItemType Directory -Path $dir -Force)
 $stamp=if($Manual){Get-Date -Format 'yyyy-MM-dd-HHmmss'}else{Get-Date -Format 'yyyy-MM-dd'}
 $dest=Join-Path $dir ('library-'+$stamp+'.json')
 if(!(Test-Path -LiteralPath $dest)){Copy-Item -LiteralPath $db -Destination $dest;foreach($name in @('theme.txt','motion.txt','motion-speed.txt','visual-settings.json')){$p=Join-Path $root $name;if(Test-Path $p){Copy-Item -LiteralPath $p -Destination (Join-Path $dir ($stamp+'-'+$name))}}}
}
function Save-Library { Backup-Library; ConvertTo-Json -InputObject @($script:games) -Depth 5 | Set-Content $db -Encoding UTF8 }
function Add-Game($name,$target,$source,$installed){if(!$target -or !$name){return};$existing=$script:games | Where-Object {$_.target -eq $target} | Select-Object -First 1;if($existing){$existing.installed=$installed;return};$script:games+= [pscustomobject]@{name=$name;target=$target;source=$source;installed=$installed;favorite=$false;last=''}}
$f=New-Object Windows.Forms.Form;$f.Text='C13ANK1LL Afterdark Gaming Hub v2.7.7';$f.Size=New-Object Drawing.Size(1100,720);$f.MinimumSize=New-Object Drawing.Size(850,550);$f.StartPosition='CenterScreen';$f.Icon=New-Object Drawing.Icon((Join-Path $root 'Afterdark.ico'))
$f.Font=New-Object Drawing.Font('Segoe UI',11)
$top=New-Object Windows.Forms.FlowLayoutPanel;$top.Dock='Top';$top.Height=150;$top.AutoScroll=$true;$top.Padding=New-Object Windows.Forms.Padding(12);$f.Controls.Add($top)
function Button($label,$action){$b=New-Object Windows.Forms.Button;$b.Text=$label;$b.AutoSize=$true;$b.Height=35;$b.FlatStyle='Flat';$b.Add_Click($action);$top.Controls.Add($b);return $b}
$themes=@($themes)+@([pscustomobject]@{name='Ruthless 1% Clubhouse';colors=@('#8b2929','#e0d9ca','#101010')})
$theme=New-Object Windows.Forms.ComboBox;$theme.DropDownStyle='DropDownList';$theme.Width=220;foreach($t in $themes){[void]$theme.Items.Add($t.name)};$top.Controls.Add($theme)
$search=New-Object Windows.Forms.TextBox;$search.Width=220;$top.Controls.Add($search)
$filter=New-Object Windows.Forms.ComboBox;$filter.DropDownStyle='DropDownList';$filter.Width=140;[void]$filter.Items.AddRange(@('All games','Installed','Not installed','Favourites','Recently played'));$filter.SelectedIndex=0;$top.Controls.Add($filter)
$list=New-Object Windows.Forms.ListView;$list.Dock='Fill';$list.View='LargeIcon';$list.FullRowSelect=$true;$list.MultiSelect=$false;foreach($c in @('Game','Launcher','Status','Favourite','Last launched')){[void]$list.Columns.Add($c,150)};$list.Columns[0].Width=330;$f.Controls.Add($list);$list.BringToFront()
$script:iconOpacity=50;$script:iconSize=64;$script:coverWidth=150
$visualPath=Join-Path $root 'visual-settings.json'
if(Test-Path $visualPath){try{$v=Get-Content $visualPath -Raw | ConvertFrom-Json;$script:iconOpacity=[Math]::Max(10,[Math]::Min(100,[int]$v.opacity));$script:iconSize=[Math]::Max(32,[Math]::Min(96,[int]$v.size));$script:coverWidth=[Math]::Max(80,[Math]::Min(180,[int]$v.cover))}catch{}}
function Save-VisualSettings { @{opacity=$script:iconOpacity;size=$script:iconSize;cover=$script:coverWidth} | ConvertTo-Json | Set-Content $visualPath -Encoding UTF8 }
$script:coverHeight=[int]($script:coverWidth*1.4)
$script:activeCoverWidth=$script:coverWidth
$covers=New-Object Windows.Forms.ImageList
$covers.ImageSize=New-Object Drawing.Size($script:activeCoverWidth,$script:coverHeight)
$covers.ColorDepth='Depth32Bit'
$list.LargeImageList=$covers
$launcher=New-Object Windows.Forms.ComboBox;$launcher.DropDownStyle='DropDownList';$launcher.Width=150
[void]$launcher.Items.Add('All launchers');$launcher.SelectedIndex=0;$top.Controls.Add($launcher)
$sort=New-Object Windows.Forms.ComboBox;$sort.DropDownStyle='DropDownList';$sort.Width=150
[void]$sort.Items.AddRange(@('Name A-Z','Name Z-A','Launcher','Last played','Favourites first'));$sort.SelectedIndex=0;$top.Controls.Add($sort)
$script:art=@{}
$script:missingArt=@{}
$script:artStamp=""
$script:libraryStamp=""
$script:coverCursor=0
function Read-Art {
 $path=Join-Path $env:LOCALAPPDATA 'AfterdarkGamingHubBridge\covers.json'
 if(Test-Path $path){try{$stamp=(Get-Item -LiteralPath $path).LastWriteTimeUtc.Ticks;if($stamp -eq $script:artStamp){return};$newArt=@{};foreach($a in (Get-Content $path -Raw -Encoding UTF8 | ConvertFrom-Json)){if($a.id -and $a.cover){$newArt[[string]$a.id]=[string]$a.cover}};$script:art=$newArt;$script:missingArt=@{};$script:artStamp=$stamp;foreach($item in $list.Items){$item.ImageIndex=-1};$covers.Images.Clear();$script:coverCursor=0}catch{}}
}
function Cover-Index($g){
 $id=([string]$g.target -replace '^playnite://playnite/start/','')
 if($script:missingArt.ContainsKey($id)){return -1}
 if($covers.Images.ContainsKey($id)){return $covers.Images.IndexOfKey($id)}
 $path=$script:art[$id];if(!$path -or !(Test-Path -LiteralPath $path -PathType Leaf)){$script:missingArt[$id]=$true;return -1}
 try{$im=[Drawing.Image]::FromFile($path);try{$bmp=New-Object Drawing.Bitmap($script:activeCoverWidth,$script:coverHeight);$gr=[Drawing.Graphics]::FromImage($bmp);try{$gr.Clear([Drawing.Color]::Black);$scale=[Math]::Min($script:activeCoverWidth/$im.Width,$script:coverHeight/$im.Height);$w=[int]($im.Width*$scale);$h=[int]($im.Height*$scale);$gr.DrawImage($im,[int](($script:activeCoverWidth-$w)/2),[int](($script:coverHeight-$h)/2),$w,$h)}finally{$gr.Dispose()};$covers.Images.Add($id,$bmp);return $covers.Images.IndexOfKey($id)}finally{$im.Dispose()}}catch{$script:missingArt[$id]=$true;return -1}
}
$status=New-Object Windows.Forms.Label;$status.Dock='Bottom';$status.Height=32;$f.Controls.Add($status)
function Refresh-Library {$script:coverCursor=0;Read-Art;$list.BeginUpdate();try{$list.Items.Clear();foreach($src in ($script:games.source | Sort-Object -Unique)){if($src -and !$launcher.Items.Contains($src)){[void]$launcher.Items.Add($src)}};$ordered=switch($sort.SelectedIndex){1{$script:games | Sort-Object name -Descending};2{$script:games | Sort-Object source,name};3{$script:games | Sort-Object last -Descending};4{$script:games | Sort-Object @{Expression='favorite';Descending=$true},name};default{$script:games | Sort-Object name}};foreach($g in $ordered){if($launcher.SelectedIndex -gt 0 -and $g.source -ne $launcher.Text){continue};if($g.name -notlike ('*'+$search.Text+'*')){continue};if(($filter.Text -eq 'Installed' -and !$g.installed) -or ($filter.Text -eq 'Not installed' -and $g.installed) -or ($filter.Text -eq 'Favourites' -and !$g.favorite) -or ($filter.Text -eq 'Recently played' -and !$g.last)){continue};$i=New-Object Windows.Forms.ListViewItem($g.name);[void]$i.SubItems.Add($g.source);[void]$i.SubItems.Add($(if($g.installed){'Installed'}else{'Not installed'}));[void]$i.SubItems.Add($(if($g.favorite){'Yes'}else{''}));[void]$i.SubItems.Add([string]$g.last);$i.Tag=$g;$key=([string]$g.target -replace '^playnite://playnite/start/','');if($covers.Images.ContainsKey($key)){$i.ImageIndex=$covers.Images.IndexOfKey($key)};[void]$list.Items.Add($i)};$status.Text="  $($list.Items.Count) shown / $($script:games.Count) games | Search by name"}finally{$list.EndUpdate()}}
function Launch-Game {if(!$list.SelectedItems.Count){return};$g=$list.SelectedItems[0].Tag;try{Start-Process $g.target -ErrorAction Stop;$g.last=(Get-Date -Format 'yyyy-MM-dd HH:mm');Save-Library;Refresh-Library}catch{[Windows.Forms.MessageBox]::Show($_.Exception.Message)}}
function Is-Extra($name) { return ($name -match '^(Battle\.net|Rockstar Games Launcher|Ubisoft Connect|EA app|Steam|Epic Games Launcher|GOG Galaxy|Steamworks Common Redistributables)$|Bonus Content|Official Score|Soundtrack|Dedicated Server|Digital Artbook') }
function Import-SteamOwned {
 $script:accountStatus='Playnite bridge: waiting for first library export'
 $export=Join-Path $env:LOCALAPPDATA 'AfterdarkGamingHubBridge\library.json'
 if(!(Test-Path $export)){return}
 try {
 $items=@((Get-Content $export -Raw -Encoding UTF8 | ConvertFrom-Json -ErrorAction Stop) | ForEach-Object { $_ })
 $script:games=@($script:games | Where-Object { $_.name -and $_.target })
 $count=0
 $byTarget=@{};$byLocal=@{};foreach($entry in $script:games){$byTarget[[string]$entry.target]=$entry;if($entry.target -notlike "playnite:*"){$byLocal[([string]$entry.name+"|"+[string]$entry.source)]=$entry}};$remove=@{};$added=New-Object "System.Collections.Generic.List[object]"
 foreach($g in $items){if(!$g.id -or !$g.name){continue};$target="playnite://playnite/start/$($g.id)"; $key=[string]$g.name+"|"+[string]$g.source;$old=$byLocal[$key];$new=$byTarget[$target];if(!$new){$new=[pscustomobject]@{name=$g.name;target=$target;source=$g.source;installed=[bool]$g.installed;favorite=$false;last=''};$byTarget[$target]=$new;$added.Add($new)}else{$new.installed=[bool]$g.installed};if($old){if($old.favorite){$new.favorite=$true};if($old.last){$new.last=$old.last};$remove[[string]$old.target]=$true};$count++}
 $script:games=@($script:games | Where-Object {!$remove.ContainsKey([string]$_.target)})+@($added.ToArray());$script:libraryStamp=(Get-Item -LiteralPath $export).LastWriteTimeUtc.Ticks
 $script:accountStatus="Playnite bridge: $count library entries"
 }catch{$script:accountStatus='Playnite export error: '+$_.Exception.Message}
}
$script:updateProcess=$null
$script:updateSignal=Join-Path ([IO.Path]::GetTempPath()) ('Afterdark-'+[guid]::NewGuid().ToString()+'.ready')
function Restore-PreviousVersion {
 if($script:updateProcess -and !$script:updateProcess.HasExited){return}
 $previous=Get-ChildItem -LiteralPath $root -Filter 'GamingHub.backup.*.ps1' | Sort-Object LastWriteTime -Descending | Select-Object -First 1
 if(!$previous){[void][Windows.Forms.MessageBox]::Show('No previous version found.','Recovery');return}
 if([Windows.Forms.MessageBox]::Show('Restore '+$previous.Name+'? Automatic startup updates will be disabled in this version, but older versions may still check automatically.','Recovery','YesNo') -ne 'Yes'){return}
 Backup-Library -Manual
 $helper=Join-Path $root 'RestoreHub.ps1'
 @'
param([string]$Root,[string]$Backup,[int]$ParentId,[string]$Signal)
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.Windows.Forms
$stage=$null
try{
 $target=Join-Path $Root 'GamingHub.ps1'
 $stage=Join-Path $Root ('restore-'+[guid]::NewGuid()+'.tmp')
 Copy-Item -LiteralPath $Backup -Destination $stage
 $tokens=$null;$errors=$null
 [void][System.Management.Automation.Language.Parser]::ParseFile($stage,[ref]$tokens,[ref]$errors)
 if($errors.Count){throw 'Backup contains syntax errors.'}
 $parent=Get-Process -Id $ParentId
 Set-Content -LiteralPath $Signal -Value 'ready'
 if(!$parent.WaitForExit(30000)){throw 'Gaming Hub did not close.'}
 $saved=Join-Path $Root ('GamingHub.rollback.'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.ps1')
 [IO.File]::Replace($stage,$target,$saved)
 Add-Content (Join-Path $Root 'update.log') ("$(Get-Date -Format o) Restored "+$Backup)
 Start-Process explorer.exe -ArgumentList ('"'+$Root+'"')
 [void][Windows.Forms.MessageBox]::Show('Previous version restored. Open Gaming Hub manually when ready.','Recovery')
}catch{[void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'Recovery failed')}
finally{if($stage -and (Test-Path $stage)){Remove-Item $stage -Force};if(Test-Path $Signal){Remove-Item $Signal -Force}}
'@ | Set-Content -LiteralPath $helper -Encoding UTF8
 Set-Content (Join-Path $root 'auto-update.txt') 'off'
 $argsLine='-NoProfile -ExecutionPolicy Bypass -File "'+$helper+'" -Root "'+$root+'" -Backup "'+$previous.FullName+'" -ParentId '+$PID+' -Signal "'+$script:updateSignal+'"'
 $script:updateProcess=Start-Process (Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe') -ArgumentList $argsLine -WindowStyle Hidden -PassThru
}
function Show-UpdateHistory {
 $lines=@('Installed version: 2.7.7','Previous versions available locally:')
 $lines+=@(Get-ChildItem -LiteralPath $root -Filter 'GamingHub.backup.*.ps1' | Sort-Object LastWriteTime -Descending | Select-Object -First 15 | ForEach-Object {$_.Name})
 $log=Join-Path $root 'update.log'
 if(Test-Path $log){$lines+=@('','Update log:');$lines+=@(Get-Content $log -Tail 30)}
 [void][Windows.Forms.MessageBox]::Show(($lines -join [Environment]::NewLine),'Update history')
}
$script:updateDialog=$null
function Close-UpdateProgress {
 if($script:updateDialog){$script:updateDialog.Close();$script:updateDialog.Dispose();$script:updateDialog=$null}
}
function Check-Updates($interactive) {
 if($script:updateProcess -and !$script:updateProcess.HasExited){return}
 try{
  Backup-Library -Manual
  $helper=Join-Path $root 'UpdateHub.ps1'
  if(!(Test-Path -LiteralPath $helper)){throw 'UpdateHub.ps1 is missing.'}
  $argsLine='-NoProfile -ExecutionPolicy Bypass -STA -File "'+$helper+'" -ParentId '+$PID+' -Signal "'+$script:updateSignal+'" -CurrentVersion 2.7.7'
  $script:updateDialog=New-Object Windows.Forms.Form
  $script:updateDialog.Text='Chapter Updates';$script:updateDialog.Size=New-Object Drawing.Size(440,155)
  $script:updateDialog.StartPosition='CenterParent';$script:updateDialog.FormBorderStyle='FixedDialog';$script:updateDialog.ControlBox=$false
  $script:updateDialog.BackColor=$f.BackColor;$script:updateDialog.ForeColor=$list.ForeColor
  $msg=New-Object Windows.Forms.Label;$msg.Text='Checking, downloading and verifying update...';$msg.Dock='Top';$msg.Height=45;$msg.TextAlign='MiddleCenter'
  $bar=New-Object Windows.Forms.ProgressBar;$bar.Dock='Top';$bar.Height=24;$bar.Style='Marquee';$bar.MarqueeAnimationSpeed=35
  $script:updateDialog.Controls.Add($bar);$script:updateDialog.Controls.Add($msg)
  $script:updateDialog.Show($f)
  $script:updateProcess=Start-Process (Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe') -ArgumentList $argsLine -WindowStyle Hidden -PassThru
  $status.Text='Chapter Updates: checking and preparing release'
 }catch{Close-UpdateProgress;[void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'Chapter Updates')}
}
$updateTimer=New-Object Windows.Forms.Timer
$updateTimer.Interval=500
$updateTimer.Add_Tick({
 if(Test-Path -LiteralPath $script:updateSignal){
  $status.Text='Update verified. Restarting...';Close-UpdateProgress;$updateTimer.Stop();$f.Close();return
 }
 if($script:updateProcess -and $script:updateProcess.HasExited){
  Close-UpdateProgress;$script:updateProcess.Dispose();$script:updateProcess=$null
  $status.Text='Update check finished. See update.log for details.'
 }
})
$updateTimer.Start()
function Show-Launchers {
 $names=@('Steam','Epic Games','Rockstar Games','Ubisoft Connect','EA app','Battle.net','GOG Galaxy','Xbox')
 $patterns=@('Steam','Epic Games','Rockstar Games','Ubisoft Connect','EA app','Battle.net','GOG Galaxy','Xbox')
 $entries=@(Get-ItemProperty @('HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*','HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*','HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*') -ErrorAction SilentlyContinue)
 $lines=@($script:accountStatus)
 for($i=0;$i -lt $names.Count;$i++){ $pattern=$patterns[$i];$found=$entries | Where-Object {$_.DisplayName -like "*$pattern*"} | Select-Object -First 1; if($found){$lines+="$($names[$i]): installation detected"}else{$lines+="$($names[$i]): not confirmed"} }
 $lines+='Other launcher owned libraries require supported account access; no passwords or tokens are read.'
 [void][Windows.Forms.MessageBox]::Show(($lines -join "`r`n"),'Launcher recognition')
}
function Scan-Games {
$script:importError=$null
foreach($g in $script:games){if($g.source -eq "Steam"){$g.installed=$false}}

$status.Text='Scanning launcher libraries on connected drives...';$f.Refresh()
$steamRoots=@();foreach($key in @('HKCU:\Software\Valve\Steam','HKLM:\SOFTWARE\WOW6432Node\Valve\Steam')){$v=Get-ItemProperty $key -ErrorAction SilentlyContinue;if($v.SteamPath){$steamRoots+=$v.SteamPath};if($v.InstallPath){$steamRoots+=$v.InstallPath}}
foreach($drive in [IO.DriveInfo]::GetDrives()){if(!$drive.IsReady -or $drive.DriveType -notin @('Fixed','Removable')){continue};foreach($rel in @('Steam','SteamLibrary','Games\Steam','Games\SteamLibrary','Program Files (x86)\Steam','Program Files\Steam')){$steamRoots+=Join-Path $drive.RootDirectory.FullName $rel}}
foreach($r in @($steamRoots)){ $vdf=Join-Path $r 'steamapps\libraryfolders.vdf';if(Test-Path $vdf){foreach($m in [regex]::Matches((Get-Content $vdf -Raw),'"path"\s+"([^"]+)"')){$steamRoots+=$m.Groups[1].Value.Replace('\\','\')}}}
foreach($r in ($steamRoots | Sort-Object -Unique)){Get-ChildItem (Join-Path $r 'steamapps') -Filter 'appmanifest_*.acf' -ErrorAction SilentlyContinue | ForEach-Object {$s=Get-Content $_.FullName -Raw -Encoding UTF8;$n=[regex]::Match($s,'"name"\s+"([^"]+)"').Groups[1].Value;$id=[regex]::Match($s,'"appid"\s+"(\d+)"').Groups[1].Value;if($id){Add-Game $n "steam://rungameid/$id" 'Steam' $true}}}
Get-ChildItem "$env:ProgramData\Epic\EpicGamesLauncher\Data\Manifests" -Filter '*.item' -ErrorAction SilentlyContinue | ForEach-Object {try{$e=Get-Content $_.FullName -Raw | ConvertFrom-Json;if($e.LaunchExecutable){$p=Join-Path $e.InstallLocation $e.LaunchExecutable;Add-Game $e.DisplayName $p 'Epic' (Test-Path $p)}}catch{}}
foreach($key in @('HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*','HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*','HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*')){Get-ItemProperty $key -ErrorAction SilentlyContinue | Where-Object {$_.Publisher -match 'Ubisoft|Rockstar|Electronic Arts|Activision|Blizzard|GOG|Bethesda' -and $_.InstallLocation -and $_.DisplayName} | ForEach-Object {$p=$_.DisplayIcon -replace ',\d+$','' -replace '"','';if($p -like '*.exe' -and (Test-Path $p) -and $p -notmatch 'unins|setup|uninstall'){Add-Game $_.DisplayName $p $_.Publisher $true}}}
$script:games=@($script:games | Where-Object {!(Is-Extra $_.name)})
Import-SteamOwned
Save-Library;Refresh-Library
$status.Text+=' | '+$script:accountStatus
}
$launcher.Add_SelectedIndexChanged({Refresh-Library});$sort.Add_SelectedIndexChanged({Refresh-Library})
[void](Button 'Scan drives' {Scan-Games});[void](Button 'Play' {Launch-Game});[void](Button 'Favourite' {if($list.SelectedItems.Count){$g=$list.SelectedItems[0].Tag;$g.favorite=!$g.favorite;Save-Library;Refresh-Library}})
[void](Button 'Add game' {$d=New-Object Windows.Forms.OpenFileDialog;$d.Filter='Game executable or shortcut|*.exe;*.lnk';if($d.ShowDialog() -eq 'OK'){Add-Game ([IO.Path]::GetFileNameWithoutExtension($d.FileName)) $d.FileName 'Manual' $true;Save-Library;Refresh-Library}})
[void](Button 'Launchers' {Show-Launchers})
[void](Button 'Check for Updates' {Check-Updates $true})
[void](Button 'Open Playnite' {try{Start-Process 'playnite://playnite/show'}catch{Start-Process 'https://playnite.link/'}})
Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class AfterdarkMediaKeys {
 [DllImport("user32.dll")] static extern void keybd_event(byte key,byte scan,uint flags,UIntPtr extra);
 public static void Send(byte key){keybd_event(key,0,0,UIntPtr.Zero);keybd_event(key,0,2,UIntPtr.Zero);}
}
'@
function Show-Spotify {
 $d=New-Object Windows.Forms.Form;$d.Text='Afterdark Spotify Controls';$d.Size=New-Object Drawing.Size(540,390);$d.StartPosition='CenterParent';$d.BackColor=$f.BackColor;$d.ForeColor=$list.ForeColor;$d.Font=$f.Font
 $p=New-Object Windows.Forms.FlowLayoutPanel;$p.Dock='Fill';$p.Padding=New-Object Windows.Forms.Padding(12);$d.Controls.Add($p)
 $art=New-Object Windows.Forms.PictureBox;$art.Size=New-Object Drawing.Size(150,150);$art.SizeMode='Zoom';$p.Controls.Add($art)
 $track=New-Object Windows.Forms.Label;$track.Width=310;$track.Height=150;$track.Text='Waiting for Spotify media session';$p.Controls.Add($track)
 $p.SetFlowBreak($track,$true)
 $hint=New-Object Windows.Forms.Label;$hint.Width=470;$hint.Height=45;$hint.Text='Playback buttons use Windows media keys.';$p.Controls.Add($hint)
 foreach($name in @('Open Spotify','Previous','Play / Pause','Next')){
  $b=New-Object Windows.Forms.Button;$b.Text=$name;$b.AutoSize=$true;$p.Controls.Add($b)
  $b.Add_Click({param($sender,$e) switch($sender.Text){'Open Spotify'{try{Start-Process 'spotify:' -ErrorAction Stop}catch{Start-Process 'https://open.spotify.com'}};'Previous'{[AfterdarkMediaKeys]::Send(177)};'Play / Pause'{[AfterdarkMediaKeys]::Send(179)};'Next'{[AfterdarkMediaKeys]::Send(176)}}})
 }
 $script:spotifyJob=$null
 $timer=New-Object Windows.Forms.Timer;$timer.Interval=2000
 $timer.Add_Tick({
  if($script:spotifyJob){
   if($script:spotifyJob.State -notin @('Completed','Failed','Stopped')){return}
   $result=Receive-Job $script:spotifyJob -ErrorAction SilentlyContinue | Select-Object -Last 1
   Remove-Job $script:spotifyJob -Force;$script:spotifyJob=$null
   if($result -and $result.Title){
    $track.Text=$result.Title+[Environment]::NewLine+$result.Artist+[Environment]::NewLine+$result.Album
    if($art.Image){$art.Image.Dispose();$art.Image=$null}
    if($result.Art){try{$ms=New-Object IO.MemoryStream(,[Convert]::FromBase64String($result.Art));try{$im=[Drawing.Image]::FromStream($ms);try{$art.Image=New-Object Drawing.Bitmap($im)}finally{$im.Dispose()}}finally{$ms.Dispose()}}catch{}}
   }else{$proc=Get-Process Spotify -ErrorAction SilentlyContinue | Where-Object {$_.MainWindowTitle} | Select-Object -First 1;$track.Text=if($proc){$proc.MainWindowTitle}else{'No Spotify session available'};if($art.Image){$art.Image.Dispose();$art.Image=$null}}
  }
  $script:spotifyJob=Start-Job -ScriptBlock {
   try{
    Add-Type -AssemblyName System.Runtime.WindowsRuntime
    $null=[Windows.Media.Control.GlobalSystemMediaTransportControlsSessionManager,Windows.Media.Control,ContentType=WindowsRuntime]
    $null=[Windows.Media.Control.GlobalSystemMediaTransportControlsSessionMediaProperties,Windows.Media.Control,ContentType=WindowsRuntime]
    $null=[Windows.Storage.Streams.IRandomAccessStreamWithContentType,Windows.Storage.Streams,ContentType=WindowsRuntime]
    $method=[System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object {$_.Name -eq 'AsTask' -and $_.IsGenericMethodDefinition -and $_.GetParameters().Count -eq 1 -and $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1'} | Select-Object -First 1
    function Await($op,$type){$task=$method.MakeGenericMethod($type).Invoke($null,@($op));if(!$task.Wait(5000)){throw 'Media request timed out'};$task.Result}
    $manager=Await ([Windows.Media.Control.GlobalSystemMediaTransportControlsSessionManager]::RequestAsync()) ([Windows.Media.Control.GlobalSystemMediaTransportControlsSessionManager])
    $session=$manager.GetSessions() | Where-Object {$_.SourceAppUserModelId -match 'Spotify'} | Select-Object -First 1
    if(!$session){return}
    $media=Await ($session.TryGetMediaPropertiesAsync()) ([Windows.Media.Control.GlobalSystemMediaTransportControlsSessionMediaProperties])
    $encoded=$null
    if($media.Thumbnail){try{$stream=Await ($media.Thumbnail.OpenReadAsync()) ([Windows.Storage.Streams.IRandomAccessStreamWithContentType]);try{$net=[System.IO.WindowsRuntimeStreamExtensions]::AsStreamForRead($stream);$mem=New-Object IO.MemoryStream;try{if($stream.Size -le 4194304){$net.CopyTo($mem);$encoded=[Convert]::ToBase64String($mem.ToArray())}}finally{$mem.Dispose();$net.Dispose()}}finally{$stream.Dispose()}}catch{}}
    [pscustomobject]@{Title=$media.Title;Artist=$media.Artist;Album=$media.AlbumTitle;Art=$encoded}
   }catch{}
  }
 })
 $timer.Start()
 try{[void]$d.ShowDialog($f)}finally{$timer.Stop();$timer.Dispose();if($script:spotifyJob){Remove-Job $script:spotifyJob -Force -ErrorAction SilentlyContinue};if($art.Image){$art.Image.Dispose()};$d.Dispose()}
}
[void](Button 'Spotify controls' {Show-Spotify})
[void](Button 'Previous track' {[AfterdarkMediaKeys]::Send(177)})
[void](Button 'Play / Pause' {[AfterdarkMediaKeys]::Send(179)})
[void](Button 'Next track' {[AfterdarkMediaKeys]::Send(176)})
[void](Button 'Open Spotify' {try{Start-Process 'spotify:' -ErrorAction Stop}catch{Start-Process 'https://open.spotify.com'}})
$script:spotifyTitle=New-Object Windows.Forms.Label
$script:spotifyTitle.Width=300;$script:spotifyTitle.Height=35;$script:spotifyTitle.Text='Spotify: waiting for playback'
$top.Controls.Add($script:spotifyTitle)
$spotifyTimer=New-Object Windows.Forms.Timer;$spotifyTimer.Interval=1500
$spotifyTimer.Add_Tick({$proc=Get-Process Spotify -ErrorAction SilentlyContinue | Where-Object {$_.MainWindowTitle} | Select-Object -First 1;if($proc){$script:spotifyTitle.Text=$proc.MainWindowTitle}else{$script:spotifyTitle.Text='Spotify: not open'}})
$spotifyTimer.Start()
$f.Add_FormClosed({$spotifyTimer.Stop();$spotifyTimer.Dispose()})
[void](Button 'Remove' {if($list.SelectedItems.Count){$g=$list.SelectedItems[0].Tag;$script:games=@($script:games | Where-Object {$_.target -ne $g.target});Save-Library;Refresh-Library}})
function Theme-Color($hex){
 if($hex -match '^#([0-9a-f])([0-9a-f])([0-9a-f])$'){$hex='#'+($Matches[1]*2)+($Matches[2]*2)+($Matches[3]*2)}
 return [Drawing.ColorTranslator]::FromHtml($hex)
}
function Apply-Theme {
 if($theme.SelectedIndex -lt 0){return}
 $t=$themes[$theme.SelectedIndex]
 $bg=Theme-Color $t.colors[2];$accent=Theme-Color $t.colors[0];$highlight=Theme-Color $t.colors[1]
 $fg=[Drawing.Color]::WhiteSmoke
 $control=[Drawing.Color]::FromArgb([int]($bg.R*.8+$accent.R*.2),[int]($bg.G*.8+$accent.G*.2),[int]($bg.B*.8+$accent.B*.2))
 $f.BackColor=$bg;$top.BackColor=$bg;$list.BackColor=$bg;$list.ForeColor=$fg;$status.BackColor=$bg;$status.ForeColor=$highlight
 foreach($panel in @($top,$sidebar,$radio)){if(!$panel){continue};$panel.BackColor=$bg;foreach($c in $panel.Controls){
  $c.BackColor=$control;$c.ForeColor=$fg
  if($c -is [Windows.Forms.Button]){$c.UseVisualStyleBackColor=$false;$c.FlatAppearance.BorderColor=$accent;$c.FlatAppearance.MouseOverBackColor=$bg}
  if($c -is [Windows.Forms.ComboBox]){$c.FlatStyle='Flat'}
 }
 }
 if($sidebar -and $radio){
  $isMC=$t.name -eq 'Ruthless 1% Clubhouse'
  foreach($panel in @($sidebar,$radio)){
   $panel.BackgroundImage=if($isMC){$script:mcLeather}else{$null}
   $panel.BackgroundImageLayout='Tile'
   foreach($c in $panel.Controls){
    if($c -is [Windows.Forms.Button]){
     $c.FlatAppearance.BorderSize=if($isMC){2}else{1}
     if($isMC){$c.BackColor=[Drawing.Color]::FromArgb(25,23,23);$c.ForeColor=[Drawing.Color]::FromArgb(224,217,202);$c.FlatAppearance.BorderColor=[Drawing.Color]::FromArgb(151,45,45);$c.FlatAppearance.MouseOverBackColor=[Drawing.Color]::FromArgb(65,31,31)}
    }
   }
   $panel.Invalidate()
  }
  if($brand -and $isMC){$brand.BackColor=[Drawing.Color]::FromArgb(22,22,22);$brand.ForeColor=[Drawing.Color]::FromArgb(192,187,177)}
 }
 if($motion){
  $motion.BackColor=$bg
  [AfterdarkLibraryMotion]::Icon=$null
  [AfterdarkLibraryMotion]::SecondIcon=$null
  if($script:themeImage){$script:themeImage.Dispose();$script:themeImage=$null}
  if($script:secondPatch){$script:secondPatch.Dispose();$script:secondPatch=$null}
  if($t.name -eq 'Ruthless 1% Clubhouse'){
   $patches=@()
   foreach($leaf in @('3c921187-b782-48ff-a76e-0ab79447720f.png','e241bc0e-ceb7-40a6-a82f-b40d09a3e4b5.png')){
    try{
     $dir=Join-Path $root 'mc-patches';[void](New-Item -ItemType Directory -Force -Path $dir)
     $p=Join-Path $dir $leaf
     if(!(Test-Path -LiteralPath $p)){
      [Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12
      Invoke-WebRequest -UseBasicParsing -Uri ('https://raw.githubusercontent.com/C13ANK1LL01/Afterdark-Gaming-Hub/84ce4eba8e31d96ab1791b7b47ae275b0f8ff0ee/'+$leaf) -OutFile ($p+'.tmp') -TimeoutSec 20
      Move-Item -LiteralPath ($p+'.tmp') -Destination $p -Force
     }
     $im=[Drawing.Image]::FromFile($p)
     try{$patches+=,(New-Object Drawing.Bitmap($im))}finally{$im.Dispose()}
    }catch{$status.Text='MC patch unavailable: '+$_.Exception.Message}
   }
   if($patches.Count -gt 0){$script:themeImage=$patches[0]}elseif($badge -and $badge.Image){$script:themeImage=New-Object Drawing.Bitmap($badge.Image)}
   if($patches.Count -gt 1){$script:secondPatch=$patches[1]}
  }
  elseif($t.icon){$leaf=[IO.Path]::GetFileName($t.icon);foreach($candidate in @(($leaf+'.png'),([IO.Path]::ChangeExtension($leaf,'png')),$leaf)){ $p=Join-Path (Join-Path $root 'theme-icons') $candidate;if(Test-Path -LiteralPath $p){try{$script:themeImage=[Drawing.Image]::FromFile($p);break}catch{}}}}
  [AfterdarkLibraryMotion]::Icon=$script:themeImage
  [AfterdarkLibraryMotion]::SecondIcon=$script:secondPatch
  $motion.Invalidate()
 }
 Set-Content (Join-Path $root 'theme.txt') $t.name -Encoding UTF8
}
function Show-Dashboard {
 $installed=@($script:games | Where-Object {$_.installed}).Count
 $fav=@($script:games | Where-Object {$_.favorite}).Count
 $recent=@($script:games | Where-Object {$_.last} | Sort-Object last -Descending | Select-Object -First 10)
 $d=New-Object Windows.Forms.Form
 $d.Text='Afterdark Dashboard';$d.Size=New-Object Drawing.Size(620,560);$d.StartPosition='CenterParent';$d.BackColor=$f.BackColor;$d.ForeColor=$list.ForeColor;$d.Font=$f.Font
 $content=New-Object Windows.Forms.TextBox
 $content.Multiline=$true;$content.ReadOnly=$true;$content.Dock='Fill';$content.ScrollBars='Vertical';$content.BackColor=$list.BackColor;$content.ForeColor=$list.ForeColor
 $lines=@('YOUR GAMING LIBRARY','',('Total games: '+$script:games.Count),('Installed: '+$installed),('Not installed: '+($script:games.Count-$installed)),('Favourites: '+$fav),'','LAUNCHERS')
 foreach($g in ($script:games | Group-Object source | Sort-Object Count -Descending)){$lines+=($g.Name+': '+$g.Count)}
 $lines+=@('','RECENTLY PLAYED')
 foreach($g in $recent){$lines+=($g.name+' - '+$g.last)}
 $content.Lines=[string[]]$lines;$d.Controls.Add($content)
 $stats=New-Object Windows.Forms.FlowLayoutPanel;$stats.Dock='Top';$stats.Height=100;$stats.Padding=New-Object Windows.Forms.Padding(8)
 foreach($entry in @(@{name='Total';value=$script:games.Count},@{name='Installed';value=$installed},@{name='Favourites';value=$fav})){
  $tile=New-Object Windows.Forms.Label;$tile.Size=New-Object Drawing.Size(180,75);$tile.TextAlign='MiddleCenter';$tile.Font=New-Object Drawing.Font('Segoe UI',16);$tile.Text=($entry.name+"`r`n"+$entry.value);$tile.BackColor=$top.Controls[0].BackColor;$stats.Controls.Add($tile)
 }
 $d.Controls.Add($stats);$stats.BringToFront();[void]$d.ShowDialog($f);$d.Dispose()
}
function Show-Settings {
 $d=New-Object Windows.Forms.Form;$d.Text='Afterdark Settings';$d.Size=New-Object Drawing.Size(500,650);$d.StartPosition='CenterParent';$d.BackColor=$f.BackColor;$d.ForeColor=$list.ForeColor;$d.Font=$f.Font
 $p=New-Object Windows.Forms.FlowLayoutPanel;$p.Dock='Fill';$p.FlowDirection='TopDown';$p.WrapContents=$false;$p.AutoScroll=$true;$p.Padding=New-Object Windows.Forms.Padding(16);$d.Controls.Add($p)
 $l=New-Object Windows.Forms.Label;$l.AutoSize=$true;$l.Text='Gaming Hub v2.7.7';$p.Controls.Add($l)
 $pick=New-Object Windows.Forms.ComboBox;$pick.DropDownStyle='DropDownList';$pick.Width=350;foreach($name in $theme.Items){[void]$pick.Items.Add($name)};$pick.SelectedIndex=$theme.SelectedIndex;$p.Controls.Add($pick)
 $pick.Add_SelectedIndexChanged({$theme.SelectedIndex=$pick.SelectedIndex;$d.BackColor=$f.BackColor})
 $check=New-Object Windows.Forms.CheckBox;$check.Text='Animated game icons';$check.AutoSize=$true;$check.Checked=$script:motionEnabled;$p.Controls.Add($check)
 $check.Add_CheckedChanged({$script:motionEnabled=$check.Checked;[AfterdarkLibraryMotion]::Enabled=$script:motionEnabled;Set-Content $motionPref $(if($check.Checked){'on'}else{'off'});$motion.Invalidate()})
 $speed=New-Object Windows.Forms.ComboBox;$speed.DropDownStyle='DropDownList';$speed.Width=350;[void]$speed.Items.AddRange(@('Slow motion','Normal motion','Fast motion'));$speed.SelectedIndex=$script:motionSpeed-1;$p.Controls.Add($speed)
 $speed.Add_SelectedIndexChanged({$script:motionSpeed=$speed.SelectedIndex+1;Set-Content (Join-Path $root 'motion-speed.txt') $script:motionSpeed})
 foreach($setting in @('Icon opacity','Icon size','Cover size')){
  $caption=New-Object Windows.Forms.Label;$caption.Text=$setting;$caption.AutoSize=$true;$p.Controls.Add($caption)
  $bar=New-Object Windows.Forms.TrackBar;$bar.Width=350;$bar.Tag=$setting
  switch($setting){'Icon opacity'{$bar.Minimum=10;$bar.Maximum=100;$bar.Value=$script:iconOpacity};'Icon size'{$bar.Minimum=32;$bar.Maximum=96;$bar.Value=$script:iconSize};'Cover size'{$bar.Minimum=80;$bar.Maximum=180;$bar.Value=$script:coverWidth}}
  $p.Controls.Add($bar)
  $bar.Add_ValueChanged({param($sender,$e) switch($sender.Tag){
   'Icon opacity'{$script:iconOpacity=$sender.Value;[AfterdarkLibraryMotion]::Opacity=$script:iconOpacity/100.0}
   'Icon size'{$script:iconSize=$sender.Value;[AfterdarkLibraryMotion]::IconSize=$script:iconSize}
   'Cover size'{$script:coverWidth=$sender.Value}
  };Save-VisualSettings;$list.Invalidate()})
 }
 $note=New-Object Windows.Forms.Label;$note.Text='Cover size applies after restart.';$note.AutoSize=$true;$p.Controls.Add($note)
 $auto=New-Object Windows.Forms.CheckBox;$auto.Text='Check for updates on startup';$auto.AutoSize=$true;$auto.Checked=(!(Test-Path (Join-Path $root 'auto-update.txt')) -or ((Get-Content (Join-Path $root 'auto-update.txt') -Raw).Trim() -ne 'off'));$p.Controls.Add($auto)
 $auto.Add_CheckedChanged({param($sender,$e) Set-Content (Join-Path $root 'auto-update.txt') $(if($sender.Checked){'on'}else{'off'})})
 foreach($label in @('Restore previous version','Update history','Open recovery folder','Release notes','Back up library now','Open backup folder','Check for Updates')){
  $btn=New-Object Windows.Forms.Button;$btn.Text=$label;$btn.AutoSize=$true;$btn.FlatStyle='Flat';$p.Controls.Add($btn)
  $btn.Add_Click({param($sender,$eventArgs) switch($sender.Text){'Restore previous version'{$d.Close();Restore-PreviousVersion};'Update history'{Show-UpdateHistory};'Open recovery folder'{Start-Process explorer.exe -ArgumentList ('"'+$root+'"')};'Release notes'{[void][Windows.Forms.MessageBox]::Show('2.7.7: caches small falling icon images and reduces game cover drawing overhead, especially in maximised windows.','Release notes')};'Back up library now'{Backup-Library -Manual;[void][Windows.Forms.MessageBox]::Show('Backup saved.','Backup')};'Open backup folder'{Backup-Library;$dir=Join-Path $root 'backups';if(Test-Path $dir){Start-Process explorer.exe -ArgumentList ('"'+$dir+'"')}};'Check for Updates'{$d.Close();Check-Updates $true}}})
 }
 [void]$d.ShowDialog($f);$d.Dispose()
}
[void](Button 'Dashboard' {Show-Dashboard})
[void](Button 'Settings' {Show-Settings})
$theme.Add_SelectedIndexChanged({Apply-Theme})
$searchTimer=New-Object Windows.Forms.Timer;$searchTimer.Interval=300;$searchTimer.Add_Tick({$searchTimer.Stop();Refresh-Library});$search.Add_TextChanged({$searchTimer.Stop();$searchTimer.Start()});$f.Add_FormClosed({$searchTimer.Stop();$searchTimer.Dispose()});$filter.Add_SelectedIndexChanged({Refresh-Library});$list.Add_DoubleClick({Launch-Game});$saved=Join-Path $root 'theme.txt';$idx=0;if(Test-Path $saved){$idx=[Math]::Max(0,$theme.Items.IndexOf((Get-Content $saved -Raw).Trim()))};$theme.SelectedIndex=$idx;Refresh-Library;$f.Add_Shown({$status.Text+=' | Cached library';$syncTimer.Start();$artTimer.Start()});
$syncTimer=New-Object Windows.Forms.Timer;$syncTimer.Interval=3000
$syncTimer.Add_Tick({try{$export=Join-Path $env:LOCALAPPDATA 'AfterdarkGamingHubBridge\library.json';if((Test-Path $export) -and ((Get-Item -LiteralPath $export).LastWriteTimeUtc.Ticks -ne $script:libraryStamp)){Import-SteamOwned;Save-Library;Refresh-Library;$status.Text+=' | '+$script:accountStatus};Read-Art}catch{$status.Text='Sync error: '+$_.Exception.Message}})
$artTimer=New-Object Windows.Forms.Timer;$artTimer.Interval=150
$artTimer.Add_Tick({if($f.WindowState -eq 'Minimized' -or !$f.Visible -or $list.View -ne 'LargeIcon' -or !$list.Items.Count){return};try{$bounds=$list.ClientRectangle;$loaded=0;$checked=0;while($checked -lt 120 -and $loaded -lt 2){if($script:coverCursor -ge $list.Items.Count){$script:coverCursor=0};$item=$list.Items[$script:coverCursor];$script:coverCursor++;$checked++;if($item.ImageIndex -lt 0 -and !$script:missingArt.ContainsKey(([string]$item.Tag.target -replace '^playnite://playnite/start/','')) -and $bounds.IntersectsWith($item.Bounds)){$item.ImageIndex=Cover-Index $item.Tag;$loaded++}}}catch{$status.Text='Artwork error: '+$_.Exception.Message}})

# Check the feed in a background job; invoke the existing verified installer only for a newer version.
$script:startupJob=$null
$startupTimer=New-Object Windows.Forms.Timer
$startupTimer.Interval=1000
$startupTimer.Add_Tick({
 if(!$script:startupJob){return}
 if($script:startupJob.State -in @('Completed','Failed','Stopped')){
  $startupTimer.Stop()
  $available=Receive-Job -Job $script:startupJob -ErrorAction SilentlyContinue
  Remove-Job -Job $script:startupJob -Force -ErrorAction SilentlyContinue
  $script:startupJob=$null
  if($available -contains $true){Check-Updates $true}
 }
})
$f.Add_Shown({
 $cfg=Join-Path $root 'update-feed.txt'
 if((Test-Path -LiteralPath $cfg) -and (!(Test-Path (Join-Path $root 'auto-update.txt')) -or ((Get-Content (Join-Path $root 'auto-update.txt') -Raw).Trim() -ne 'off'))){
  $script:startupJob=Start-Job -ArgumentList $cfg -ScriptBlock {
   param($config)
   try {
    [Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12
    $uri=(Get-Content -LiteralPath $config -Raw).Trim()
    if($uri -match '^https://'){
     $builder=New-Object System.UriBuilder($uri);$builder.Query='refresh='+[guid]::NewGuid().ToString('N');$manifest=Invoke-RestMethod -Uri $builder.Uri -TimeoutSec 20
     [version]$manifest.version -gt [version]'2.7.7'
    }
   }catch{}
  }
  $startupTimer.Start()
 }
})
# Draw animated icons behind game covers.
$motion=$list
$script:themeImage=$null
$script:motionSpeed=1
if(Test-Path (Join-Path $root 'motion-speed.txt')){try{$script:motionSpeed=[Math]::Max(1,[Math]::Min(3,[int](Get-Content (Join-Path $root 'motion-speed.txt') -Raw)))}catch{}}
$motionPref=Join-Path $root 'motion.txt'
$script:motionEnabled=!( (Test-Path $motionPref) -and ((Get-Content $motionPref -Raw).Trim() -eq 'off'))
Add-Type -ReferencedAssemblies System.Windows.Forms,System.Drawing -TypeDefinition @'
using System;
using System.Drawing;
using System.Drawing.Imaging;
using System.Windows.Forms;
public static class AfterdarkLibraryMotion {
 public static Image Icon;
 public static Image SecondIcon;
 public static long Phase;
 public static bool Enabled;
 public static float Opacity=.50f;
 public static int IconSize=64;
 const int LaneCount=9;
 static double position;

 static Bitmap firstSprite, secondSprite;
 static Image cachedIcon, cachedSecondIcon;
 static float cachedOpacity;
 static int cachedSize;

 public static void ClearSprites(){
  if(firstSprite!=null) firstSprite.Dispose();
  if(secondSprite!=null) secondSprite.Dispose();
  firstSprite=secondSprite=null;
  cachedIcon=cachedSecondIcon=null;
 }

 static Bitmap MakeSprite(Image image){
  if(image==null) return null;
  int width=image.Width>=image.Height ? IconSize : Math.Max(1,IconSize*image.Width/image.Height);
  int height=image.Height>=image.Width ? IconSize : Math.Max(1,IconSize*image.Height/image.Width);
  var sprite=new Bitmap(width,height,PixelFormat.Format32bppPArgb);
  using(var graphics=Graphics.FromImage(sprite))
  using(var attributes=new ImageAttributes()){
   graphics.InterpolationMode=System.Drawing.Drawing2D.InterpolationMode.HighQualityBicubic;
   var colors=new ColorMatrix();
   colors.Matrix33=Opacity;
   attributes.SetColorMatrix(colors);
   attributes.SetWrapMode(System.Drawing.Drawing2D.WrapMode.TileFlipXY);
   graphics.DrawImage(image,new Rectangle(0,0,width,height),0,0,image.Width,image.Height,GraphicsUnit.Pixel,attributes);
  }
  return sprite;
 }

 static void EnsureSprites(){
  if(cachedIcon==Icon && cachedSecondIcon==SecondIcon && cachedOpacity==Opacity && cachedSize==IconSize) return;
  ClearSprites();
  firstSprite=MakeSprite(Icon);
  secondSprite=MakeSprite(SecondIcon);
  cachedIcon=Icon;
  cachedSecondIcon=SecondIcon;
  cachedOpacity=Opacity;
  cachedSize=IconSize;
 }

 static Bitmap LaneImage(int lane){
  return lane%2==1 && secondSprite!=null ? secondSprite : firstSprite;
 }

 static Rectangle IconBounds(Size viewport, int lane, long phase, Image image){
  int cycle=viewport.Height+2*IconSize;
  int x=(2*lane+1)*viewport.Width/(2*LaneCount)-image.Width/2;
  int y=(int)((phase+lane*97)%cycle)-IconSize;
  return new Rectangle(x,y,image.Width,image.Height);
 }

 public static void Advance(ListView v,double elapsedSeconds,int speed){
  EnsureSprites();
  position+=elapsedSeconds*30*speed;
  long next=(long)position;

  long previous=Phase;
  Phase=next;
  var viewport=v.ClientSize;
  for(int lane=0;lane<LaneCount;lane++){
   var image=LaneImage(lane);
   var before=IconBounds(viewport,lane,previous,image);
   var after=IconBounds(viewport,lane,next,image);
   before.Inflate(2,2);
   after.Inflate(2,2);
   v.Invalidate(before);
   v.Invalidate(after);
  }
 }
 [System.Runtime.InteropServices.DllImport("user32.dll", CharSet=System.Runtime.InteropServices.CharSet.Auto)]
 static extern IntPtr SendMessage(IntPtr hwnd,int msg,IntPtr w,IntPtr l);
 static void Buffer(ListView v){
  SendMessage(v.Handle,0x1036,(IntPtr)0x10000,(IntPtr)0x10000);
 }
 public static void Attach(ListView v) {
  v.HandleCreated += (s,e)=>Buffer(v);
  Buffer(v);
  v.OwnerDraw=true;
  v.DrawColumnHeader += (s,e)=> {e.DrawDefault=true;};
  v.DrawItem += (s,e)=> {
   if(v.View==View.Details)return;
   Paint(v,e.Graphics,e.Bounds,e.Item.Selected);
   int ix=e.Item.ImageIndex;
   if(v.LargeImageList!=null && ix>=0 && ix<v.LargeImageList.Images.Count){
    int width=v.LargeImageList.ImageSize.Width;
    v.LargeImageList.Draw(e.Graphics,e.Bounds.X+(e.Bounds.Width-width)/2,e.Bounds.Y,ix);
   }
   int h=v.LargeImageList==null?0:v.LargeImageList.ImageSize.Height;
   var r=new Rectangle(e.Bounds.X,e.Bounds.Y+h,e.Bounds.Width,Math.Max(1,e.Bounds.Height-h));
   TextRenderer.DrawText(e.Graphics,e.Item.Text,v.Font,r,e.Item.Selected?SystemColors.HighlightText:v.ForeColor,TextFormatFlags.HorizontalCenter|TextFormatFlags.EndEllipsis|TextFormatFlags.WordBreak);
  };
  v.DrawSubItem += (s,e)=> {
   if(v.View!=View.Details)return;
   Paint(v,e.Graphics,e.Bounds,e.Item.Selected);
   var r=e.Bounds;r.Inflate(-4,0);
   TextRenderer.DrawText(e.Graphics,e.SubItem.Text,v.Font,r,e.Item.Selected?SystemColors.HighlightText:v.ForeColor,TextFormatFlags.VerticalCenter|TextFormatFlags.EndEllipsis|TextFormatFlags.SingleLine);
  };
 }
 static void Paint(ListView v,Graphics g,Rectangle r,bool selected){
  using(var brush=new SolidBrush(selected?SystemColors.Highlight:v.BackColor))g.FillRectangle(brush,r);
  if(!Enabled||Icon==null||selected)return;
  EnsureSprites();
  var viewport=v.ClientSize;
  var state=g.Save();
  g.SetClip(r,System.Drawing.Drawing2D.CombineMode.Intersect);
  try{
   g.InterpolationMode=System.Drawing.Drawing2D.InterpolationMode.Bilinear;
   float fraction=(float)(position-Phase);
   for(int lane=0;lane<LaneCount;lane++){
    var sprite=LaneImage(lane);
    var destination=IconBounds(viewport,lane,Phase,sprite);
    var visibleBounds=destination;
    visibleBounds.Height+=1;
    if(r.IntersectsWith(visibleBounds)){
     g.DrawImage(sprite,destination.X,destination.Y+fraction,destination.Width,destination.Height);
    }
   }
  }finally{g.Restore(state);}
 }
}
'@
[AfterdarkLibraryMotion]::Opacity=$script:iconOpacity/100.0
[AfterdarkLibraryMotion]::IconSize=$script:iconSize
[AfterdarkLibraryMotion]::Enabled=$script:motionEnabled
[AfterdarkLibraryMotion]::Attach($list)
$motionTimer=New-Object Windows.Forms.Timer
$motionTimer.Interval=15
$motionClock=[System.Diagnostics.Stopwatch]::StartNew()
$motionTimer.Add_Tick({
 $elapsed=[Math]::Min(0.25,$motionClock.Elapsed.TotalSeconds)
 $motionClock.Restart()
 if($script:motionEnabled -and $script:themeImage -and $f.WindowState -ne 'Minimized' -and $f.Visible){[AfterdarkLibraryMotion]::Advance($list,$elapsed,$script:motionSpeed)}
})
[void](Button 'Motion on/off' {$script:motionEnabled=!$script:motionEnabled;[AfterdarkLibraryMotion]::Enabled=$script:motionEnabled;Set-Content $motionPref $(if($script:motionEnabled){'on'}else{'off'});$motion.Invalidate()})
# Reorganise existing controls without replacing their event handlers.
$sidebar=New-Object Windows.Forms.FlowLayoutPanel
$sidebar.Dock='Left';$sidebar.Width=210;$sidebar.FlowDirection='TopDown';$sidebar.WrapContents=$false;$sidebar.AutoScroll=$true;$sidebar.Padding=New-Object Windows.Forms.Padding(10)
$radio=New-Object Windows.Forms.FlowLayoutPanel
$radio.Dock='Bottom';$radio.Height=54;$radio.WrapContents=$false;$radio.AutoScroll=$true;$radio.Padding=New-Object Windows.Forms.Padding(8)
$brand=New-Object Windows.Forms.Label;$brand.Text="C13ANK1LL AFTERDARK MC`r`nBORN RUTHLESS  |  1%";$brand.Width=180;$brand.Height=65;$brand.TextAlign='MiddleCenter';$brand.Font=New-Object Drawing.Font('Georgia',12,[Drawing.FontStyle]::Bold)
$badge=New-Object Windows.Forms.PictureBox
$badge.Width=180;$badge.Height=110;$badge.SizeMode='Zoom'
$badge.Image=New-Object Drawing.Bitmap(360,220)
$gfx=[Drawing.Graphics]::FromImage($badge.Image)
$gfx.SmoothingMode='AntiAlias'
$gfx.Clear([Drawing.Color]::FromArgb(16,16,16))
$ink=New-Object Drawing.SolidBrush([Drawing.Color]::FromArgb(224,217,202))
$red=New-Object Drawing.Pen([Drawing.Color]::FromArgb(139,41,41),5)
$silver=New-Object Drawing.Pen([Drawing.Color]::FromArgb(170,164,152),3)
$letter=New-Object Drawing.Font('Georgia',20,[Drawing.FontStyle]::Bold)
$small=New-Object Drawing.Font('Georgia',14,[Drawing.FontStyle]::Bold)
$center=New-Object Drawing.StringFormat;$center.Alignment='Center'
try{
 $gfx.DrawRectangle($silver,8,8,344,204)
 $gfx.DrawArc($red,55,15,250,120,195,150)
 $gfx.DrawString('C13ANK1LL',$letter,$ink,[Drawing.RectangleF]::new(0,25,360,40),$center)
 $gfx.DrawPolygon($silver,[Drawing.Point[]]@([Drawing.Point]::new(180,66),[Drawing.Point]::new(230,112),[Drawing.Point]::new(180,158),[Drawing.Point]::new(130,112)))
 $gfx.DrawString('1%',$letter,$ink,[Drawing.RectangleF]::new(130,92,100,42),$center)
 $gfx.DrawString('MC',$small,$ink,[Drawing.RectangleF]::new(245,100,65,35),$center)
 $gfx.DrawString('AFTERDARK',$letter,$ink,[Drawing.RectangleF]::new(0,169,360,40),$center)
}finally{$gfx.Dispose();$ink.Dispose();$red.Dispose();$silver.Dispose();$letter.Dispose();$small.Dispose();$center.Dispose()}
# Use the approved full embroidered patch for the clubhouse header.
$badge.Height=170
$patchPref=Join-Path $root 'clubhouse-patch.txt'
function Set-ClubhousePatch([string]$name){
try{
 $dir=Join-Path $root 'mc-patches';[void](New-Item -ItemType Directory -Force -Path $dir)
 $leaf=if($name -eq 'Holy Cross'){'e241bc0e-ceb7-40a6-a82f-b40d09a3e4b5.png'}else{'3c921187-b782-48ff-a76e-0ab79447720f.png'}
 $p=Join-Path $dir $leaf
 if(!(Test-Path -LiteralPath $p)){
  [Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12
  Invoke-WebRequest -UseBasicParsing -Uri ('https://raw.githubusercontent.com/C13ANK1LL01/Afterdark-Gaming-Hub/84ce4eba8e31d96ab1791b7b47ae275b0f8ff0ee/'+$leaf) -OutFile ($p+'.tmp') -TimeoutSec 20
  Move-Item -LiteralPath ($p+'.tmp') -Destination $p -Force
 }
 $im=[Drawing.Image]::FromFile($p)
 try{$replacement=New-Object Drawing.Bitmap($im)}finally{$im.Dispose()}
 $previous=$badge.Image;$badge.Image=$replacement;if($previous){$previous.Dispose()}
 Set-Content -LiteralPath $patchPref -Value $name -Encoding UTF8
 return $true
}catch{return $false}
}
$choice='Cross of Malta'
if(Test-Path -LiteralPath $patchPref){$saved=(Get-Content -LiteralPath $patchPref -Raw).Trim();if($saved -in @('Cross of Malta','Holy Cross')){$choice=$saved}}
[void](Set-ClubhousePatch $choice)
$sidebar.Controls.Add($badge)
$patchPicker=New-Object Windows.Forms.ComboBox
$patchPicker.Width=180;$patchPicker.DropDownStyle='DropDownList'
[void]$patchPicker.Items.AddRange(@('Cross of Malta','Holy Cross'))
$patchPicker.SelectedItem=$choice
$patchPicker.Add_SelectionChangeCommitted({
 if(!(Set-ClubhousePatch ([string]$patchPicker.SelectedItem))){
  [void][Windows.Forms.MessageBox]::Show('Could not load the selected patch. Check your internet connection and try again.','Clubhouse patch')
  if(Test-Path -LiteralPath $patchPref){$patchPicker.SelectedItem=(Get-Content -LiteralPath $patchPref -Raw).Trim()}
 }
})
$sidebar.Controls.Add($patchPicker)
$sidebar.Controls.Add($brand)
$f.Add_FormClosed({if($badge.Image){$badge.Image.Dispose()}})
$brand.Height=55
$brand.Text="BORN RUTHLESS`r`nAFTERDARK MC"
$brand.BorderStyle='FixedSingle'
$sidebarPref=Join-Path $root 'sidebar.txt'
$collapse=New-Object Windows.Forms.Button
$collapse.Text='Hide clubhouse';$collapse.AutoSize=$true;$collapse.Height=35;$collapse.FlatStyle='Flat'
$collapse.Add_Click({
 $sidebar.Visible=!$sidebar.Visible
 $collapse.Text=if($sidebar.Visible){'Hide clubhouse'}else{'Show clubhouse'}
 Set-Content -LiteralPath $sidebarPref $(if($sidebar.Visible){'open'}else{'closed'})
})
$top.Controls.Add($collapse)
if((Test-Path $sidebarPref) -and ((Get-Content $sidebarPref -Raw).Trim() -eq 'closed')){$sidebar.Visible=$false;$collapse.Text='Show clubhouse'}
$navNames=@{'Dashboard'='Clubhouse';'Launchers'='Road Captain';'Settings'='Workshop';'Check for Updates'='Chapter Updates';'Open Playnite'='Open Playnite';'Scan drives'='Scan drives';'Add game'='Add game';'Remove'='Remove';'Motion on/off'='Motion on/off'}
$radioNames=@{'Spotify controls'='Outlaw Radio';'Previous track'='Previous';'Play / Pause'='Play / Pause';'Next track'='Next';'Open Spotify'='Open Spotify'}
$navButtons=@{}
$radioButtons=@{}
foreach($c in @($top.Controls)){
 if($c -is [Windows.Forms.Button] -and $navNames.ContainsKey($c.Text)){
  $old=$c.Text;$c.Text=$navNames[$old];$c.AutoSize=$false;$c.Width=180;$c.Height=36;$navButtons[$old]=$c
 }elseif($c -is [Windows.Forms.Button] -and $radioNames.ContainsKey($c.Text)){
  $old=$c.Text;$c.Text=$radioNames[$old];$radioButtons[$old]=$c
 }
}
foreach($key in @('Dashboard','Launchers','Open Playnite','Scan drives','Add game','Remove','Settings','Motion on/off','Check for Updates')){if($navButtons.ContainsKey($key)){$sidebar.Controls.Add($navButtons[$key])}}
$garage=New-Object Windows.Forms.Button;$garage.Text='The Garage';$garage.Width=180;$garage.Height=36;$garage.FlatStyle='Flat';$garage.Add_Click({$filter.SelectedIndex=0;$search.Clear()});$sidebar.Controls.Add($garage);$sidebar.Controls.SetChildIndex($garage,4)
$wanted=New-Object Windows.Forms.Button;$wanted.Text='Most Wanted';$wanted.Width=180;$wanted.Height=36;$wanted.FlatStyle='Flat';$wanted.Add_Click({$filter.SelectedItem='Favourites'});$sidebar.Controls.Add($wanted);$sidebar.Controls.SetChildIndex($wanted,5)
foreach($key in @('Spotify controls','Previous track','Play / Pause','Next track','Open Spotify')){if($radioButtons.ContainsKey($key)){$radio.Controls.Add($radioButtons[$key])}}
$radioArt=New-Object Windows.Forms.PictureBox
$radioArt.Size=New-Object Drawing.Size(48,48);$radioArt.SizeMode='Zoom'
$radio.Height=68
$radio.Controls.Add($radioArt);$radio.Controls.SetChildIndex($radioArt,0)
$radio.Controls.Add($script:spotifyTitle)
$script:spotifyTitle.Width=340;$script:spotifyTitle.Height=48
$spotifyTimer.Stop()
$script:radioJob=$null
$radioTimer=New-Object Windows.Forms.Timer;$radioTimer.Interval=3500
$radioTimer.Add_Tick({
 if($script:radioJob){
  if($script:radioJob.State -notin @('Completed','Failed','Stopped')){return}
  $result=Receive-Job $script:radioJob -ErrorAction SilentlyContinue | Select-Object -Last 1
  Remove-Job $script:radioJob -Force;$script:radioJob=$null
  if($result -and $result.Title){
   $script:spotifyTitle.Text=$result.Title+[Environment]::NewLine+$result.Artist
   if($radioArt.Image){$radioArt.Image.Dispose();$radioArt.Image=$null}
   if($result.Art){try{$ms=New-Object IO.MemoryStream(,[Convert]::FromBase64String($result.Art));try{$im=[Drawing.Image]::FromStream($ms);try{$radioArt.Image=New-Object Drawing.Bitmap($im)}finally{$im.Dispose()}}finally{$ms.Dispose()}}catch{}}
  }else{
   $proc=Get-Process Spotify -ErrorAction SilentlyContinue | Where-Object {$_.MainWindowTitle} | Select-Object -First 1
   $script:spotifyTitle.Text=if($proc){$proc.MainWindowTitle}else{'Outlaw Radio | Spotify not open'}
   if($radioArt.Image){$radioArt.Image.Dispose();$radioArt.Image=$null}
  }
 }
 if($f.WindowState -eq 'Minimized'){return}
  $script:radioJob=Start-Job -ScriptBlock {
   try{
    Add-Type -AssemblyName System.Runtime.WindowsRuntime
    $null=[Windows.Media.Control.GlobalSystemMediaTransportControlsSessionManager,Windows.Media.Control,ContentType=WindowsRuntime]
    $null=[Windows.Media.Control.GlobalSystemMediaTransportControlsSessionMediaProperties,Windows.Media.Control,ContentType=WindowsRuntime]
    $null=[Windows.Storage.Streams.IRandomAccessStreamWithContentType,Windows.Storage.Streams,ContentType=WindowsRuntime]
    $method=[System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object {$_.Name -eq 'AsTask' -and $_.IsGenericMethodDefinition -and $_.GetParameters().Count -eq 1 -and $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1'} | Select-Object -First 1
    function Await($op,$type){$task=$method.MakeGenericMethod($type).Invoke($null,@($op));if(!$task.Wait(5000)){throw 'Media request timed out'};$task.Result}
    $manager=Await ([Windows.Media.Control.GlobalSystemMediaTransportControlsSessionManager]::RequestAsync()) ([Windows.Media.Control.GlobalSystemMediaTransportControlsSessionManager])
    $session=$manager.GetSessions() | Where-Object {$_.SourceAppUserModelId -match 'Spotify'} | Select-Object -First 1
    if(!$session){return}
    $media=Await ($session.TryGetMediaPropertiesAsync()) ([Windows.Media.Control.GlobalSystemMediaTransportControlsSessionMediaProperties])
    $encoded=$null
    if($media.Thumbnail){try{$stream=Await ($media.Thumbnail.OpenReadAsync()) ([Windows.Storage.Streams.IRandomAccessStreamWithContentType]);try{$net=[System.IO.WindowsRuntimeStreamExtensions]::AsStreamForRead($stream);$mem=New-Object IO.MemoryStream;try{if($stream.Size -le 4194304){$net.CopyTo($mem);$encoded=[Convert]::ToBase64String($mem.ToArray())}}finally{$mem.Dispose();$net.Dispose()}}finally{$stream.Dispose()}}catch{}}
    [pscustomobject]@{Title=$media.Title;Artist=$media.Artist;Album=$media.AlbumTitle;Art=$encoded}
   }catch{}
  }
})
$radioTimer.Start()
$f.Add_FormClosed({$radioTimer.Stop();$radioTimer.Dispose();if($script:radioJob){Remove-Job $script:radioJob -Force -ErrorAction SilentlyContinue};if($radioArt.Image){$radioArt.Image.Dispose()}})
$top.Height=94;$top.Padding=New-Object Windows.Forms.Padding(8)
foreach($button in $sidebar.Controls){if($button -is [Windows.Forms.Button]){$button.Margin=New-Object Windows.Forms.Padding(3,3,3,5);$button.Font=New-Object Drawing.Font('Segoe UI',10,[Drawing.FontStyle]::Bold);$button.FlatAppearance.BorderSize=1}}
function Show-ThemeIconAudit {
 $rows=New-Object System.Collections.Generic.List[string]
 $ok=0;$missing=0;$invalid=0;$none=0
 foreach($t in $themes){
  $groups=@()
  if($t.name -eq 'Ruthless 1% Clubhouse'){
   foreach($leaf in @('3c921187-b782-48ff-a76e-0ab79447720f.png','e241bc0e-ceb7-40a6-a82f-b40d09a3e4b5.png')){$groups+=,@((Join-Path (Join-Path $root 'mc-patches') $leaf))}
  }elseif($t.icon){
   $leaf=[IO.Path]::GetFileName($t.icon)
   $groups+=,@(@(($leaf+'.png'),([IO.Path]::ChangeExtension($leaf,'png')),$leaf) | ForEach-Object {Join-Path (Join-Path $root 'theme-icons') $_})
  }else{$none++;continue}
  foreach($paths in $groups){
   $found=$false;$valid=$false
   foreach($p in $paths){
    if(!(Test-Path -LiteralPath $p -PathType Leaf)){continue}
    $found=$true
    try{$im=[Drawing.Image]::FromFile($p);try{$valid=($im.Width -gt 0 -and $im.Height -gt 0)}finally{$im.Dispose()};if($valid){break}}catch{}
   }
   if($valid){$ok++}elseif($found){$invalid++;$rows.Add(('Unreadable | '+$t.name+' | '+($paths -join ' OR ')))}else{$missing++;$rows.Add(('Missing | '+$t.name+' | '+($paths -join ' OR ')))}
  }
 }
 $summary="Ready: $ok | Missing: $missing | Unreadable: $invalid | No icon configured: $none"
 $report=Join-Path $root 'theme-icon-audit.txt'
 $body=@($summary,'Counts are per configured theme icon; shared files may appear more than once.','')+@($rows.ToArray())
 try{Set-Content -LiteralPath $report -Value $body -Encoding UTF8}catch{}
 $d=New-Object Windows.Forms.Form;$d.Text='Theme Icon Audit';$d.Size=New-Object Drawing.Size(850,520);$d.StartPosition='CenterParent'
 $d.BackColor=$f.BackColor;$d.ForeColor=$list.ForeColor
 $txt=New-Object Windows.Forms.TextBox;$txt.Multiline=$true;$txt.ReadOnly=$true;$txt.ScrollBars='Both';$txt.WordWrap=$false;$txt.Dock='Fill';$txt.Text=$body -join [Environment]::NewLine
 $txt.BackColor=$list.BackColor;$txt.ForeColor=$list.ForeColor
 $d.Controls.Add($txt);[void]$d.ShowDialog($f);$d.Dispose()
 $status.Text=$summary
}
$auditButton=New-Object Windows.Forms.Button;$auditButton.Text='Check theme icons';$auditButton.Width=180;$auditButton.Height=36;$auditButton.FlatStyle='Flat';$auditButton.Add_Click({Show-ThemeIconAudit});$sidebar.Controls.Add($auditButton)
# Small deterministic procedural leather grain; no external texture dependency.
$script:mcLeather=New-Object Drawing.Bitmap(96,96)
$rng=New-Object Random(131)
for($yy=0;$yy -lt 96;$yy++){for($xx=0;$xx -lt 96;$xx++){
 $v=$rng.Next(13,29);$script:mcLeather.SetPixel($xx,$yy,[Drawing.Color]::FromArgb($v,$v,$v))
}}
$stitchPaint={
 param($sender,$e)
 if($theme.SelectedIndex -lt 0 -or $themes[$theme.SelectedIndex].name -ne 'Ruthless 1% Clubhouse'){return}
 $pen=New-Object Drawing.Pen([Drawing.Color]::FromArgb(143,42,42),1)
 $silverPen=New-Object Drawing.Pen([Drawing.Color]::FromArgb(120,115,108),1)
 try{
  $pen.DashStyle='Dash'
  $w=$sender.ClientSize.Width;$h=$sender.ClientSize.Height
  if($w -gt 8 -and $h -gt 8){$e.Graphics.DrawRectangle($silverPen,1,1,($w-3),($h-3));$e.Graphics.DrawRectangle($pen,4,4,($w-9),($h-9))}
 }finally{$pen.Dispose();$silverPen.Dispose()}
}
$sidebar.Add_Paint($stitchPaint);$radio.Add_Paint($stitchPaint)
$f.Add_FormClosed({if($script:mcLeather){$script:mcLeather.Dispose()}})
$f.Controls.Add($sidebar);$f.Controls.Add($radio)
$list.BringToFront()
Apply-Theme
$motionTimer.Start()
$f.Add_FormClosed({
 [AfterdarkLibraryMotion]::ClearSprites();if($script:themeImage){$script:themeImage.Dispose()};if($script:secondPatch){$script:secondPatch.Dispose()};$motionTimer.Stop();$motionTimer.Dispose();$startupTimer.Stop();$startupTimer.Dispose()
 if($script:startupJob){Remove-Job -Job $script:startupJob -Force -ErrorAction SilentlyContinue}
})

$f.Add_FormClosed({Close-UpdateProgress;$updateTimer.Stop();$updateTimer.Dispose();$syncTimer.Stop();$artTimer.Stop();$syncTimer.Dispose();$artTimer.Dispose();$covers.Dispose()});[void]$f.ShowDialog()
