//! LEC启动器自己的资源组装（Rust，自己写）。
//!
//! 上游 horizon-prepare 靠 Java 导出器，iPhone 上没有 Java。
//! 这里做我们能自己做的部分：
//! - 解 client jar 的 assets/、data/、pack.png 到资源目录
//! - 从 asset index 的 objects 里补全景、字体、内置包、语言、声音
//! - 合并 jar 里的数据文件成引擎要的表（block-tags、damage、worldgen 包）
//! - 写 horizon-resources.json 清单和 lec-prepare-status.json 状态
//!
//! 还没自己写完的 Java 导出表会如实列进状态文件的 missing 里，
//! 不假装准备完成。下载由外壳（Swift）从 Mojang 官方地址完成并校验
//! SHA-1，文件放在 `<game_dir>/game-files/`；本模块只读本地文件。

use serde_json::{json, Map, Value};
use sha2::{Digest, Sha256};
use std::collections::BTreeMap;
use std::fs;
use std::io::{Read, Write};
use std::path::{Path, PathBuf};

pub type Progress<'a> = &'a dyn Fn(f32, &str);

/// 引擎核心加载需要的表（Java 导出器产物）。我们逐个自己写 Rust 导出，
/// 没写完的在这里如实列出，resources_ready 以它们齐不齐为准。
pub const REQUIRED_TABLES: &[&str] = &[
    "facts.json",
    "model-states.json",
    "entity-models.json",
    "entity-types.json",
    "gameplay-facts.json",
    "block-behaviours.json",
    "creative-inventory.json",
    "mob-data.json",
    "command-registries.json",
    "registries.json",
    "commands.json",
    "items.json",
    "datafix-tables.json",
    "movement-properties.nbt",
    "attributes.json",
    "landing-definitions.json",
    "damage-catalog.json",
    "player-float-ids.json",
    "cached-collision.nbt",
    "render-definitions.json",
    "occlusion.nbt",
];

const WORLDGEN_BUNDLES: &[(&str, &str)] = &[
    ("noises", "worldgen/noise"),
    ("densities", "worldgen/density_function"),
    ("rules", "worldgen/material_rule"),
    ("conditions", "worldgen/material_condition"),
    ("settings", "worldgen/noise_settings"),
    ("carvers", "worldgen/carver"),
    ("biomes", "worldgen/biome"),
    ("world_presets", "worldgen/world_preset"),
    ("features", "worldgen/feature"),
    ("placed_features", "worldgen/placed_feature"),
    ("state_providers", "worldgen/block_state_provider"),
    ("biome_tags", "tags/worldgen/biome"),
    ("feature_tags", "tags/worldgen/feature"),
    ("block_tags", "tags/block"),
    ("fluid_tags", "tags/fluid"),
    ("processor_lists", "worldgen/processor_list"),
    ("template_pools", "worldgen/template_pool"),
    ("structures", "worldgen/structure"),
    ("structure_sets", "worldgen/structure_set"),
];

pub fn resources_dir(game_dir: &Path) -> PathBuf {
    game_dir.join("horizon-client").join("26.3")
}

pub fn missing_tables(resources: &Path) -> Vec<&'static str> {
    REQUIRED_TABLES
        .iter()
        .copied()
        .filter(|name| !resources.join(name).is_file())
        .collect()
}

/// 资源是否真的齐了：清单在、核心表齐、assets 在。
pub fn resources_complete(game_dir: &Path) -> bool {
    let resources = resources_dir(game_dir);
    resources.join("horizon-resources.json").is_file()
        && resources.join("assets").is_dir()
        && missing_tables(&resources).is_empty()
}

fn mkdir(path: &Path) -> Result<(), String> {
    fs::create_dir_all(path).map_err(|e| format!("{}: {e}", path.display()))
}

