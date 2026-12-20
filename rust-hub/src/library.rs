use serde::{Deserialize, Serialize};
use serde_json::Value;
use std::{collections::{BTreeMap, HashMap, HashSet}, fs, io::{Read, Write}, path::{Path, PathBuf}};
use chrono::Local;
pub type Result<T> = std::result::Result<T,String>;
#[derive(Clone, Debug, Default, Serialize, Deserialize, PartialEq)]
#[serde(default)]
pub struct Game {
    pub name: String, pub target: String, pub source: String,
    pub installed: bool, pub favorite: bool, pub last: String,
    // Maintain any future fields that older or newer builds add.
    #[serde(flatten)] pub extra: BTreeMap<String, Value>,
}
#[derive(Deserialize, Clone, Default)]
#[serde(default)]
pub struct BridgeGame { pub id: String, pub name: String, pub source: String, pub installed: bool }
#[derive(Serialize, Deserialize, Clone)]
pub struct Theme { pub name: String, pub colors: [String;3], #[serde(default)] pub icon: String }
#[derive(Serialize, Deserialize, Clone)]
#[serde(default)]
pub struct Visual { pub opacity: u32, pub size: u32, pub cover: u32 }
impl Default for Visual {fn default()->Self{Self{opacity:50,size:64,cover:150}}}
#[derive(Serialize, Deserialize, Clone)]
pub struct Preferences {pub theme:String,pub motion:bool,pub speed:u32,pub visual:Visual,pub auto_update:bool,pub sidebar:bool,pub patch:String}
pub fn text(path:&Path,max:u64)->Result<String> {
    let f=fs::File::open(path).map_err(|e|e.to_string())?;
    if f.metadata().map_err(|e|e.to_string())?.len()>max {return Err("File is too large".into())}
    let mut bytes=Vec::new(); f.take(max+1).read_to_end(&mut bytes).map_err(|e|e.to_string())?;
    if bytes.len() as u64>max {return Err("File is too large".into())}
    String::from_utf8(bytes).map(|s|s.trim_start_matches('\u{feff}').to_owned()).map_err(|e|e.to_string())
}
pub fn read_json<T:serde::de::DeserializeOwned>(path:&Path)->Result<T>{serde_json::from_str(&text(path,64*1024*1024)?).map_err(|e|e.to_string())}
pub fn list_json<T:serde::de::DeserializeOwned>(path:&Path)->Result<Vec<T>> {
    let v:Value=read_json(path)?;
    match v {Value::Null=>Ok(vec![]),Value::Array(_)=>serde_json::from_value(v).map_err(|e|e.to_string()),Value::Object(_)=>serde_json::from_value(v).map(|r|vec![r]).map_err(|e|e.to_string()),_=>Err("Invalid library structure".into())}
}
pub fn get_pref(root:&Path,name:&str,default:&str)->String{text(&root.join(name),65536).ok().map(|t|t.trim().to_owned()).filter(|s|!s.is_empty()).unwrap_or(default.into())}
pub fn preferences(root:&Path)->Preferences{
    let mut visual:Visual=read_json(&root.join("visual-settings.json")).unwrap_or_default();
    visual.opacity=visual.opacity.clamp(10,100);visual.size=visual.size.clamp(32,96);visual.cover=visual.cover.clamp(80,180);
    Preferences{theme:get_pref(root,"theme.txt","Afterdark"),motion:get_pref(root,"rust-motion.txt","off")=="on",speed:get_pref(root,"motion-speed.txt","1").parse::<u32>().unwrap_or(1).clamp(1,3),visual,auto_update:get_pref(root,"auto-update.txt","on")!="off",sidebar:get_pref(root,"sidebar.txt","open")!="closed",patch:get_pref(root,"clubhouse-patch.txt","Cross of Malta")}
}
pub fn atomic_write(path:&Path,bytes:&[u8])->Result<()>{
    let dir=path.parent().ok_or("Invalid output directory")?;
    let mut temp=tempfile::NamedTempFile::new_in(dir).map_err(|e|e.to_string())?;
    temp.write_all(bytes).map_err(|e|e.to_string())?;temp.as_file().sync_all().map_err(|e|e.to_string())?;
    temp.persist(path).map_err(|e|e.error.to_string())?;Ok(())
}
pub fn backup(root:&Path,manual:bool)->Result<Option<PathBuf>>{
    let from=root.join("library.json");if !from.is_file(){return Ok(None)}
    let dir=root.join("backups");fs::create_dir_all(&dir).map_err(|e|e.to_string())?;
    let stamp=Local::now().format(if manual{"%Y-%m-%d-%H%M%S-%3f"}else{"%Y-%m-%d"}).to_string();
    let target=dir.join(format!("library-{stamp}.json"));
    if !target.exists(){
        fs::copy(&from,&target).map_err(|e|e.to_string())?;
        for name in ["theme.txt","motion.txt","motion-speed.txt","visual-settings.json","clubhouse-patch.txt","sidebar.txt","auto-update.txt"]{
            let from=root.join(name);if from.is_file(){fs::copy(from,dir.join(format!("{stamp}-{name}"))).map_err(|e|e.to_string())?;}
        }
    }Ok(Some(target))
}
pub fn save(root:&Path,games:&[Game])->Result<()> {
    backup(root,false)?;
    atomic_write(&root.join("library.json"),&serde_json::to_vec_pretty(games).map_err(|e|e.to_string())?)
}
pub fn theme_list(root:&Path)->Vec<Theme>{
    let defaults=[("Afterdark",["#b78aff","#e6ccff","#21152f"]),("Vice City",["#ff77bb","#88ffee","#321933"]),("Liberty Night",["#88aaff","#bbccee","#172238"]),("Tactical",["#aabb77","#eeeeaa","#22291b"]),("Halloween",["#ffad66","#ffd8a8","#24190f"]),("Christmas",["#78dfa5","#ffb7bc","#14271e"]),("New Year",["#f9d77b","#fff1bf","#282316"]),("Valentine's Day",["#ff8dbb","#ffd1e4","#301522"]),("St Patrick's Day",["#91e88d","#d0ffbf","#142819"]),("Easter",["#c5b0ff","#f5d0ff","#242039"]),("Ruthless 1% Clubhouse",["#8b2929","#e0d9ca","#101010"])];
    let mut result:Vec<Theme>=defaults.into_iter().map(|(name,colors)|Theme{name:name.into(),colors:colors.map(str::to_owned),icon:String::new()}).collect();
    if let Ok(custom)=list_json::<Theme>(&root.join("themes.json")){for t in custom{
        if t.name.trim().is_empty()||!t.colors.iter().all(|c|c.len()==7&&c.starts_with('#')&&c[1..].bytes().all(|b|b.is_ascii_hexdigit())){continue}
        if let Some(existing)=result.iter_mut().find(|d|d.name==t.name){*existing=t}else{result.push(t)}
    }}result
}
pub fn save_prefs(root:&Path,p:&Preferences)->Result<()>{
    if !theme_list(root).iter().any(|t|t.name==p.theme)||!(1..=3).contains(&p.speed)||!(10..=100).contains(&p.visual.opacity)||!(32..=96).contains(&p.visual.size)||!(80..=180).contains(&p.visual.cover)||!["Cross of Malta","Holy Cross","Both crosses"].contains(&p.patch.as_str()){return Err("Invalid appearance settings".into())}
    for (name,value) in [("theme.txt",p.theme.clone()),("rust-motion.txt",if p.motion{"on"}else{"off"}.into()),("motion-speed.txt",p.speed.to_string()),("auto-update.txt",if p.auto_update{"on"}else{"off"}.into()),("sidebar.txt",if p.sidebar{"open"}else{"closed"}.into()),("clubhouse-patch.txt",p.patch.clone())]{atomic_write(&root.join(name),value.as_bytes())?}
    atomic_write(&root.join("visual-settings.json"),&serde_json::to_vec_pretty(&p.visual).map_err(|e|e.to_string())?)
}
pub fn add_or_update(games:&mut Vec<Game>,g:Game){
    if g.name.trim().is_empty()||g.target.trim().is_empty(){return}
    if let Some(existing)=games.iter_mut().find(|x|x.target.eq_ignore_ascii_case(&g.target)){existing.installed=g.installed;return}
    games.push(g)
}
pub fn merge_bridge(games:&mut Vec<Game>,incoming:Vec<BridgeGame>){
    let mut targets:HashMap<String,usize>=games.iter().enumerate().map(|(i,g)|(g.target.to_lowercase(),i)).collect();
    let mut local:HashMap<(String,String),usize>=games.iter().enumerate().filter(|(_,g)|!g.target.starts_with("playnite:")).map(|(i,g)|((g.name.to_lowercase(),g.source.to_lowercase()),i)).collect();
    let mut removed=HashSet::new();
    for x in incoming{
        if x.id.is_empty()||x.name.is_empty(){continue}
        let target=format!("playnite://playnite/start/{}",x.id);
        let local_id=local.remove(&(x.name.to_lowercase(),x.source.to_lowercase()));
        let i=if let Some(&i)=targets.get(&target.to_lowercase()){i}else{
            let i=games.len();targets.insert(target.to_lowercase(),i);
            games.push(Game{name:x.name.clone(),target:target.clone(),source:x.source.clone(),installed:x.installed,..Default::default()});i
        };
        if let Some(j)=local_id{if j!=i{
            let previous_favorite=games[j].favorite;let previous_last=games[j].last.clone();
            games[i].favorite|=previous_favorite;
            if previous_last>games[i].last{games[i].last=previous_last}
            removed.insert(j);
        }}
        games[i].name=x.name;games[i].source=x.source;games[i].installed=x.installed;
    }
    let mut i=0;games.retain(|_|{let keep=!removed.contains(&i);i+=1;keep});
}
#[cfg(test)]
mod tests{
    use super::*;
    #[test] fn roundtrip_and_backup() {
        let dir=tempfile::tempdir().unwrap();
        let root=dir.path();
        fs::write(root.join("library.json"),b"\xef\xbb\xbf[{\"name\":\"Example\",\"target\":\"steam://rungameid/1\",\"favorite\":true,\"installed\":true,\"source\":\"Steam\",\"last\":\"2026-12-01 15:00\",\"extraField\":42}]").unwrap();
        let mut games=list_json::<Game>(&root.join("library.json")).unwrap();
        games[0].installed=false;save(root,&games).unwrap();
        assert_eq!(list_json::<Game>(&root.join("library.json")).unwrap(),games);
        assert!(games[0].favorite);assert_eq!(games[0].extra["extraField"],42);
        assert_eq!(fs::read_dir(root.join("backups")).unwrap().count(),1);
    }
    #[test] fn bridge_preserves_favorite_and_last() {
        let mut games=vec![Game{name:"Example".into(),target:"steam://rungameid/1".into(),source:"Steam".into(),favorite:true,last:"2026-12-01".into(),..Default::default()}];
        let incoming=BridgeGame{id:"abc".into(),name:"Example".into(),source:"Steam".into(),installed:true};
        merge_bridge(&mut games,vec![incoming.clone(),incoming]);assert_eq!(games.len(),1);assert!(games[0].favorite&&games[0].installed);assert_eq!(games[0].last,"2026-12-01");
    }
}
