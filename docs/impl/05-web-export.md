# 网页版导出

## 一次性准备

Godot 4.7 的导出模板（约 1.28 GB）：

```bash
curl -L -o templates.tpz https://github.com/godotengine/godot/releases/download/4.7-stable/Godot_v4.7-stable_export_templates.tpz
unzip -o -j templates.tpz "templates/web_release.zip" "templates/web_debug.zip" \
      "templates/web_nothreads_release.zip" "templates/web_nothreads_debug.zip" \
      "templates/version.txt" -d ~/Library/Application\ Support/Godot/export_templates/4.7.stable
```

## 导出

```bash
Godot --headless --path <项目> --export-release "Web" build/web/index.html
```

产物：`index.html / index.js / index.wasm(39MB) / index.pck`。

## 本地预览

必须走 http，不能双击打开。用带 `application/wasm` MIME 的静态服务器：

```bash
python3 /tmp/serve_web.py web-build 8099
open -a "Google Chrome" http://127.0.0.1:8099/
```

## 踩过的坑

| 症状 | 原因 | 修法 |
|---|---|---|
| 四周黑边 | `stretch/scale_mode = integer` | 改 `fractional` |
| 火焰变成橘色平板 | 像素遮罩按 960×540 定格子 | 遮罩默认关闭 |
| 人物/火堆比例失真 | 同上，低分辨率缓冲被放大 | 同上 |
| 加载停在 Godot logo | 无头 Chrome 用 SwiftShader，耗时较长 | 真机浏览器正常，等 10–20 秒 |
| 键盘没反应 | canvas 未获得焦点 | 先点一下画面；`get_window().grab_focus()` |

## 发布建议

- 开 gzip/brotli，39 MB 的 wasm 能压到约 10 MB；
- 若开多线程（`thread_support`），服务器必须带 COOP/COEP 头。

## 手机局域网预览（临时改动）

手机用 `http://<Mac 的局域网 IP>:8099/` 打开时，会先报：

```
Secure Context - Check web server configuration (use HTTPS)
```

原因是 Godot 的 `index.js` **无条件**检查 `isSecureContext()`，和是否启用线程无关：

```js
if (!Features.isSecureContext()) {
    missing.push('Secure Context - Check web server configuration (use HTTPS)');
}
```

换成 `web_nothreads` 模板也没用（已验证 wasm 与模板一致、`pthread` 出现 0 次，仍报同一错误）。

第二条错误是 `ctx.audioWorklet.addModule` —— `AudioWorklet` 同样要求安全上下文。

### 本机为了手机预览做的两处 stub（仅 `web-build/index.js`）

```js
// 1. 跳过安全上下文检查
if (false && !Features.isSecureContext()) { ... }

// 2. 音频 worklet 直接短路
GodotAudio.audioPositionWorkletPromise = Promise.resolve();
GodotAudioWorklet.promise = Promise.reject(new Error("no audioWorklet")).catch(...);
```

- 原始文件备份：`web-build/index.js.bak`；
- 效果：**有画面、可操作、无声音**；
- **重新导出会覆盖这些改动**，需要重新打补丁。

### 正式发布不要用这套

任何 HTTPS 静态托管（Netlify / GitHub Pages / Cloudflare 隧道）都有受信任证书，不需要 stub，音频也正常。

### 局域网服务

```bash
python3 tools/serve_web.py web-build 8099        # 绑 0.0.0.0，手机可访问
```

脚本在 `pixel-campfire/tools/serve_web.py`；默认端口 8099，`.wasm` 的 MIME 与 COOP/COEP 头都已处理。