fn write_file(path: &Path, data: &[u8]) -> Result<(), String> {
    if let Some(parent) = path.parent() {
        mkdir(parent)?;
    }
    let tmp = path.with_extension("lec-part");
    {
        let mut file = fs::File::create(&tmp).map_err(|e| format!("{}: {e}", tmp.display()))?;
        file.write_all(data)
            .map_err(|e| format!("{}: {e}", tmp.display()))?;
    }
    fs::rename(&tmp, path).map_err(|e| format!("{}: {e}", path.display()))
}

fn sha256_file(path: &Path) -> Result<String, String> {
    let mut file = fs::File::open(path).map_err(|e| format!("{}: {e}", path.display()))?;
    let mut hash = Sha256::new();
    let mut buffer = [0u8; 64 * 1024];
    loop {
        let n = file
            .read(&mut buffer)
            .map_err(|e| format!("{}: {e}", path.display()))?;
        if n == 0 {
            break;
        }
        hash.update(&buffer[..n]);
    }
    Ok(hash.finalize().iter().map(|b| format!("{b:02x}")).collect())
}

type Jar = zip::ZipArchive<fs::File>;

fn open_jar(path: &Path) -> Result<Jar, String> {
    let file = fs::File::open(path).map_err(|e| format!("{}: {e}", path.display()))?;
    zip::ZipArchive::new(file).map_err(|e| format!("{}: {e}", path.display()))
}

type MemJar = zip::ZipArchive<std::io::Cursor<Vec<u8>>>;

/// 打开服务端游戏 jar。Mojang 下载的 server.jar 是启动器套娃包：
/// 真正的游戏 jar 在 META-INF/versions/ 里面一层，外层没有 data/。
/// 直接读外层会读到空数据（曾误报 client/server 不一致）。
/// 这里按 versions.list 找到内层 jar、校验 SHA-256 后打开它；
/// 不是套娃包就直接打开文件本身。
fn open_server_jar(path: &Path) -> Result<MemJar, String> {
    let bytes = fs::read(path).map_err(|e| format!("{}: {e}", path.display()))?;
    let mut outer = zip::ZipArchive::new(std::io::Cursor::new(bytes))
        .map_err(|e| format!("{}: {e}", path.display()))?;
    let names = jar_names(&outer);
    if !names.iter().any(|n| n == "META-INF/versions.list") {
        return Ok(outer);
    }
    let list = {
        let mut member = outer
            .by_name("META-INF/versions.list")
            .map_err(|e| e.to_string())?;
        let mut text = String::new();
        member
            .read_to_string(&mut text)
            .map_err(|e| format!("versions.list: {e}"))?;
        text
    };
    // 每行：sha256 \t 版本 \t 相对路径
    let mut entries = Vec::new();
    for line in list.lines() {
        if line.trim().is_empty() {
            continue;
        }
        let fields: Vec<&str> = line.split('\t').collect();
        if fields.len() != 3 {
            return Err("server jar 的 versions.list 格式不对，文件可能损坏".into());
        }
        entries.push((fields[0].to_string(), fields[2].to_string()));
    }
    if entries.len() != 1 {
        return Err("server jar 里应该只有一个游戏 jar，文件可能损坏".into());
    }
    let (checksum, relative) = &entries[0];
    if relative.contains("..") {
        return Err("server jar 里路径不安全，文件可能损坏".into());
    }
    let inner = {
        let mut member = outer
            .by_name(&format!("META-INF/versions/{relative}"))
            .map_err(|_| "server jar 里找不到内层游戏 jar，文件可能损坏".to_string())?;
        let mut data = Vec::with_capacity(member.size() as usize);
        member
            .read_to_end(&mut data)
            .map_err(|e| format!("内层游戏 jar: {e}"))?;
        data
    };
    let digest: String = Sha256::digest(&inner)
        .iter()
        .map(|b| format!("{b:02x}"))
        .collect();
    if &digest != checksum {
        return Err("server jar 内层游戏 jar 校验不过，文件可能损坏".into());
    }
    zip::ZipArchive::new(std::io::Cursor::new(inner))
        .map_err(|e| format!("内层游戏 jar: {e}"))
}

