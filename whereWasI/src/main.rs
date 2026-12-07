#![cfg_attr(windows, windows_subsystem = "windows")]

mod logic;
#[cfg(windows)]
mod win;

fn main() {
    #[cfg(windows)]
    win::run();
    #[cfg(not(windows))]
    eprintln!("WhereWasI is a Windows app. Build with --target x86_64-pc-windows-gnu.");
}
