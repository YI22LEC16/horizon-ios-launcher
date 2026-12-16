//! LEC启动器自己的 iOS 引擎入口。
//!
//! 定位：根据 horizon-rust/horizon 开发移植的 iOS 平台启动器；
//! 除必要的引擎移植外其余从零自写，不照搬其他启动器源码，只借鉴思路。
//! 这里是外壳（SwiftUI）和引擎（Horizon）之间我们自己设计的 C 接口：
//! - `lec_engine_abi_version`：接口版本
//! - `lec_engine_resources_ready`：设备上资源是否真的齐了
//! - `lec_prepare_assemble`：我们自己的资源组装（prepare.rs）
//! - `lec_prepare_missing_count`：还缺几张核心数据表
//! - `lec_engine_start`：进引擎（标题画面）。资源没齐时返回
//!   `LEC_ENGINE_NO_RESOURCES`，外壳走我们自己的资源准备页，
//!   不假装启动。资源齐时在主线程调用引擎入口，窗口/事件循环
//!   交给引擎（winit），返回时说明引擎已退出。

mod prepare;

use std::ffi::{CStr, CString};
use std::os::raw::{c_char, c_int, c_void};
use std::path::PathBuf;

pub const LEC_ENGINE_OK: c_int = 0;
pub const LEC_ENGINE_NO_RESOURCES: c_int = 2;
pub const LEC_ENGINE_BAD_ARGS: c_int = 3;
pub const LEC_PREPARE_FAILED: c_int = 4;
/// 组装做完了，但核心数据表还没齐（我们自己的导出器逐个补）。
pub const LEC_PREPARE_PARTIAL: c_int = 5;

/// 接口版本，外壳用来确认接的是我们的引擎库。
#[no_mangle]
pub extern "C" fn lec_engine_abi_version() -> u32 {
    2
}

fn c_path(ptr: *const c_char) -> Option<PathBuf> {
    if ptr.is_null() {
        return None;
    }
    let s = unsafe { CStr::from_ptr(ptr) }.to_str().ok()?;
    if s.is_empty() {
        return None;
    }
    Some(PathBuf::from(s))
}

/// 1 = 资源齐了，0 = 没齐，负数 = 参数不对。
/// 齐的标准：清单在、assets 在、核心数据表一张不缺。
#[no_mangle]
pub extern "C" fn lec_engine_resources_ready(game_dir: *const c_char) -> c_int {
    match c_path(game_dir) {
        Some(dir) => {
            if prepare::resources_complete(&dir) {
                1
            } else {
                0
            }
        }
        None => -1,
    }
}

/// 还缺几张核心数据表；还没组装过返回 -1。
#[no_mangle]
pub extern "C" fn lec_prepare_missing_count(game_dir: *const c_char) -> c_int {
    match c_path(game_dir) {
        Some(dir) => prepare::missing_count(&dir),
        None => -1,
    }
}

/// 进度回调：fraction 0..1，message 是给用户看的中文阶段文案。
pub type LecPrepareProgress = extern "C" fn(*mut c_void, f32, *const c_char);

/// 我们自己的资源组装。外壳先把游戏文件下载校验好放进
/// `<game_dir>/game-files/`，这里解包、合并、写清单。
/// 返回 0 = 全部齐了；5 = 组装完成但数据表还没齐；
/// 4 = 失败（错误文案写进 error_out，可空）；3 = 参数不对。
/// 在后台线程调用，别占主线程。
#[no_mangle]
pub extern "C" fn lec_prepare_assemble(
    game_dir: *const c_char,
    progress: Option<LecPrepareProgress>,
    context: *mut c_void,
    error_out: *mut c_char,
    error_capacity: c_int,
) -> c_int {
    let Some(dir) = c_path(game_dir) else {
        return LEC_ENGINE_BAD_ARGS;
    };
    let report = |fraction: f32, message: &str| {
        if let Some(callback) = progress {
            if let Ok(text) = CString::new(message) {
                callback(context, fraction, text.as_ptr());
            }
        }
    };
    match prepare::assemble(&dir, &report) {
        Ok(missing) if missing.is_empty() => LEC_ENGINE_OK,
        Ok(_) => LEC_PREPARE_PARTIAL,
        Err(message) => {
            if !error_out.is_null() && error_capacity > 1 {
                let bytes = message.as_bytes();
                let count = bytes.len().min(error_capacity as usize - 1);
                unsafe {
                    std::ptr::copy_nonoverlapping(bytes.as_ptr(), error_out as *mut u8, count);
                    *error_out.add(count) = 0;
                }
            }
            LEC_PREPARE_FAILED
        }
    }
}

/// 进引擎。必须在主线程调用。
/// 返回 LEC_ENGINE_NO_RESOURCES 时引擎没有启动，外壳留在准备页可返回；
/// 资源齐时调用引擎入口（阻塞到引擎退出），返回 LEC_ENGINE_OK。
#[no_mangle]
pub extern "C" fn lec_engine_start(
    game_dir: *const c_char,
    player_name: *const c_char,
) -> c_int {
    let Some(dir) = c_path(game_dir) else {
        return LEC_ENGINE_BAD_ARGS;
    };
    if !prepare::resources_complete(&dir) {
        return LEC_ENGINE_NO_RESOURCES;
    }
    // 游戏目录、资源目录和离线名字通过环境交给引擎；
    // 工作目录切到游戏目录，存档/模组都落沙盒里。
    std::env::set_var("HOME", &dir);
    std::env::set_var("LEC_RESOURCES_DIR", prepare::resources_dir(&dir));
    if let Some(name) = c_path(player_name) {
        std::env::set_var("LEC_PLAYER_NAME", &name);
        std::env::set_var("HORIZON_PLAYER_NAME", name);
    }
    let _ = std::env::set_current_dir(&dir);
    horizon_game::run_main(|| {
        horizon_game::main();
    });
    LEC_ENGINE_OK
}
