'use strict';
const invoke=window.__TAURI__.core.invoke,$=id=>document.getElementById(id);
let model,selected='',shown=0,filtered=[],busy=false,themeEpoch=0,coverEpoch=0;
let timer=null,mediaPending=false,syncPending=false,updatePending=false,prefsQueue=Promise.resolve();
const cache=new Map(),coverQueue=new Set();
const pageSize=72,maxCache=60;
const text=(tag,value,cls)=>{const el=document.createElement(tag);el.textContent=value;if(cls)el.className=cls;return el};
function status(s){$('status').textContent=s}
function selectedGame(){return model.games.find(g=>g.target===selected)}
function updateButtons(){const g=selectedGame();$('play').disabled=busy||!g;$('favorite').disabled=busy||!g;$('favorite').textContent=g?.favorite?'♥ Favourite':'♡ Favourite'}
function show(title,content){$('dialog-title').textContent=title;$('dialog-content').replaceChildren(content);if(!$('dialog').open)$('dialog').showModal()}
const action=(label,fn)=>{const b=text('button',label);b.onclick=fn;return b};
$('close').onclick=()=>$('dialog').close();
async function work(label,fn){if(busy)return;busy=true;updateButtons();status(label);try{await fn()}catch(e){status(String(e))}finally{busy=false;updateButtons()}}
function setGames(games){model.games=games;if(!games.some(g=>g.target===selected))selected='';render()}
function refreshLauncher(){const old=$('launcher').value;const names=[...new Set(model.games.map(g=>g.source).filter(Boolean))].sort((a,b)=>a.localeCompare(b));$('launcher').replaceChildren(...['All launchers',...names].map(n=>new Option(n)));$('launcher').value=names.includes(old)?old:'All launchers'}
const gameOrder=new Intl.Collator(undefined,{numeric:true});
function getFiltered(){
 const q=$('search').value.toLowerCase(),f=$('filter').value,l=$('launcher').value;
 const rows=model.games.filter(g=>(g.name+' '+g.source).toLowerCase().includes(q)&&(l==='All launchers'||g.source===l)&&(f==='All games'||f==='Installed'&&g.installed||f==='Not installed'&&!g.installed||f==='Favourites'&&g.favorite||f==='Recently played'&&g.last));
 const order=$('sort').value;
 const az=(a,b)=>gameOrder.compare(a.name,b.name);return rows.sort((a,b)=>{switch(order){case 'Name Z-A':return az(b,a);case 'Launcher':return a.source.localeCompare(b.source)||az(a,b);case 'Last played':return b.last.localeCompare(a.last)||az(a,b);case 'Favourites first':return Number(b.favorite)-Number(a.favorite)||az(a,b);default:return az(a,b)}});
}
function pick(target,card){selected=target;$('grid').querySelector('.selected')?.classList.remove('selected');card.classList.add('selected');updateButtons()}
const pageObserver=new IntersectionObserver(es=>{if(es.some(e=>e.isIntersecting)&&!document.hidden)appendPage()},{root:$('scroll'),rootMargin:'300px'});
const imageObserver=new IntersectionObserver(es=>{
 for(const e of es){const img=e.target;if(e.isIntersecting){coverQueue.add(img)}else{coverQueue.delete(img);img.removeAttribute('src');img.hidden=true}}
 pumpCovers()
},{root:$('scroll'),rootMargin:'260px'});
let runningCovers=0;
function pumpCovers(){while(runningCovers<2&&!document.hidden&&coverQueue.size){
 const img=coverQueue.values().next().value;coverQueue.delete(img);if(!img.isConnected)continue;
 const target=img.dataset.target,epoch=coverEpoch;
 if(cache.has(target)){const src=cache.get(target);if(src){img.src=src;img.hidden=false}continue}
 runningCovers++;
 invoke('cover',{target}).then(src=>{if(epoch!==coverEpoch)return;cache.set(target,src);while(cache.size>maxCache)cache.delete(cache.keys().next().value);if(src&&img.isConnected&&epoch===coverEpoch){const r=img.getBoundingClientRect(),v=$('scroll').getBoundingClientRect();if(r.bottom>=v.top-260&&r.top<=v.bottom+260){img.src=src;img.hidden=false}}}).catch(()=>{}).finally(()=>{runningCovers--;pumpCovers()})
 }}