/// jar 里全部文件名（zip 9 的 file_names 返回 Result，逐个取）。
fn jar_names<R: Read + std::io::Seek>(jar: &zip::ZipArchive<R>) -> Vec<String> {
    jar.file_names()
        .filter_map(|name| name.ok().map(|name| name.into_owned()))
        .collect()
}

/// jar 里某个前缀下的全部 .json，合并成 {"minecraft:<相对路径>": "原文"}。
/// 这是引擎读的表格式（上游同格式，我们自己实现）。
fn json_bundle<R: Read + std::io::Seek>(jar: &mut zip::ZipArchive<R>, prefix: &str) -> Result<Map<String, Value>, String> {
    let names: Vec<String> = jar_names(jar)
        .into_iter()
        .filter(|name| name.starts_with(prefix) && name.ends_with(".json"))
        .collect();
    let mut out = Map::new();
    for name in names {
        let mut member = jar.by_name(&name).map_err(|e| e.to_string())?;
        let mut text = String::new();
        member
            .read_to_string(&mut text)
            .map_err(|e| format!("{name}: {e}"))?;
        let key = format!(
            "minecraft:{}",
            name[prefix.len()..].trim_end_matches(".json")
        );
        out.insert(key, Value::String(text));
    }
    Ok(out)
}

fn write_json(path: &Path, value: &Value) -> Result<(), String> {
    let text = serde_json::to_string_pretty(value).map_err(|e| e.to_string())?;
    write_file(path, text.as_bytes())
}

/// 解 client jar 的 assets/、data/、pack.png。已存在且大小一致的跳过，
/// 中断后重跑不用从头来。返回 (world_version, 文件数)。
fn extract_client(
    jar_path: &Path,
    resources: &Path,
    progress: Progress,
) -> Result<(Value, usize), String> {
    let mut jar = open_jar(jar_path)?;
    let version: Value = {
        let mut member = jar
            .by_name("version.json")
            .map_err(|_| "client jar 里没有 version.json".to_string())?;
        let mut text = String::new();
        member
            .read_to_string(&mut text)
            .map_err(|e| e.to_string())?;
        serde_json::from_str(&text).map_err(|e| format!("version.json: {e}"))?
    };
    let world_version = version
        .get("world_version")
        .cloned()
        .ok_or("version.json 没有 world_version")?;

    let names: Vec<String> = jar_names(&jar)
        .into_iter()
        .filter(|name| {
            (name.starts_with("assets/") || name.starts_with("data/") || name == "pack.png")
                && !name.ends_with('/')
                && !name.contains("..")
        })
        .collect();
    let total = names.len().max(1);
    for (index, name) in names.iter().enumerate() {
        if index % 200 == 0 {
            progress(
                0.15 + 0.45 * (index as f32 / total as f32),
                "正在解开游戏文件…",
            );
        }
        let target = resources.join(name);
        let (size, crc) = {
            let member = jar.by_name(name).map_err(|e| e.to_string())?;
            (member.size(), member.crc32())
        };
        if target.is_file()
            && fs::metadata(&target).map(|m| m.len()).unwrap_or(0) == size
            && file_crc32(&target) == Some(crc)
        {
            continue;
        }
        let mut member = jar.by_name(name).map_err(|e| e.to_string())?;
        let mut data = Vec::with_capacity(size as usize);
        member
            .read_to_end(&mut data)
            .map_err(|e| format!("{name}: {e}"))?;
        write_file(&target, &data)?;
    }
    Ok((world_version, names.len()))
}

fn file_crc32(path: &Path) -> Option<u32> {
    let mut file = fs::File::open(path).ok()?;
    let mut hasher = crc32fast::Hasher::new();
    let mut buffer = [0u8; 32 * 1024];
    loop {
        let n = file.read(&mut buffer).ok()?;
        if n == 0 {
            break;
        }
        hasher.update(&buffer[..n]);
    }
    Some(hasher.finalize())
}

