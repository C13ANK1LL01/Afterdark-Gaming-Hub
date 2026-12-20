use crate::library::Result;
use serde::Serialize;
use windows::{Media::Control::GlobalSystemMediaTransportControlsSessionManager,Storage::Streams::DataReader,Win32::UI::Input::KeyboardAndMouse::{keybd_event,KEYEVENTF_KEYUP,KEYBD_EVENT_FLAGS}};
#[derive(Default,Serialize)]
pub struct Track{pub title:String,pub artist:String,pub album:String,pub art:Option<String>}
use std::{sync::Mutex,time::{Duration,Instant}};

struct Artwork {
    key: (String,String,String),
    saved: Instant,
    image: String,
}
static LAST_ART: Mutex<Option<Artwork>> = Mutex::new(None);

fn artwork(cache:&Mutex<Option<Artwork>>, track:&Track, read:impl FnOnce()->Option<String>)->Option<String>{
    if track.title.is_empty(){return read()}
    let key=(track.title.clone(),track.artist.clone(),track.album.clone());
    if let Ok(guard)=cache.lock(){
        if let Some(entry)=guard.as_ref(){
            if entry.key==key && entry.saved.elapsed()<Duration::from_secs(120){
                return Some(entry.image.clone());
            }
        }
    }
    // Do not hold the lock across Windows media calls or image decoding.
    let image=read()?;
    if let Ok(mut guard)=cache.lock(){
        *guard=Some(Artwork{key,saved:Instant::now(),image:image.clone()});
    }
    Some(image)
}

#[test]
fn artwork_reuse_and_track_change(){
    let cache=Mutex::new(None);
    let mut t=Track{title:"First".into(),..Default::default()};
    assert_eq!(artwork(&cache,&t,||None),None);
    assert_eq!(artwork(&cache,&t,||Some("A".into())).as_deref(),Some("A"));
    assert_eq!(artwork(&cache,&t,||panic!("decoded twice")).as_deref(),Some("A"));
    t.artist="Another artist".into();
    assert_eq!(artwork(&cache,&t,||Some("B".into())).as_deref(),Some("B"));
    cache.lock().unwrap().as_mut().unwrap().saved-=Duration::from_secs(121);
    assert_eq!(artwork(&cache,&t,||Some("C".into())).as_deref(),Some("C"));
}
pub fn current()->Result<Track>{
    let manager=GlobalSystemMediaTransportControlsSessionManager::RequestAsync().and_then(|x|x.get()).map_err(|e|e.to_string())?;
    let sessions=manager.GetSessions().map_err(|e|e.to_string())?;
    for i in 0..sessions.Size().map_err(|e|e.to_string())?{
        let session=sessions.GetAt(i).map_err(|e|e.to_string())?;
        if !session.SourceAppUserModelId().map_err(|e|e.to_string())?.to_string_lossy().to_lowercase().contains("spotify"){continue}
        let media=session.TryGetMediaPropertiesAsync().and_then(|x|x.get()).map_err(|e|e.to_string())?;
        let mut track=Track{title:media.Title().map_err(|e|e.to_string())?.to_string_lossy(),artist:media.Artist().map_err(|e|e.to_string())?.to_string_lossy(),album:media.AlbumTitle().map_err(|e|e.to_string())?.to_string_lossy(),art:None};
        let art=artwork(&LAST_ART,&track,||{
            let stream=media.Thumbnail().ok()?.OpenReadAsync().ok()?.get().ok()?;
            let size=stream.Size().ok()?;if size==0||size>4*1024*1024{return None}
            let reader=DataReader::CreateDataReader(&stream.GetInputStreamAt(0).ok()?).ok()?;
            reader.LoadAsync(size as u32).ok()?.get().ok()?;
            let mut bytes=vec![0u8;size as usize];reader.ReadBytes(&mut bytes).ok()?;
            crate::thumb(&bytes,128).ok()
        });
        track.art=art;
        return Ok(track)
    }Ok(Track::default())
}
pub fn send(action:&str)->Result<()>{
    let key=match action{"previous"=>177,"toggle"=>179,"next"=>176,_=>return Err("Invalid media action".into())};
    unsafe{keybd_event(key,0,KEYBD_EVENT_FLAGS(0),0);keybd_event(key,0,KEYEVENTF_KEYUP,0)}Ok(())
}