function appendPage(){
 if(shown>=filtered.length||document.hidden)return;
 const frag=document.createDocumentFragment(),images=[],end=Math.min(shown+pageSize,filtered.length);
 for(const g of filtered.slice(shown,end)){
 const card=text('article','','game');card.tabIndex=0;card.setAttribute('role','button');card.setAttribute('aria-label',g.name);card.classList.toggle('selected',g.target===selected);
 const art=text('div','','art');const letters=g.name.trim().split(/\s+/).slice(0,2).map(x=>x[0]?.toUpperCase()||'').join('');art.append(text('span',letters));const img=document.createElement('img');img.alt='';img.hidden=true;img.decoding='async';img.dataset.target=g.target;if(g.target.startsWith('playnite://playnite/start/')){art.append(img);images.push(img)}
 const heart=action(g.favorite?'♥':'♡',e=>{e.stopPropagation();work('Updating favourite…',async()=>setGames(await invoke('favorite',{target:g.target})))});
 heart.className='heart'+(g.favorite?' on':'');heart.setAttribute('aria-label',(g.favorite?'Remove favourite ':'Favourite ')+g.name);
 card.append(art,heart,text('strong',g.name),text('div',g.source+' · '+(g.installed?'Installed':'Not installed'),'meta'));card.title=g.name+(g.last?' · Last played '+g.last:'');
 card.onclick=()=>pick(g.target,card);card.ondblclick=()=>{pick(g.target,card);launch()};card.onkeydown=e=>{if(e.target===card&&(e.key==='Enter'||e.key===' ')){e.preventDefault();pick(g.target,card);if(e.key==='Enter')launch()}};
 frag.append(card)
 }
 $('grid').append(frag);for(const img of images)imageObserver.observe(img);shown=end;
 pageObserver.unobserve($('page-marker'));if(shown<filtered.length)pageObserver.observe($('page-marker'));
}
function render(){
 refreshLauncher();filtered=getFiltered();shown=0;coverEpoch++;coverQueue.clear();imageObserver.disconnect();pageObserver.unobserve($('page-marker'));$('grid').replaceChildren();$('scroll').scrollTop=0;
 if(!filtered.length)$('grid').append(text('div','No matching games','empty'));else appendPage();
 status(filtered.length+' of '+model.games.length+' games · '+model.bridge_status);updateButtons()
}
function launch(){const target=selected;if(target)work('Launching game…',async()=>setGames(await invoke('launch_game',{target})))}
$('play').onclick=launch;
$('favorite').onclick=()=>{if(selected)work('Updating favourite…',async()=>setGames(await invoke('favorite',{target:selected})))};
let searchTimer;for(const id of ['filter','launcher','sort'])$(id).onchange=render;$('search').oninput=()=>{clearTimeout(searchTimer);searchTimer=setTimeout(render,120)};
function writePrefs(){const prefs=structuredClone(model.preferences);prefsQueue=prefsQueue.catch(()=>{}).then(()=>invoke('save_preferences',{prefs})).catch(e=>status('Could not save settings: '+e))}
async function applyTheme(){
 const p=model.preferences,t=model.themes.find(t=>t.name===p.theme)||model.themes[0];const themeToken=++themeEpoch;
 for(const [k,v] of [['--accent',t.colors[0]],['--ink',t.colors[1]],['--bg',t.colors[2]],['--cover',p.visual.cover+'px'],['--motion-opacity',p.visual.opacity/100],['--motion-size',p.visual.size+'px'],['--motion-time',40/p.speed+'s']])document.documentElement.style.setProperty(k,v);
 $('sidebar').hidden=!p.sidebar;$('theme').value=t.name;$('motion').replaceChildren();
 // Only decode the selected theme icon, not the entire theme pack.
 $('badge').textContent='✦';
 if(t.name==='Ruthless 1% Clubhouse'||p.motion){
  const icons=await invoke('theme_icons',{theme:t.name,patch:p.patch}).catch(()=>[]);
  if(themeToken!==themeEpoch)return;
  if(t.name==='Ruthless 1% Clubhouse'&&icons.length){const img=document.createElement('img');img.src=icons[0];img.alt='Clubhouse patch';$('badge').replaceChildren(img)}
  if(p.motion&&!document.hidden){
   for(let i=0;i<7;i++){const el=document.createElement('span');el.style.left=(i*14+3)+'%';el.style.animationDelay=-i*2+'s';if(icons.length)el.style.backgroundImage='url("'+icons[i%icons.length]+'")';else el.textContent='✦';$('motion').append(el)}
  }
 }
}
$('theme').onchange=()=>{model.preferences.theme=$('theme').value;writePrefs();applyTheme()};
$('collapse').onclick=()=>{model.preferences.sidebar=!model.preferences.sidebar;writePrefs();applyTheme()};
function dash(){const p=document.createElement('div');const total=model.games.length,installed=model.games.filter(g=>g.installed).length,favs=model.games.filter(g=>g.favorite).length;
 const dl=document.createElement('dl');for(const [k,v] of [['Total games',total],['Installed',installed],['Not installed',total-installed],['Favourites',favs]])dl.append(text('dt',k),text('dd',String(v)));p.append(dl,text('h3','Recently played'));
 for(const g of model.games.filter(g=>g.last).sort((a,b)=>b.last.localeCompare(a.last)).slice(0,10))p.append(text('p',g.name+' · '+g.last));show('Clubhouse',p)}
