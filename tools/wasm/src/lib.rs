//! The TinyASR C interface for the browser, plus what JavaScript needs to call it: memory and a clock.
pub use tinyasr::*;

#[link(wasm_import_module = "env")]
unsafe extern "C" {
    fn now() -> f64;
}

extern "C" fn clock() -> f64 {
    unsafe { now() }
}

#[unsafe(no_mangle)]
pub extern "C" fn asr_clock() -> extern "C" fn() -> f64 {
    clock
}

/// 16-byte aligned memory; `len` is needed again to free it.
#[unsafe(no_mangle)]
pub extern "C" fn asr_alloc(len: usize) -> *mut u8 {
    unsafe { std::alloc::alloc(std::alloc::Layout::from_size_align(len.max(1), 16).unwrap()) }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn asr_free(p: *mut u8, len: usize) {
    unsafe { std::alloc::dealloc(p, std::alloc::Layout::from_size_align(len.max(1), 16).unwrap()) }
}
