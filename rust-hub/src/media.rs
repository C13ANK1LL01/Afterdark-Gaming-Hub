use crate::library::Result;
use serde::Serialize;
use windows::{Media::Control::GlobalSystemMediaTransportControlsSessionManager,Storage::Streams::DataReader,Win32::UI::Input::KeyboardAndMouse::{keybd_event,KEYEVENTF_KEYUP,KEYBD_EVENT_FLAGS}};
#[derive(Default,Serialize)]
pub struct Track{pub title:String,pub artist:String,pub album:String,pub art:Option<String>}
pub fn current()->Result<Track>{
    let manager=GlobalSystemMediaTransportControlsSessionManager::RequestAsync().and_then(|x|x.get()).map_err(|e|e.to_string())?;
    let sessions=manager.GetSessions().map_err(|e|e.to_string())?;
    for i in 0..sessions.Size().map_err(|e|e.to_string())?{
        let session=sessions.GetAt(i).map_err(|e|e.to_string())?;
        if !session.SourceAppUserModelId().map_err(|e|e.to_string())?.to_string_lossy().to_lowercase().contains("spotify"){continue}
        let media=session.TryGetMediaPropertiesAsync().and_then(|x|x.get()).map_err(|e|e.to_string())?;
        let art=(||{
            let stream=media.Thumbnail().ok()?.OpenReadAsync().ok()?.get().ok()?;
            let size=stream.Size().ok()?;if size==0||size>4*1024*1024{return None}
            let reader=DataReader::CreateDataReader(&stream.GetInputStreamAt(0).ok()?).ok()?;
            reader.LoadAsync(size as u32).ok()?.get().ok()?;
            let mut bytes=vec![0u8;size as usize];reader.ReadBytes(&mut bytes).ok()?;
            crate::thumb(&bytes,128).ok()
        })();
        return Ok(Track{title:media.Title().map_err(|e|e.to_string())?.to_string_lossy(),artist:media.Artist().map_err(|e|e.to_string())?.to_string_lossy(),album:media.AlbumTitle().map_err(|e|e.to_string())?.to_string_lossy(),art})
    }Ok(Track::default())
}
pub fn send(action:&str)->Result<()>{
    let key=match action{"previous"=>177,"toggle"=>179,"next"=>176,_=>return Err("Invalid media action".into())};
    unsafe{keybd_event(key,0,KEYBD_EVENT_FLAGS(0),0);keybd_event(key,0,KEYEVENTF_KEYUP,0)}Ok(())
}
