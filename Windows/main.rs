use std::{io::{self,Read},fs};
fn main()->Result<(),Box<dyn std::error::Error>> {
    let assets=std::env::current_exe()?.parent().unwrap().parent().unwrap().join("Assets");
    let mut raw=Vec::new();
    io::stdin().read_to_end(&mut raw)?;
    let audio:Vec<_>=raw.chunks_exact(2).map(|b|i16::from_le_bytes([b[0],b[1]]) as f32/32768.).collect();
    let mut m=tinyasr::Models::load(tinyasr::Files{asr:&fs::read(assets.join("ru.tzf"))?,vad:&fs::read(assets.join("vad.onnx"))?})?;
    m.set_threads(4);
    let mut t=tinyasr::Transcription::new(&m,"ru",4)?;
    t.push(&audio);
    t.finish();
    for w in t.flatten(){
        println!("{:.3}\t{:.3}\t{}",w.start,w.end,w.text);
    }
    Ok(())
}
