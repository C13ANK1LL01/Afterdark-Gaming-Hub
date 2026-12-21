#![cfg_attr(not(debug_assertions), windows_subsystem = "windows")]
mod drive;
mod library;mod scanner;mod media;mod update;
use library::{Game,Preferences,Theme,Result};
use std::{collections::HashMap,fs,io::Cursor,path::{Path,PathBuf},sync::{Arc,Mutex},time::SystemTime};
use tauri::{Manager,State};
use serde::{Serialize,Deserialize};
use base64::Engine;
use image::{ImageFormat,ImageReader,Limits};
#[derive(Default)]
struct Bridge {stamp:Option<SystemTime>,covers_stamp:Option<SystemTime>,covers:HashMap<String,PathBuf>}
struct Hub {root:PathBuf,games:Mutex<Vec<Game>>,bridge:Mutex<Bridge>,ready:Option<PathBuf>}
type Shared=Arc<Hub>;
#[derive(Serialize)]
struct Snapshot{games:Vec<Game>,themes:Vec<Theme>,preferences:Preferences,version:&'static str,bridge_status:String}
#[derive(Deserialize)]
struct Cover {id:String,cover:String}
fn bridge_dir()->Option<PathBuf>{std::env::var_os("LOCALAPPDATA").map(PathBuf::from).map(|p|p.join("AfterdarkGamingHubBridge"))}
fn refresh_bridge(h:&Hub,force:bool)->Result<bool>{
    let Some(dir)=bridge_dir()else{return Ok(false)};
    let path=dir.join("library.json");
    let Ok(stamp)=fs::metadata(&path).and_then(|m|m.modified())else{return Ok(false)};
    let mut bridge=h.bridge.lock().map_err(|_|"Bridge unavailable")?;
    if !force&&bridge.stamp==Some(stamp){return Ok(false)}
    let incoming=library::list_json::<library::BridgeGame>(&path)?;
    let mut games=h.games.lock().map_err(|_|"Library unavailable")?;
    let mut proposed=games.clone();library::merge_bridge(&mut proposed,incoming);
    let changed=proposed!=*games;
    if changed{library::save(&h.root,&proposed)?;*games=proposed}
    bridge.stamp=Some(stamp);Ok(changed)
}
fn load_covers(h:&Hub)->Result<()>{
    let Some(dir)=bridge_dir()else{return Ok(())};let path=dir.join("covers.json");
    let Ok(stamp)=fs::metadata(&path).and_then(|m|m.modified())else{return Ok(())};
    let mut b=h.bridge.lock().map_err(|_|"Bridge unavailable")?;
    if b.covers_stamp==Some(stamp){return Ok(())}
    let rows=library::list_json::<Cover>(&path)?;
    b.covers=rows.into_iter().map(|c|(c.id,PathBuf::from(c.cover))).collect();b.covers_stamp=Some(stamp);Ok(())
}
fn games(h:&Hub)->Result<Vec<Game>>{Ok(h.games.lock().map_err(|_|"Library unavailable")?.clone())}
fn snapshot(h:&Hub)->Result<Snapshot>{Ok(Snapshot{games:games(h)?,themes:library::theme_list(&h.root),preferences:library::preferences(&h.root),version:env!("CARGO_PKG_VERSION"),bridge_status:if h.bridge.lock().map_err(|_|"Bridge unavailable")?.stamp.is_some(){"Playnite bridge connected".into()}else{"Playnite bridge waiting for library export".into()}})}
async fn job<T:Send+'static>(f:impl FnOnce()->Result<T>+Send+'static)->Result<T>{tauri::async_runtime::spawn_blocking(f).await.map_err(|e|e.to_string())?}
#[tauri::command]
async fn load(state:State<'_,Shared>)->Result<Snapshot>{
    let h=state.inner().clone();job(move||{let _=refresh_bridge(&h,false);snapshot(&h)}).await
}
#[tauri::command]
async fn sync_library(state:State<'_,Shared>)->Result<Option<Vec<Game>>>{
    let h=state.inner().clone();job(move||if refresh_bridge(&h,false)?{Ok(Some(games(&h)?))}else{Ok(None)}).await
}
fn mutate(h:&Hub,apply:impl FnOnce(&mut Vec<Game>)->Result<()>)->Result<Vec<Game>>{
    let mut old=h.games.lock().map_err(|_|"Library unavailable")?;
    let mut new=old.clone();apply(&mut new)?;library::save(&h.root,&new)?;*old=new;Ok(old.clone())
}
fn valid_target(target:&str)->bool{
    if let Some(id)=target.strip_prefix("steam://rungameid/"){return !id.is_empty()&&id.bytes().all(|b|b.is_ascii_digit())}
    if let Some(id)=target.strip_prefix("playnite://playnite/start/"){return !id.is_empty()&&id.bytes().all(|b|b.is_ascii_alphanumeric()||b==b'-'||b==b'_')}
    let p=Path::new(target);p.is_absolute()&&p.extension().and_then(|s|s.to_str()).map(|s|s.eq_ignore_ascii_case("exe")||s.eq_ignore_ascii_case("lnk")).unwrap_or(false)&&p.is_file()
}
#[tauri::command]
async fn launch_game(target:String,state:State<'_,Shared>)->Result<Vec<Game>>{
    let h=state.inner().clone();job(move||{
        let game=games(&h)?.into_iter().find(|g|g.target==target).ok_or("Game not found")?;
        if !valid_target(&game.target){return Err("Game executable or launcher link is unavailable".into())}
        open::that(&game.target).map_err(|e|e.to_string())?;
        mutate(&h,|rows|{if let Some(g)=rows.iter_mut().find(|g|g.target==target){g.last=chrono::Local::now().format("%Y-%m-%d %H:%M").to_string()}Ok(())})
    }).await
}
#[tauri::command]
async fn favorite(target:String,state:State<'_,Shared>)->Result<Vec<Game>>{
    let h=state.inner().clone();job(move||mutate(&h,|rows|{let g=rows.iter_mut().find(|g|g.target==target).ok_or("Game not found")?;g.favorite=!g.favorite;Ok(())})).await
}
#[tauri::command]
async fn remove_game(target:String,state:State<'_,Shared>)->Result<Vec<Game>>{
    let h=state.inner().clone();job(move||mutate(&h,|rows|{rows.retain(|g|g.target!=target);Ok(())})).await
}
#[tauri::command]
async fn add_game(state:State<'_,Shared>)->Result<Vec<Game>>{
    let h=state.inner().clone();
    let file=rfd::AsyncFileDialog::new().set_title("Add a game or shortcut").add_filter("Game executable or shortcut",&["exe","lnk"]).pick_file().await;
    if let Some(file)=file{
        let path=file.path().to_path_buf();let target=path.to_string_lossy().into_owned();
        if !valid_target(&target){return Err("Choose an existing executable or shortcut".into())}
        let name=path.file_stem().ok_or("Missing name")?.to_string_lossy().into_owned();
        job(move||mutate(&h,|rows|{library::add_or_update(rows,Game{name,target,source:"Manual".into(),installed:true,..Default::default()});Ok(())})).await
    }else{games(&h)}
}
#[tauri::command]
async fn scan_drives(state:State<'_,Shared>)->Result<Vec<Game>>{
    let h=state.inner().clone();job(move||{
        let scanned=scanner::scan()?;
        mutate(&h,|rows|{for g in rows.iter_mut(){if g.source=="Steam"&&g.target.starts_with("steam:"){g.installed=false}}
            for g in scanned{library::add_or_update(rows,g)}Ok(())})?;
        refresh_bridge(&h,true)?;games(&h)
    }).await
}
#[tauri::command]
async fn list_launchers()->Result<Vec<(String,bool)>>{job(move||Ok(scanner::launchers())).await}
#[tauri::command]
async fn save_preferences(prefs:Preferences,state:State<'_,Shared>)->Result<()>{
    let h=state.inner().clone();job(move||library::save_prefs(&h.root,&prefs)).await
}
#[tauri::command]
async fn google_backup(state:State<'_,Shared>)->Result<String>{
    let h=state.inner().clone();
    job(move||{
        let Some(dest)=drive::destination("Afterdark Gaming Hub","a library snapshot including game names, favourites and local paths").map_err(|e|e.to_string())? else{return Ok("Backup cancelled".into())};
        let src=library::backup(&h.root,true)?.ok_or("No library file yet")?;
        let target=dest.join(src.file_name().ok_or("Missing backup filename")?);
        if !drive::copy(&src,&target).map_err(|e|e.to_string())?{return Err("Backup already exists. Try again.".into())}
        Ok(format!("Verified {}. Check upload progress in Google Drive.",target.display()))
    }).await
}
#[tauri::command]
async fn backup_library(state:State<'_,Shared>)->Result<String>{
    let h=state.inner().clone();job(move||Ok(library::backup(&h.root,true)?.map(|p|p.to_string_lossy().into_owned()).unwrap_or_else(||"No library file yet".into()))).await
}
#[tauri::command]
async fn open_location(name:String,state:State<'_,Shared>)->Result<()>{
    let h=state.inner().clone();job(move||{
        let path=match name.as_str(){"root"=>h.root.clone(),"backups"=>h.root.join("backups"),_=>return Err("Unknown location".into())};fs::create_dir_all(&path).map_err(|e|e.to_string())?;open::that(path).map_err(|e|e.to_string())
    }).await
}
#[tauri::command]
async fn open_service(name:String)->Result<()>{
    job(move||{let (first,fallback)=match name.as_str(){"playnite"=>("playnite://playnite/show","https://playnite.link/"),"spotify"=>("spotify:","https://open.spotify.com/"),"wallpapers"=>("https://c13ank1ll-afterdark-wallpapers.sublimeoleander9.chatgpt.site/",""),_=>return Err("Unknown service".into())};open::that(first).or_else(|e|if fallback.is_empty(){Err(e)}else{open::that(fallback)}).map_err(|e|e.to_string())}).await
}
pub(crate) fn thumb(bytes:&[u8],size:u32)->Result<String>{
    let mut reader=ImageReader::new(Cursor::new(bytes)).with_guessed_format().map_err(|e|e.to_string())?;
    let mut limits=Limits::default();limits.max_image_width=Some(8192);limits.max_image_height=Some(8192);limits.max_alloc=Some(96*1024*1024);reader.limits(limits);
    let decoded=reader.decode().map_err(|e|e.to_string())?;let im=if decoded.width()<=size && decoded.height()<=size{decoded}else{decoded.thumbnail(size,size)};
    let mut output=Cursor::new(Vec::new());im.write_to(&mut output,ImageFormat::Png).map_err(|e|e.to_string())?;
    Ok(format!("data:image/png;base64,{}",base64::engine::general_purpose::STANDARD.encode(output.into_inner())))
}
fn file_thumb(path:&Path,size:u32)->Result<String>{
    let meta=fs::metadata(path).map_err(|e|e.to_string())?;if !meta.is_file()||meta.len()>20*1024*1024{return Err("Image unavailable".into())}
    thumb(&fs::read(path).map_err(|e|e.to_string())?,size)
}
#[tauri::command]
async fn cover(target:String,state:State<'_,Shared>)->Result<Option<String>>{
    let h=state.inner().clone();job(move||{
        // Do not accept an arbitrary local path from the WebView.
        let Some(id)=target.strip_prefix("playnite://playnite/start/")else{return Ok(None)};
        load_covers(&h)?;let path=h.bridge.lock().map_err(|_|"Bridge unavailable")?.covers.get(id).cloned();
        Ok(path.as_deref().and_then(|p|file_thumb(p,256).ok()))
    }).await
}
fn icon_paths(root:&Path,t:&Theme,patch:&str)->Vec<PathBuf>{
    if t.name=="Ruthless 1% Clubhouse"{
        let a=root.join("mc-patches").join("3c921187-b782-48ff-a76e-0ab79447720f.png");
        let b=root.join("mc-patches").join("e241bc0e-ceb7-40a6-a82f-b40d09a3e4b5.png");
        return match patch{"Holy Cross"=>vec![b],"Both crosses"=>vec![a,b],_=>vec![a]}
    }
    // Restrict themed images to the existing theme-icons directory.
    let leaf=t.icon.replace('\\',"/").split('/').last().unwrap_or("").to_owned();
    if leaf.is_empty()||leaf=="."||leaf==".."{return vec![]}
    let root=root.join("theme-icons");
    vec![root.join(format!("{leaf}.png")),root.join(Path::new(&leaf).with_extension("png")),root.join(leaf)].into_iter().filter(|p|p.is_file()).take(1).collect()
}
#[tauri::command]
async fn theme_icons(theme:String,patch:String,state:State<'_,Shared>)->Result<Vec<String>>{
    let h=state.inner().clone();job(move||{let t=library::theme_list(&h.root).into_iter().find(|t|t.name==theme).ok_or("Unknown theme")?;Ok(icon_paths(&h.root,&t,&patch).iter().filter_map(|p|file_thumb(p,128).ok()).collect())}).await
}
#[tauri::command]
async fn icon_audit(state:State<'_,Shared>)->Result<Vec<(String,bool)>>{
    let h=state.inner().clone();job(move||Ok(library::theme_list(&h.root).into_iter().map(|t|{let exists=icon_paths(&h.root,&t,"Both crosses").iter().any(|p|p.is_file());(t.name,exists)}).collect())).await
}
#[tauri::command]
async fn media_track()->Result<media::Track>{job(media::current).await}
#[tauri::command]
fn media_key(action:String)->Result<()>{media::send(&action)}
#[tauri::command]
async fn check_update()->Result<Option<update::Manifest>>{job(update::check).await}
#[tauri::command]
async fn install_update(app:tauri::AppHandle,state:State<'_,Shared>)->Result<()>{
    let h=state.inner().clone();
    job(move||update::install(&h.root)).await?;app.exit(0);Ok(())
}
#[tauri::command]
fn frontend_ready(state:State<'_,Shared>)->Result<()>{
    if let Some(path)=&state.ready{library::atomic_write(path,b"ready")?}Ok(())
}
fn parse_args()->Result<(PathBuf,Option<PathBuf>)>{
    let mut args=std::env::args_os().skip(1);
    let mut root=None;let mut ready=None;
    while let Some(arg)=args.next(){match arg.to_str(){Some("--root")=>root=args.next().map(PathBuf::from),Some("--ready-file")=>ready=args.next().map(PathBuf::from),_=>{}}}
    let root=root.unwrap_or_else(||std::env::current_exe().ok().and_then(|p|p.parent().map(Path::to_path_buf)).unwrap_or_default());
    let root=root.canonicalize().map_err(|e|e.to_string())?;
    if !root.join("GamingHub.ps1").is_file()&&!root.join("library.json").is_file(){return Err("Open Gaming Hub from the existing installation folder. The Rust migration keeps your files there.".into())}
    if let Some(p)=&ready{let dir=root.join("rust-runtime");if !p.parent().and_then(|p|p.canonicalize().ok()).zip(dir.canonicalize().ok()).map(|(a,b)|a==b).unwrap_or(false){return Err("Invalid update readiness path".into())}}
    Ok((root,ready))
}
fn run()->Result<()>{
    let (root,ready)=parse_args()?;
    let path=root.join("library.json");
    let games=if path.exists(){library::list_json(&path)?}else{vec![]};
    let h=Arc::new(Hub{root,games:Mutex::new(games),bridge:Mutex::new(Bridge::default()),ready});
    tauri::Builder::default().manage(h)
        .invoke_handler(tauri::generate_handler![load,sync_library,launch_game,favorite,remove_game,add_game,scan_drives,list_launchers,save_preferences,backup_library,google_backup,open_location,open_service,cover,theme_icons,icon_audit,media_track,media_key,check_update,install_update,frontend_ready])
        .run(tauri::generate_context!()).map_err(|e|e.to_string())
}
fn main(){
    if let Err(e)=run(){rfd::MessageDialog::new().set_title("Afterdark Gaming Hub").set_description(&format!("Rust migration could not start. Your existing library is unchanged.\n{e}")).set_level(rfd::MessageLevel::Error).show();}
}