/// asset index 里我们要补的种类：全景、字体、内置包、语言、声音。
/// 这些只在 asset objects 里，client jar 里是占位或没有。
fn indexed_wanted(name: &str) -> bool {
    name.starts_with("minecraft/textures/gui/title/background/panorama")
        || name.starts_with("minecraft/font/")
        || name.starts_with("minecraft/resourcepacks/")
        || name.starts_with("minecraft/lang/")
        || name == "pack.mcmeta"
        || name == "minecraft/sounds.json"
        || name.starts_with("minecraft/sounds/")
}

/// 把下载好的 asset objects 按 index 放到 assets/ 下（SHA-1 已由外壳校验）。
fn install_indexed_assets(
    game_files: &Path,
    resources: &Path,
    progress: Progress,
) -> Result<usize, String> {
    let index_path = game_files.join("asset-index.json");
    let Ok(index_text) = fs::read_to_string(&index_path) else {
        return Ok(0);
    };
    let index: Value =
        serde_json::from_str(&index_text).map_err(|e| format!("asset-index.json: {e}"))?;
    // index 也留一份在资源目录，引擎和以后增量准备都用得上。
    write_file(&resources.join("asset-index.json"), index_text.as_bytes())?;
    let Some(objects) = index.get("objects").and_then(Value::as_object) else {
        return Ok(0);
    };
    let wanted: Vec<(&String, &Value)> = objects
        .iter()
        .filter(|(name, _)| indexed_wanted(name))
        .collect();
    let total = wanted.len().max(1);
    let mut installed = 0;
    for (index, (name, entry)) in wanted.iter().enumerate() {
        if index % 100 == 0 {
            progress(
                0.60 + 0.15 * (index as f32 / total as f32),
                "正在放声音和界面文件…",
            );
        }
        let Some(hash) = entry.get("hash").and_then(Value::as_str) else {
            continue;
        };
        if hash.len() < 2 || name.contains("..") {
            continue;
        }
        let source = game_files
            .join("objects")
            .join(&hash[..2])
            .join(hash);
        if !source.is_file() {
            continue;
        }
        let target = resources.join("assets").join(name);
        let size = entry.get("size").and_then(Value::as_u64).unwrap_or(0);
        if target.is_file() && fs::metadata(&target).map(|m| m.len()).unwrap_or(0) == size {
            installed += 1;
            continue;
        }
        let data = fs::read(&source).map_err(|e| format!("{}: {e}", source.display()))?;
        write_file(&target, &data)?;
        installed += 1;
    }
    Ok(installed)
}

/// 数据表里能从 jar 数据文件直接合并的那些（server/client 一致性校验）。
fn merge_data_tables(
    client_jar: &Path,
    server_jar: &Path,
    resources: &Path,
    progress: Progress,
) -> Result<(), String> {
    progress(0.78, "正在合并游戏数据…");
    let mut client = open_jar(client_jar)?;
    let mut server = open_server_jar(server_jar)?;

    for (prefix, file) in [
        ("data/minecraft/tags/block/", "block-tags.json"),
        ("data/minecraft/damage_type/", "damage-types.json"),
        ("data/minecraft/tags/damage_type/", "damage-tags.json"),
    ] {
        let from_server = json_bundle(&mut server, prefix)?;
        if from_server.is_empty() {
            return Err(format!("{file} 在 server jar 里没有数据，文件可能损坏"));
        }
        let from_client = json_bundle(&mut client, prefix)?;
        if from_server != from_client {
            return Err(format!("{file} 在 client/server jar 里不一致，文件可能损坏"));
        }
        write_json(&resources.join(file), &Value::Object(from_server))?;
    }

    // 世界生成包：19 个 bundle + 结构模板。
    let worldgen = resources.join("worldgen");
    mkdir(&worldgen)?;
    for (name, path) in WORLDGEN_BUNDLES {
        let prefix = format!("data/minecraft/{path}/");
        let from_server = json_bundle(&mut server, &prefix)?;
        if from_server.is_empty() {
            return Err(format!("世界生成数据 {path} 是空的，文件可能损坏"));
        }
        let from_client = json_bundle(&mut client, &prefix)?;
        if from_server != from_client {
            return Err(format!("世界生成数据 {path} 在两个 jar 里不一致"));
        }
        let text = serde_json::to_string(&Value::Object(from_server))
            .map_err(|e| e.to_string())?;
        write_file(&worldgen.join(format!("{name}.json")), text.as_bytes())?;
    }
    let templates: Vec<String> = jar_names(&server)
        .into_iter()
        .filter(|name| {
            name.starts_with("data/minecraft/structure/") && name.ends_with(".nbt")
        })
        .collect();
    for name in templates {
        let relative = name.trim_start_matches("data/minecraft/structure/");
        if relative.contains("..") {
            continue;
        }
        let mut member = server.by_name(&name).map_err(|e| e.to_string())?;
        let mut data = Vec::new();
        member
            .read_to_end(&mut data)
            .map_err(|e| format!("{name}: {e}"))?;
        write_file(
            &worldgen.join("structure/minecraft").join(relative),
            &data,
        )?;
    }
    Ok(())
}

