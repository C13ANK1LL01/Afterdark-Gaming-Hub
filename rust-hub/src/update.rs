use crate::library::{self,Result};
use serde::{Deserialize,Serialize};
use semver::Version;
use reqwest::blocking::Client;
use sha2::{Sha256,Digest};
use std::{fs,io::{Read,Write},path::{Path,PathBuf},process::Command,time::{Duration,Instant}};
const FEED:&str="https://raw.githubusercontent.com/C13ANK1LL01/Afterdark-Gaming-Hub/main/rust-update.json";
const DOWNLOAD_BASE:&str="https://github.com/C13ANK1LL01/Afterdark-Gaming-Hub/releases/download/rust-v";
#[derive(Clone,Serialize,Deserialize)]
pub struct Manifest{pub version:String,pub url:String,pub sha256:String,pub bytes:u64}
impl Manifest{
    fn validate(&self)->Result<Version>{
        let v=Version::parse(&self.version).map_err(|_|"Invalid update version")?;
        if !v.pre.is_empty()||!v.build.is_empty()||self.url!=format!("{DOWNLOAD_BASE}{}/AfterdarkGamingHub.exe",self.version)||self.sha256.len()!=64||!self.sha256.bytes().all(|b|b.is_ascii_hexdigit())||self.bytes==0||self.bytes>80*1024*1024{return Err("Invalid Rust release manifest".into())}Ok(v)
    }
}
fn client()->Result<Client>{Client::builder().timeout(Duration::from_secs(90)).connect_timeout(Duration::from_secs(15)).user_agent("AfterdarkGamingHub-Rust").redirect(reqwest::redirect::Policy::limited(5)).build().map_err(|e|e.to_string())}
pub fn check()->Result<Option<Manifest>>{
    let response=client()?.get(FEED).query(&[("refresh",chrono::Utc::now().timestamp().to_string())]).send().map_err(|e|e.to_string())?;
    if response.status()==reqwest::StatusCode::NOT_FOUND{return Ok(None)}
    let response=response.error_for_status().map_err(|e|e.to_string())?;
    let mut bytes=Vec::new();response.take(65537).read_to_end(&mut bytes).map_err(|e|e.to_string())?;
    if bytes.len()>65536{return Err("Update manifest too large".into())}
    let m:Manifest=serde_json::from_slice(&bytes).map_err(|e|e.to_string())?;
    if m.validate()?>Version::parse(env!("CARGO_PKG_VERSION")).unwrap(){Ok(Some(m))}else{Ok(None)}
}
fn write_binary(m:&Manifest,dir:&Path)->Result<PathBuf>{
    let version=m.validate()?;let folder=dir.join(version.to_string());fs::create_dir_all(&folder).map_err(|e|e.to_string())?;
    let path=folder.join("AfterdarkGamingHub.exe");
    let mut response=client()?.get(&m.url).send().and_then(|r|r.error_for_status()).map_err(|e|e.to_string())?;
    let mut temp=tempfile::NamedTempFile::new_in(&folder).map_err(|e|e.to_string())?;
    let mut digest=Sha256::new();let mut actual=0;let mut chunk=[0u8;32768];
    loop{let n=response.read(&mut chunk).map_err(|e|e.to_string())?;if n==0{break}
        actual+=n as u64;if actual>m.bytes{return Err("Update exceeded declared length".into())}
        digest.update(&chunk[..n]);temp.write_all(&chunk[..n]).map_err(|e|e.to_string())?;
    }
    if actual!=m.bytes||!format!("{:x}",digest.finalize()).eq_ignore_ascii_case(&m.sha256){return Err("Update checksum or size mismatch".into())}
    temp.as_file().sync_all().map_err(|e|e.to_string())?;
    temp.persist(&path).map_err(|e|e.error.to_string())?;Ok(path)
}
pub fn install(root:&Path)->Result<()>{
    let m=check()?.ok_or("Already up to date")?;
    library::backup(root,true)?;
    let dir=root.join("rust-runtime");fs::create_dir_all(&dir).map_err(|e|e.to_string())?;
    let exe=write_binary(&m,&dir)?;
    let signal=dir.join(format!("ready-{}-{}.txt",std::process::id(),chrono::Utc::now().timestamp_millis()));
    let mut child=Command::new(&exe).arg("--root").arg(root).arg("--ready-file").arg(&signal).current_dir(root).spawn().map_err(|e|e.to_string())?;
    let start=Instant::now();loop{
        if signal.is_file(){
            fs::remove_file(&signal).ok();
            if let Err(e)=library::atomic_write(&dir.join("current.json"),&serde_json::to_vec_pretty(&m).map_err(|e|e.to_string())?){
                let _=child.kill();return Err(e)
            }return Ok(())
        }
        if child.try_wait().map_err(|e|e.to_string())?.is_some(){return Err("Replacement exited before its library opened. Current version was retained.".into())}
        if start.elapsed()>Duration::from_secs(30){let _=child.kill();let _=fs::remove_file(signal);return Err("Replacement did not become ready. Current version was retained.".into())}
        std::thread::sleep(Duration::from_millis(200));
    }
}
#[cfg(test)]
mod tests{
    use super::*;
    #[test]fn reject_untrusted_or_oversized_payloads(){
        let mut m=Manifest{version:"3.1.0".into(),url:format!("{DOWNLOAD_BASE}3.1.0/AfterdarkGamingHub.exe"),sha256:"a".repeat(64),bytes:1024};
        assert!(m.validate().is_ok());m.url="https://example.com/AfterdarkGamingHub.exe".into();assert!(m.validate().is_err());
        m.url=format!("{DOWNLOAD_BASE}3.1.0/AfterdarkGamingHub.exe");m.bytes=90*1024*1024;assert!(m.validate().is_err());
    }
}
