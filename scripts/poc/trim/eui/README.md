# POC-1a 闭包外删除（可重放）

need #561。证据：`evidence/loc-halving/poc1a/`。

## 内容

- `lists/L1-eui-own.list` — EUI-NEO 自有：apps/ examples/ tests/ modules/ 与未引用 components 头（324 文件）。
- `lists/L2-eui-3rd.list` — EUI-NEO core/include/3rd 真未编译文件（258 文件：miniaudio、core/audio、vulkan、sdl2 入口、linux_touch、glfw examples/tests/docs/deps、libpng 各架构目录、freetype gxvalid/otvalid/tools/非本平台 builds、tray example）。
- `lists/L7-headers.list` — 从未被任何编译单元 include 的公开头（5 文件）。
- `patches/eui-neo-wiring.patch` — EUI-NEO/CMakeLists.txt + 3rd/dependencies.cmake 接线修正（删死块、固定 glfw+opengl、去 SDL2/miniaudio 依赖）。
- `apply-trim.sh` — 按清单删文件 + 应用补丁。

## 判据

「可删」= 不在 `ninja -t deps` 编译期读入集合 ∧ 不在任何 CMakeLists 点名 ∧ 不在 Windows 交叉编译守卫 483 受编源清单。平台变体文件（`*_win` / `*_posix` / `_stub` / `_macos`）一律保留。

## 使用

```sh
bash scripts/poc/trim/eui/apply-trim.sh --dry-run   # 预演
bash scripts/poc/trim/eui/apply-trim.sh             # 执行（要求 EUI-NEO 工作区干净）
DEVDESK_JOBS=3 bash scripts/with-build-lock.sh bash scripts/build-test-run.sh --dev --no-test --no-run
```

## 已知必须保留（删了会红）

- `EUI-NEO/3rd/libpng-1.6.43/scripts/`：libpng CMakeLists 无条件 configure_file 读 awk 模板。
- `EUI-NEO/3rd/freetype/src/dlg/`：`ftdebug.h` 在 `FT_DEBUG_LOGGING` 分支引 `<dlg/dlg.h>`，当前构建不启用但属可选调试能力。