/// 组装入口：game-files 里要有 client.jar、server.jar（外壳下载校验好）。
/// 返回缺失的核心表名单（空 = 真正准备完成）。
pub fn assemble(game_dir: &Path, progress: Progress) -> Result<Vec<&'static str>, String> {
    let game_files = game_dir.join("game-files");
    let client_jar = game_files.join("client.jar");
    let server_jar = game_files.join("server.jar");
    if !client_jar.is_file() || !server_jar.is_file() {
        return Err("游戏文件还没下载完".into());
    }
    let resources = resources_dir(game_dir);
    mkdir(&resources)?;
    // 准备中途不算完成：先撤掉完成标记。
    let _ = fs::remove_file(resources.join("horizon-prepare.json"));

    progress(0.05, "正在校验游戏文件…");
    let client_sha256 = sha256_file(&client_jar)?;
    let server_sha256 = sha256_file(&server_jar)?;

    let (data_version, resource_files) = extract_client(&client_jar, &resources, progress)?;
    let indexed = install_indexed_assets(&game_files, &resources, progress)?;
    merge_data_tables(&client_jar, &server_jar, &resources, progress)?;

    progress(0.92, "正在写资源清单…");
    let missing = missing_tables(&resources);
    let manifest = json!({
        "schema": 7,
        "minecraft": "26.3",
        "client_sha256": client_sha256,
        "server_sha256": server_sha256,
        "data_version": data_version,
        "resource_files": resource_files,
        "lec_prepare": {
            "by": "LEC启动器自己的资源准备",
            "indexed_assets": indexed,
            "missing_tables": missing,
        }
    });
    write_json(&resources.join("horizon-resources.json"), &manifest)?;

    let status = json!({
        "stage": if missing.is_empty() { "complete" } else { "assembled" },
        "missing_tables": missing,
        "indexed_assets": indexed,
        "resource_files": resource_files,
    });
    write_json(&resources.join("lec-prepare-status.json"), &status)?;

    if missing.is_empty() {
        write_json(
            &resources.join("horizon-prepare.json"),
            &json!({ "output_version": 5 }),
        )?;
    }
    progress(1.0, "组装完成");
    Ok(missing)
}

/// 状态文件里的缺失表数量（外壳显示用）；没有状态文件返回 -1。
pub fn missing_count(game_dir: &Path) -> i32 {
    let resources = resources_dir(game_dir);
    if !resources.join("horizon-resources.json").is_file() {
        return -1;
    }
    missing_tables(&resources).len() as i32
}

pub fn status_summary(game_dir: &Path) -> BTreeMap<String, Value> {
    let resources = resources_dir(game_dir);
    let mut out = BTreeMap::new();
    out.insert(
        "missing".into(),
        json!(missing_tables(&resources)),
    );
    out
}
