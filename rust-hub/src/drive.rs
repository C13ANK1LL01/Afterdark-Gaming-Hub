use std::{path::{Path, PathBuf}, fs, io};
use sha2::{Digest,Sha256};

pub fn destination(app:&str, description:&str) -> io::Result<Option<PathBuf>> {
    let Some(root) = rfd::FileDialog::new().set_title("Google Drive for desktop — choose My Drive or a synced folder").pick_folder() else {return Ok(None)};
    let dest = root.join(app);
    if rfd::MessageDialog::new().set_title("Copy to Google Drive")
        .set_description(format!("Copy {description} into {}? Choose a folder synced by Google Drive for desktop. Existing files will be kept.",dest.display()))
        .set_buttons(rfd::MessageButtons::YesNo).show()!=rfd::MessageDialogResult::Yes {return Ok(None)}
    Ok(Some(dest))
}
fn hash(path:&Path)->io::Result<Vec<u8>> {
    let mut h=Sha256::new();
    io::copy(&mut fs::File::open(path)?,&mut h)?;
    Ok(h.finalize().to_vec())
}
pub fn copy(src:&Path, target:&Path)->io::Result<bool> {
    if target.try_exists()? {return Ok(false)}
    let parent=target.parent().ok_or_else(||io::Error::other("Invalid destination"))?;
    fs::create_dir_all(parent)?;
    let mut tmp=tempfile::NamedTempFile::new_in(parent)?;
    io::copy(&mut fs::File::open(src)?,&mut tmp)?;
    tmp.as_file().sync_all()?;
    if hash(src)?!=hash(tmp.path())? {return Err(io::Error::other("Copy verification failed"))}
    tmp.persist_noclobber(target).map_err(|e|e.error)?;
    Ok(true)
}
#[test]
fn originals_and_existing_copies_survive() {
    let d=tempfile::tempdir().unwrap();
    let src=d.path().join("original");
    let target=d.path().join("My Drive/backup");
    fs::write(&src,b"first").unwrap();
    assert!(copy(&src,&target).unwrap());
    fs::write(&src,b"second").unwrap();
    assert!(!copy(&src,&target).unwrap());
    assert_eq!(fs::read(&target).unwrap(),b"first");
    assert_eq!(fs::read(&src).unwrap(),b"second");
}
