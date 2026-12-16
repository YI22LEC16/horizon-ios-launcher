//! LEC启动器自己的 iOS 引擎入口。
//!
//! 定位：根据 horizon-rust/horizon 开发移植的 iOS 平台启动器；
//! 除必要的引擎移植外其余从零自写，不照搬其他启动器源码，只借鉴思路。
//! 这里是外壳（SwiftUI）和引擎（Horizon）之间我们自己设计的 C 接口：
//! - `lec_engine_abi_version`：接口版本
//! - `lec_engine_resources_ready`：设备上资源是否已准备好
//! - `lec_engine_start`：进引擎（标题画面）。资源没准备好时返回
//!   `LEC_ENGINE_NO_RESOURCES`，外壳显示我们自己的诚实状态页，
//!   不假装启动。资源在时在主线程调用引擎入口，窗口/事件循环
//!   交给引擎（winit），返回时说明引擎已退出。

use std::ffi::CStr;
use std::os::raw::{c_char, c_int};
use std::path::{Path, PathBuf};

pub const LEC_ENGINE_OK: c_int = 0;
pub const LEC_ENGINE_NO_RESOURCES: c_int = 2;
pub const LEC_ENGINE_BAD_ARGS: c_int = 3;

/// 接口版本，外壳用来确认接的是我们的引擎库。
#[no_mangle]
pub extern "C" fn lec_engine_abi_version() -> u32 {
    1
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

/// 资源目录里有没有引擎要的数据。资源准备流程（我们自己写，下一阶段）
/// 会把生成的数据放进 `<game_dir>/horizon-client/26.3/` 并写标记文件；
/// 之前设备上已有的资源也认这个目录。目录不存在或为空 = 没准备好。
fn resources_present(game_dir: &Path) -> bool {
    let dir = game_dir.join("horizon-client").join("26.3");
    match std::fs::read_dir(&dir) {
        Ok(mut entries) => entries.next().is_some(),
        Err(_) => false,
    }
}

/// 1 = 资源已准备好，0 = 没准备好，负数 = 参数不对。
#[no_mangle]
pub extern "C" fn lec_engine_resources_ready(game_dir: *const c_char) -> c_int {
    match c_path(game_dir) {
        Some(dir) => {
            if resources_present(&dir) {
                1
            } else {
                0
            }
        }
        None => -1,
    }
}

/// 进引擎。必须在主线程调用。
/// 返回 LEC_ENGINE_NO_RESOURCES 时引擎没有启动，外壳留在状态页可返回；
/// 资源在时调用引擎入口（阻塞到引擎退出），返回 LEC_ENGINE_OK。
#[no_mangle]
pub extern "C" fn lec_engine_start(
    game_dir: *const c_char,
    player_name: *const c_char,
) -> c_int {
    let Some(dir) = c_path(game_dir) else {
        return LEC_ENGINE_BAD_ARGS;
    };
    if !resources_present(&dir) {
        return LEC_ENGINE_NO_RESOURCES;
    }
    // 游戏目录和离线名字通过环境交给引擎的启动校验；
    // 工作目录切到游戏目录，存档/模组都落沙盒里。
    std::env::set_var("HOME", &dir);
    if let Some(name) = c_path(player_name) {
        std::env::set_var("LEC_PLAYER_NAME", name);
    }
    let _ = std::env::set_current_dir(&dir);
    horizon_game::run_main(|| {
        horizon_game::main();
    });
    LEC_ENGINE_OK
}
