use std::env;
use std::path::Path;

fn main() {
    let Some(path_arg) = env::args().nth(1) else {
        eprintln!("Usage: inspect_track <path>");
        std::process::exit(2);
    };
    match audio_indexer::index_file(Path::new(&path_arg), None) {
        Ok(track) => {
            println!("Title:        {}", track.title);
            println!("Artist:       {}", track.artist);
            println!("Album:        {:?}", track.album);
            println!("Composer:     {:?}", track.composer);
            println!("Genre:        {:?}", track.genre);
            println!("Year:         {:?}", track.year);
            println!("Track/Disc:   {:?}/{:?}", track.track_number, track.disc_number);
            println!("Format:       {:?}", track.format);
            println!("Duration ms:  {}", track.duration_ms);
            println!("Sample rate:  {:?} Hz", track.sample_rate);
            println!("Bitrate:      {:?} kbps", track.bitrate_kbps);
            println!("Bit depth:    {:?}-bit", track.bit_depth);
            println!("Channels:     {:?}", track.channels);
            println!("Byte size:    {} bytes", track.byte_size);
            println!("Dedup hash:   {:#018x}", track.dedup_hash);
            println!(
                "Cover art:    {}",
                track
                    .cover_art
                    .as_ref()
                    .map(|b| format!("{} bytes", b.len()))
                    .unwrap_or_else(|| "none".into())
            );
            println!(
                "Lyrics:       {}",
                track
                    .embedded_lyrics
                    .as_ref()
                    .map(|l| format!("{} chars", l.len()))
                    .unwrap_or_else(|| "none".into())
            );
            println!("Waveform bars: {} ({:?}...)", track.waveform_peaks.len(), &track.waveform_peaks[..12.min(track.waveform_peaks.len())]);
        }
        Err(err) => {
            eprintln!("Error: {err}");
            std::process::exit(1);
        }
    }
}
