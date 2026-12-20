use crate::library::{self,Game,Result};
use std::{collections::HashSet,fs,path::{Path,PathBuf}};
use regex::Regex;
use winreg::{enums::*,RegKey};
use windows::Win32::Storage::FileSystem::{GetLogicalDrives,GetDriveTypeW};
use windows::core::PCWSTR;
fn uninstall_entries()->Vec<(String,String,String,String)>{
    let mut rows=Vec::new();
    for (hive,key) in [(HKEY_LOCAL_MACHINE,r"SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall"),(HKEY_LOCAL_MACHINE,r"SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall"),(HKEY_CURRENT_USER,r"SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall")]{
        if let Ok(parent)=RegKey::predef(hive).open_subkey(key){for name in parent.enum_keys().flatten(){
            if let Ok(k)=parent.open_subkey(name){
                let names:String=k.get_value("DisplayName").unwrap_or_default();if names.is_empty(){continue}
                rows.push((names,k.get_value("Publisher").unwrap_or_default(),k.get_value("InstallLocation").unwrap_or_default(),k.get_value("DisplayIcon").unwrap_or_default()));
            }
        }}
    }rows
}
pub fn launchers()->Vec<(String,bool)>{
    let rows=uninstall_entries();
    ["Steam","Epic Games","Rockstar Games","Ubisoft Connect","EA app","Battle.net","GOG Galaxy","Xbox"].into_iter().map(|name|(name.to_owned(),rows.iter().any(|r|r.0.to_lowercase().contains(&name.to_lowercase())))).collect()
}
fn string_field(text:&str,key:&str)->Option<String>{
    let re=Regex::new(&format!(r#""{}"\s+"([^"]+)""#,regex::escape(key))).ok()?;
    re.captures(text).and_then(|c|c.get(1)).map(|x|x.as_str().replace(r"\\",r"\"))
}
fn new_game(name:String,target:String,source:&str,installed:bool)->Game{Game{name,target,source:source.into(),installed,..Default::default()}}
fn extra(name:&str)->bool{
    let n=name.to_lowercase();
    ["battle.net","rockstar games launcher","ubisoft connect","ea app","steam","epic games launcher","gog galaxy","steamworks common redistributables"].contains(&n.as_str())||["bonus content","official score","soundtrack","dedicated server","digital artbook"].iter().any(|term|n.contains(term))
}
fn steam_roots()->HashSet<PathBuf>{
    let mut roots=HashSet::new();
    for(hive,key)in[(HKEY_CURRENT_USER,r"Software\Valve\Steam"),(HKEY_LOCAL_MACHINE,r"SOFTWARE\WOW6432Node\Valve\Steam")]{
        if let Ok(reg)=RegKey::predef(hive).open_subkey(key){for v in ["SteamPath","InstallPath"]{if let Ok(path)=reg.get_value::<String,_>(v){if !path.is_empty(){roots.insert(PathBuf::from(path));}}}}
    }
    let mask=unsafe{GetLogicalDrives()};
    for i in 0..26{if mask&(1<<i)==0{continue}let root=format!("{}:\\",(b'A'+i as u8)as char);let wide:Vec<u16>=root.encode_utf16().chain(Some(0)).collect();let kind=unsafe{GetDriveTypeW(PCWSTR(wide.as_ptr()))};
        if kind!=2&&kind!=3{continue}
        for p in ["Steam","SteamLibrary",r"Games\Steam",r"Games\SteamLibrary",r"Program Files (x86)\Steam",r"Program Files\Steam"]{roots.insert(Path::new(&root).join(p));}
    }
    let paths=roots.clone();let re=Regex::new(r#""path"\s+"([^"]+)""#).unwrap();
    for path in paths{if let Ok(doc)=library::text(&path.join(r"steamapps\libraryfolders.vdf"),8*1024*1024){for c in re.captures_iter(&doc){roots.insert(PathBuf::from(c[1].replace(r"\\",r"\")));}}}
    roots
}
pub fn scan()->Result<Vec<Game>>{
    let mut rows=Vec::new();
    for root in steam_roots(){
        if let Ok(entries)=fs::read_dir(root.join("steamapps")){for entry in entries.flatten(){
            let name=entry.file_name().to_string_lossy().into_owned();if !name.starts_with("appmanifest_")||!name.ends_with(".acf"){continue}
            if let Ok(doc)=library::text(&entry.path(),4*1024*1024){
                if let (Some(name),Some(id))=(string_field(&doc,"name"),string_field(&doc,"appid")){if id.bytes().all(|b|b.is_ascii_digit())&&!extra(&name){rows.push(new_game(name,format!("steam://rungameid/{id}"),"Steam",true))}}
            }
        }}
    }
    if let Some(data)=std::env::var_os("ProgramData"){
        let path=PathBuf::from(data).join(r"Epic\EpicGamesLauncher\Data\Manifests");
        if let Ok(entries)=fs::read_dir(path){for entry in entries.flatten(){
            let path=entry.path();if path.extension().and_then(|s|s.to_str())!=Some("item"){continue}
            if let Ok(v)=library::read_json::<serde_json::Value>(&path){
                if let (Some(name),Some(folder),Some(exe))=(v["DisplayName"].as_str(),v["InstallLocation"].as_str(),v["LaunchExecutable"].as_str()){
                    let target=Path::new(folder).join(exe);
                    if !extra(name){rows.push(new_game(name.into(),target.to_string_lossy().into_owned(),"Epic",target.is_file()));}
                }
            }
        }}
    }
    let icon_suffix=Regex::new(r",\s*-?\d+$").unwrap();
    for(name,publisher,location,icon)in uninstall_entries(){
        if location.is_empty()||extra(&name){continue}let p=publisher.to_lowercase();
        let source=if p.contains("ubisoft"){"Ubisoft"}else if p.contains("rockstar"){"Rockstar"}else if p.contains("electronic arts"){"EA"}else if p.contains("activision")||p.contains("blizzard"){"Battle.net"}else if p.contains("gog"){"GOG"}else if p.contains("bethesda"){"Bethesda"}else{continue};
        let icon=icon_suffix.replace(&icon,"");let target=PathBuf::from(icon.trim_matches('"'));
        if target.extension().and_then(|s|s.to_str()).map(|s|s.eq_ignore_ascii_case("exe")).unwrap_or(false)&&target.is_file(){rows.push(new_game(name,target.to_string_lossy().into_owned(),source,true))}
    }Ok(rows)
}