function settings(){const p=model.preferences,box=document.createElement('div');box.style.display='grid';box.style.gap='12px';
 const bind=(label,input,change)=>{const row=text('label',label);row.append(input);input.onchange=()=>{change();writePrefs();applyTheme()};box.append(row)};
 const theme=document.createElement('select');theme.append(...model.themes.map(t=>new Option(t.name)));theme.value=p.theme;bind('Theme',theme,()=>p.theme=theme.value);
 const check=document.createElement('input');check.type='checkbox';check.checked=p.motion;bind('Falling icons',check,()=>p.motion=check.checked);
 const speed=document.createElement('select');speed.append(...['Slow','Normal','Fast'].map((v,i)=>new Option(v,String(i+1))));speed.value=String(p.speed);bind('Motion speed',speed,()=>p.speed=Number(speed.value));
 const patch=document.createElement('select');patch.append(...['Cross of Malta','Holy Cross','Both crosses'].map(x=>new Option(x)));patch.value=p.patch;bind('Clubhouse patch',patch,()=>p.patch=patch.value);
 for(const [title,key,min,max] of [['Icon opacity','opacity',10,100],['Icon size','size',32,96],['Cover size','cover',80,180]]){const i=document.createElement('input');i.type='range';i.min=min;i.max=max;i.value=p.visual[key];bind(title,i,()=>p.visual[key]=Number(i.value))}
 const auto=document.createElement('input');auto.type='checkbox';auto.checked=p.auto_update;bind('Check for updates on startup',auto,()=>p.auto_update=auto.checked);
 const buttons=document.createElement('div');buttons.className='settings-actions';
 for(const [title,fn] of [
 ['Back up library to Google Drive',()=>work('Backing up…',async()=>status(await invoke('google_backup')))],['Back up library now',()=>work('Backing up…',async()=>status(await invoke('backup_library')))],['Open backup folder',()=>invoke('open_location',{name:'backups'}).catch(e=>status(String(e)))],['Open recovery folder',()=>invoke('open_location',{name:'root'}).catch(e=>status(String(e)))],['Check theme icons',()=>work('Checking theme icons…',async()=>{const list=document.createElement('div');for(const [n,yes] of await invoke('icon_audit'))list.append(text('p',n+' · '+(yes?'Found':'No file / built-in fallback')));show('Theme icon audit',list)})],['Check for updates',()=>checkUpdate(false)],['Release notes',()=>show('Release notes',text('p','Rust candidate '+model.version+' · on-demand cover loading, native library and launcher integration, and reduced background activity.'))]])buttons.append(action(title,fn));
 box.append(buttons);show('Workshop',box)
}
async function checkUpdate(auto){if(updatePending)return;updatePending=true;
 try{const update=await invoke('check_update');if(!update){if(!auto)status('Gaming Hub '+model.version+' is up to date.');return}
 if(auto||confirm('Install Gaming Hub '+update.version+'? Existing library and settings are kept.')){status('Verifying and installing '+update.version+'…');await invoke('install_update')}
 }catch(e){if(!auto)status('Update check: '+String(e))}finally{updatePending=false}
}
for(const b of document.querySelectorAll('[data-nav]'))b.onclick=()=>{if(!model)return;switch(b.dataset.nav){
 case'garage':$('filter').value='All games';$('search').value='';render();break;
 case'favorites':$('filter').value='Favourites';render();break;
 case'dashboard':dash();break;
 case'wallpapers':case'playnite':invoke('open_service',{name:b.dataset.nav}).catch(e=>status(String(e)));break;
 case'launchers':work('Checking launchers…',async()=>{const content=document.createElement('div');for(const [name,yes] of await invoke('list_launchers'))content.append(text('p',name+' · '+(yes?'Detected':'Not confirmed')));show('Road Captain',content)});break;
 case'scan':work('Scanning drives…',async()=>{cache.clear();setGames(await invoke('scan_drives'))});break;
 case'add':work('Add game…',async()=>setGames(await invoke('add_game')));break;
 case'remove':if(selectedGame()&&confirm('Remove '+selectedGame().name+' from your library? Your game files will not be deleted.'))work('Removing…',async()=>setGames(await invoke('remove_game',{target:selected})));break;
 case'settings':settings();break;
 case'motion':model.preferences.motion=!model.preferences.motion;writePrefs();applyTheme();break;
 case'update':checkUpdate(false);break
}};
$('spotify').onclick=()=>invoke('open_service',{name:'spotify'}).catch(e=>status(String(e)));for(const b of document.querySelectorAll('[data-media]'))b.onclick=()=>invoke('media_key',{action:b.dataset.media}).catch(e=>status(String(e)));
async function background(){if(document.hidden||!model||busy||updatePending)return;
 if(!syncPending){syncPending=true;invoke('sync_library').then(g=>{if(g){cache.clear();setGames(g)}}).catch(()=>{}).finally(()=>syncPending=false)}
 if(!mediaPending){mediaPending=true;invoke('media_track').then(t=>{const detail=t.title?(t.title+' · '+t.artist):'Spotify not open';if($('track-detail').textContent!==detail)$('track-detail').textContent=detail;$('album').hidden=!t.art;if(t.art){if($('album').getAttribute('src')!==t.art)$('album').src=t.art}else if($('album').hasAttribute('src'))$('album').removeAttribute('src')}).catch(()=>{}).finally(()=>mediaPending=false)}
}
function schedule(){clearInterval(timer);document.body.classList.toggle('hidden',document.hidden);if(!document.hidden){
 if(!shown&&filtered.length)appendPage();
 else if(shown<filtered.length){pageObserver.unobserve($('page-marker'));pageObserver.observe($('page-marker'))}
 background();pumpCovers();timer=setInterval(background,document.hasFocus()?12000:45000)}else{$('motion').replaceChildren()}}
for(const event of ['focus','blur'])window.addEventListener(event,()=>{clearInterval(timer);if(!document.hidden)timer=setInterval(background,document.hasFocus()?12000:45000)});
document.addEventListener('visibilitychange',()=>{schedule();if(!document.hidden&&model)applyTheme()});
(async()=>{try{model=await invoke('load');$('theme').append(...model.themes.map(t=>new Option(t.name)));if(!model.themes.some(t=>t.name===model.preferences.theme))model.preferences.theme=model.themes[0].name;await applyTheme();render();schedule();await invoke('frontend_ready');if(model.preferences.auto_update)checkUpdate(true)}catch(e){status('Could not open library: '+String(e))}})();
