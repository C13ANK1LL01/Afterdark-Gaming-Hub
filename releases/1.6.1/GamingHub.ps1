Add-Type -AssemblyName System.Windows.Forms,System.Drawing
[Windows.Forms.Application]::EnableVisualStyles()
$root=$PSScriptRoot
$db=Join-Path $root 'library.json'
$script:games=@()
if(Test-Path $db){$script:games=@((Get-Content $db -Raw -Encoding UTF8 | ConvertFrom-Json) | Where-Object { $_.name -and $_.target })}
$themes=@([pscustomobject]@{name='Afterdark';colors=@('#b78aff','#e6ccff','#21152f')},[pscustomobject]@{name='Vice City';colors=@('#ff77bb','#88ffee','#321933')},[pscustomobject]@{name='Liberty Night';colors=@('#88aaff','#bbccee','#172238')},[pscustomobject]@{name='Tactical';colors=@('#aabb77','#eeeeaa','#22291b')})+@(Get-Content (Join-Path $root 'themes.json') -Raw | ConvertFrom-Json)
function Save-Library { ConvertTo-Json -InputObject @($script:games) -Depth 5 | Set-Content $db -Encoding UTF8 }
function Add-Game($name,$target,$source,$installed){if(!$target -or !$name){return};$existing=$script:games | Where-Object {$_.target -eq $target} | Select-Object -First 1;if($existing){$existing.installed=$installed;return};$script:games+= [pscustomobject]@{name=$name;target=$target;source=$source;installed=$installed;favorite=$false;last=''}}
$f=New-Object Windows.Forms.Form;$f.Text='C13ANK1LL Afterdark Gaming Hub v1.6.1';$f.Size=New-Object Drawing.Size(1100,720);$f.MinimumSize=New-Object Drawing.Size(850,550);$f.StartPosition='CenterScreen';$f.Icon=New-Object Drawing.Icon((Join-Path $root 'Afterdark.ico'))
$f.Font=New-Object Drawing.Font('Segoe UI',11)
$top=New-Object Windows.Forms.FlowLayoutPanel;$top.Dock='Top';$top.Height=145;$top.Padding=New-Object Windows.Forms.Padding(12);$f.Controls.Add($top)
function Button($label,$action){$b=New-Object Windows.Forms.Button;$b.Text=$label;$b.AutoSize=$true;$b.Height=35;$b.FlatStyle='Flat';$b.Add_Click($action);$top.Controls.Add($b);return $b}
$theme=New-Object Windows.Forms.ComboBox;$theme.DropDownStyle='DropDownList';$theme.Width=250;foreach($t in $themes){[void]$theme.Items.Add($t.name)};$top.Controls.Add($theme)
$search=New-Object Windows.Forms.TextBox;$search.Width=220;$top.Controls.Add($search)
$filter=New-Object Windows.Forms.ComboBox;$filter.DropDownStyle='DropDownList';$filter.Width=140;[void]$filter.Items.AddRange(@('All games','Installed','Not installed','Favourites','Recently played'));$filter.SelectedIndex=0;$top.Controls.Add($filter)
$list=New-Object Windows.Forms.ListView;$list.Dock='Fill';$list.View='Details';$list.FullRowSelect=$true;$list.MultiSelect=$false;foreach($c in @('Game','Launcher','Status','Favourite','Last launched')){[void]$list.Columns.Add($c,150)};$list.Columns[0].Width=330;$f.Controls.Add($list);$list.BringToFront()
$covers=New-Object Windows.Forms.ImageList
$covers.ImageSize=New-Object Drawing.Size(120,170)
$covers.ColorDepth='Depth32Bit'
$list.LargeImageList=$covers
$launcher=New-Object Windows.Forms.ComboBox;$launcher.DropDownStyle='DropDownList';$launcher.Width=150
[void]$launcher.Items.Add('All launchers');$launcher.SelectedIndex=0;$top.Controls.Add($launcher)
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
 try{$im=[Drawing.Image]::FromFile($path);try{$bmp=New-Object Drawing.Bitmap(120,170);$gr=[Drawing.Graphics]::FromImage($bmp);try{$gr.Clear([Drawing.Color]::Black);$scale=[Math]::Min(120/$im.Width,170/$im.Height);$w=[int]($im.Width*$scale);$h=[int]($im.Height*$scale);$gr.DrawImage($im,[int]((120-$w)/2),[int]((170-$h)/2),$w,$h)}finally{$gr.Dispose()};$covers.Images.Add($id,$bmp);return $covers.Images.IndexOfKey($id)}finally{$im.Dispose()}}catch{$script:missingArt[$id]=$true;return -1}
}
$status=New-Object Windows.Forms.Label;$status.Dock='Bottom';$status.Height=32;$f.Controls.Add($status)
function Refresh-Library {$script:coverCursor=0;Read-Art;$list.BeginUpdate();try{$list.Items.Clear();foreach($src in ($script:games.source | Sort-Object -Unique)){if($src -and !$launcher.Items.Contains($src)){[void]$launcher.Items.Add($src)}};foreach($g in ($script:games | Sort-Object name)){if($launcher.SelectedIndex -gt 0 -and $g.source -ne $launcher.Text){continue};if($g.name -notlike ('*'+$search.Text+'*')){continue};if(($filter.Text -eq 'Installed' -and !$g.installed) -or ($filter.Text -eq 'Not installed' -and $g.installed) -or ($filter.Text -eq 'Favourites' -and !$g.favorite) -or ($filter.Text -eq 'Recently played' -and !$g.last)){continue};$i=New-Object Windows.Forms.ListViewItem($g.name);[void]$i.SubItems.Add($g.source);[void]$i.SubItems.Add($(if($g.installed){'Installed'}else{'Not installed'}));[void]$i.SubItems.Add($(if($g.favorite){'Yes'}else{''}));[void]$i.SubItems.Add([string]$g.last);$i.Tag=$g;[void]$list.Items.Add($i)};$status.Text="  $($list.Items.Count) shown / $($script:games.Count) games | Search by name"}finally{$list.EndUpdate()}}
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
function Check-Updates($interactive) {
 if($script:updateProcess -and !$script:updateProcess.HasExited){return}
 $helper=Join-Path $root 'UpdateHub.ps1'
 if(!(Test-Path -LiteralPath $helper)){[void][Windows.Forms.MessageBox]::Show('UpdateHub.ps1 is missing.','Updates');return}
 $argsLine='-NoProfile -ExecutionPolicy Bypass -STA -File "'+$helper+'" -ParentId '+$PID+' -Signal "'+$script:updateSignal+'" -CurrentVersion 1.6.1'
 $script:updateProcess=Start-Process (Join-Path $PSHOME 'powershell.exe') -ArgumentList $argsLine -WindowStyle Hidden -PassThru
}
$updateTimer=New-Object Windows.Forms.Timer
$updateTimer.Interval=500
$updateTimer.Add_Tick({if(Test-Path -LiteralPath $script:updateSignal){$updateTimer.Stop();$f.Close()}})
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
[void](Button 'Grid / List' {if($list.View -eq 'Details'){$list.View='LargeIcon'}else{$list.View='Details'};Refresh-Library});$launcher.Add_SelectedIndexChanged({Refresh-Library})
[void](Button 'Scan drives' {Scan-Games});[void](Button 'Play' {Launch-Game});[void](Button 'Favourite' {if($list.SelectedItems.Count){$g=$list.SelectedItems[0].Tag;$g.favorite=!$g.favorite;Save-Library;Refresh-Library}})
[void](Button 'Add game' {$d=New-Object Windows.Forms.OpenFileDialog;$d.Filter='Game executable or shortcut|*.exe;*.lnk';if($d.ShowDialog() -eq 'OK'){Add-Game ([IO.Path]::GetFileNameWithoutExtension($d.FileName)) $d.FileName 'Manual' $true;Save-Library;Refresh-Library}})
[void](Button 'Launchers' {Show-Launchers})
[void](Button 'Check for Updates' {Check-Updates $true})
[void](Button 'Open Playnite' {try{Start-Process 'playnite://playnite/show'}catch{Start-Process 'https://playnite.link/'}})
[void](Button 'Spotify' {try{Start-Process 'spotify:' -ErrorAction Stop}catch{Start-Process 'https://open.spotify.com'}})
[void](Button 'Remove' {if($list.SelectedItems.Count){$g=$list.SelectedItems[0].Tag;$script:games=@($script:games | Where-Object {$_.target -ne $g.target});Save-Library;Refresh-Library}})
$theme.Add_SelectedIndexChanged({$t=$themes[$theme.SelectedIndex];$bg=[Drawing.ColorTranslator]::FromHtml($t.colors[2]);$fg=[Drawing.ColorTranslator]::FromHtml($t.colors[0]);$f.BackColor=$bg;$list.BackColor=$bg;$list.ForeColor=$fg;$status.ForeColor=$fg;foreach($c in $top.Controls){$c.BackColor=$bg;$c.ForeColor=$fg};Set-Content (Join-Path $root 'theme.txt') $t.name -Encoding UTF8})
$search.Add_TextChanged({Refresh-Library});$filter.Add_SelectedIndexChanged({Refresh-Library});$list.Add_DoubleClick({Launch-Game});$saved=Join-Path $root 'theme.txt';$idx=0;if(Test-Path $saved){$idx=[Math]::Max(0,$theme.Items.IndexOf((Get-Content $saved -Raw).Trim()))};$theme.SelectedIndex=$idx;Refresh-Library;$f.Add_Shown({$status.Text+=' | Cached library';$syncTimer.Start();$artTimer.Start()});
$syncTimer=New-Object Windows.Forms.Timer;$syncTimer.Interval=3000
$syncTimer.Add_Tick({try{$export=Join-Path $env:LOCALAPPDATA 'AfterdarkGamingHubBridge\library.json';if((Test-Path $export) -and ((Get-Item -LiteralPath $export).LastWriteTimeUtc.Ticks -ne $script:libraryStamp)){Import-SteamOwned;Save-Library;Refresh-Library;$status.Text+=' | '+$script:accountStatus};Read-Art}catch{$status.Text='Sync error: '+$_.Exception.Message}})
$artTimer=New-Object Windows.Forms.Timer;$artTimer.Interval=150
$artTimer.Add_Tick({if($list.View -ne 'LargeIcon' -or !$list.Items.Count){return};try{$bounds=$list.ClientRectangle;$loaded=0;$checked=0;while($checked -lt 120 -and $loaded -lt 2){if($script:coverCursor -ge $list.Items.Count){$script:coverCursor=0};$item=$list.Items[$script:coverCursor];$script:coverCursor++;$checked++;if($item.ImageIndex -lt 0 -and $bounds.IntersectsWith($item.Bounds)){$item.ImageIndex=Cover-Index $item.Tag;$loaded++}}}catch{$status.Text='Artwork error: '+$_.Exception.Message}})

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
 if(Test-Path -LiteralPath $cfg){
  $script:startupJob=Start-Job -ArgumentList $cfg -ScriptBlock {
   param($config)
   try {
    [Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12
    $uri=(Get-Content -LiteralPath $config -Raw).Trim()
    if($uri -match '^https://'){
     $manifest=Invoke-RestMethod -Uri $uri -TimeoutSec 20
     [version]$manifest.version -gt [version]'1.6.1'
    }
   }catch{}
  }
  $startupTimer.Start()
 }
})
# Lightweight theme animation, confined to the header to keep the library responsive.
$motion=New-Object Windows.Forms.Panel
$motion.Dock='Bottom';$motion.Height=30
$top.Controls.Add($motion)
$motion.Width=700
$script:motionPhase=0
$script:motionEnabled=$true
$motionTimer=New-Object Windows.Forms.Timer
$motionTimer.Interval=100
$motionTimer.Add_Tick({if($script:motionEnabled){$script:motionPhase=($script:motionPhase+2)%48;$motion.Invalidate()}})
$motion.Add_Paint({
 param($sender,$e)
 if(!$script:motionEnabled){return}
 $t=$themes[$theme.SelectedIndex]
 $mark=if($t.group){[string]$t.group}else{[string]$t.name}
 $brush=New-Object Drawing.SolidBrush([Drawing.Color]::FromArgb(130,$list.ForeColor))
 try {
  for($j=0;$j -lt 6;$j++){
   $x=[single]($j*115+8);$y=[single](($script:motionPhase+$j*13)%48-15)
   $e.Graphics.DrawString($mark,$f.Font,$brush,$x,$y)
  }
 }finally{$brush.Dispose()}
})
[void](Button 'Motion on/off' {$script:motionEnabled=!$script:motionEnabled;$motion.Invalidate()})
$motionTimer.Start()
$f.Add_FormClosed({
 $motionTimer.Stop();$motionTimer.Dispose();$startupTimer.Stop();$startupTimer.Dispose()
 if($script:startupJob){Remove-Job -Job $script:startupJob -Force -ErrorAction SilentlyContinue}
})

$f.Add_FormClosed({$updateTimer.Stop();$updateTimer.Dispose();$syncTimer.Stop();$artTimer.Stop();$syncTimer.Dispose();$artTimer.Dispose();$covers.Dispose()});[void]$f.ShowDialog()
