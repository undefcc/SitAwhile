# 自动化部署方案（Web 版）

> 目标：`git push` 之后自动构建 Godot Web 包并部署到服务器，手机上直接打开。
> 状态：规划稿，等确认服务器形态后落地。

---

## 一、结论先行

**推荐分两步：**

1. **先接静态托管**（Cloudflare Pages / Netlify）：5 分钟接通、免费 HTTPS、自动部署，用来验证；
2. **再迁 VPS**（阿里云/腾讯云）：国内访问快，但要自己维护 nginx + 证书 + 备案。

如果一开始就确定要面向国内用户，**直接上 VPS**，省得迁移。

---

## 二、现状盘点

| 项 | 现状 | 对部署的影响 |
|---|---|---|
| 代码仓库 | `github.com/undefcc/SitAwhile` | ✅ CI 可直接拉 |
| Godot 版本 | 4.7 stable | CI 需装同版本 + Web 导出模板 |
| Web 包体积 | **39 MB**（wasm 39MB + pck 0.8MB） | 首屏需 gzip/brotli + CDN |
| 导出预设 | `Web`，输出 `build/web/index.html` | ✅ |
| **`custom_template/release`** | 指向 `/tmp/web_nothreads_release.zip` | ❌ **CI 上不存在，必须清空** |
| 本地补丁 | `index.js` 两处手机 stub | ❌ **HTTPS 下不需要**，CI 不应用 |
| 音频 | 依赖 AudioWorklet（需安全上下文） | HTTPS 后正常 |

**结论：CI 之前必须先改 `export_presets.cfg`，把 custom_template 清空。**

---

## 三、三种方案对比

| 方案 | 速度 | 成本 | 运维 | 国内体验 | 适合 |
|---|---|---|---|---|---|
| **A. Cloudflare Pages** | 5 分钟 | 免费 | 无 | 一般（需测） | 快速验证 |
| **B. VPS + GitHub Actions** | 1–2 小时 | ¥60–100/月 | 中 | **好** | 正式产品 |
| **C. GitHub Pages** | 10 分钟 | 免费 | 无 | 差（常被墙/慢） | 不推荐 |

> 39MB 的 wasm 在移动网络首屏较慢，**A/B 都建议上 CDN**（Cloudflare / 阿里云 CDN）。

---

## 四、推荐架构（方案 B）

```
开发者 git push
      │
      ▼
GitHub Actions
  1. 装 Godot 4.7 + Web 模板
  2. godot --headless --import
  3. godot --headless --export-release "Web"
  4. 产物 build/web/  → 压缩
      │
      ▼
rsync / scp 到 VPS 的 /var/www/sitawhile/releases/<sha>/
      │
      ▼
软链接 current → 最新 release（原子切换）
      │
      ▼
nginx 指向 current，开启 gzip + 缓存头
```

**要点：**

- **按 commit 建目录**：`releases/<短SHA>/`，`current` 软链指向它 → 回滚只需改软链；
- **构建与部署分离**：构建失败不影响线上；
- **密钥放 GitHub Secrets**，不放仓库。

---

## 五、GitHub Actions 工作流（可直接用）

`.github/workflows/deploy-web.yml`：

```yaml
name: Deploy Web

on:
  push:
    branches: [main]
  workflow_dispatch:

jobs:
  build:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4

      - name: Setup Godot
        uses: chickensoft-games/setup-godot@v2
        with:
          version: 4.7.0
          use-dotnet: false
          include-templates: true

      - name: Import assets
        run: godot --headless --path . --import

      - name: Export Web
        run: |
          mkdir -p build/web
          godot --headless --path . --export-release "Web" build/web/index.html

      - name: Upload artifact
        uses: actions/upload-artifact@v4
        with:
          name: web-build
          path: build/web/**

      - name: Deploy to VPS
        if: github.ref == 'refs/heads/main'
        env:
          SSH_KEY: ${{ secrets.VPS_SSH_KEY }}
          VPS_HOST: ${{ secrets.VPS_HOST }}
          VPS_USER: ${{ secrets.VPS_USER }}
          SHA: ${{ github.sha }}
        run: |
          mkdir -p ~/.ssh
          echo "$SSH_KEY" > ~/.ssh/id_ed25519
          chmod 600 ~/.ssh/id_ed25519
          ssh-keyscan -H "$VPS_HOST" >> ~/.ssh/known_hosts
          ssh "$VPS_USER@$VPS_HOST" "mkdir -p /var/www/sitawhile/releases/${SHA:0:8}"
          rsync -az --delete build/web/ "$VPS_USER@$VPS_HOST:/var/www/sitawhile/releases/${SHA:0:8}/"
          ssh "$VPS_USER@$VPS_HOST" "ln -sfn /var/www/sitawhile/releases/${SHA:0:8} /var/www/sitawhile/current"
```

**前提改动（必须先做）：**

```ini
# export_presets.cfg
custom_template/release=""      # 原来是 /tmp/web_nothreads_release.zip
```

---

## 六、服务器配置（nginx）

```nginx
server {
    listen 443 ssl http2;
    server_name sitawhile.example.com;

    root /var/www/sitawhile/current;
    index index.html;

    # wasm 必需
    types {
        application/wasm wasm;
    }

    gzip on;
    gzip_types application/wasm application/javascript text/html application/octet-stream;
    gzip_min_length 1024;

    # 不缓存 html，其它文件带 hash 的可长缓存
    location = /index.html { add_header Cache-Control "no-store"; }
    location ~* \.(wasm|pck|js|png|worklet\.js)$ {
        add_header Cache-Control "public, max-age=31536000, immutable";
    }

    # 安全头（可选，正式站建议）
    add_header X-Content-Type-Options nosniff;
}
```

HTTPS 用 `certbot --nginx -d sitawhile.example.com` 一条命令搞定。

> ⚠️ **不要**手动加 COOP/COEP——本项目已改成非线程构建，加了反而可能导致某些资源被拦。

---

## 七、域名与备案（国内必读）

| 情况 | 要不要备案 |
|---|---|
| 服务器在**中国大陆** + 用域名访问 | **必须 ICP 备案**（否则 80/443 被拦） |
| 服务器在**境外**（香港/新加坡） | 不需要，但国内访问慢 |
| 只用 **IP 访问**（无域名） | 不需要备案（体验差，且无 HTTPS 证书） |

**建议**：先买香港/新加坡轻量服务器（免备案、能上 HTTPS），验证阶段够用；确定要正式运营再迁大陆 + 备案。

---

## 八、密钥与安全

| Secret | 内容 |
|---|---|
| `VPS_SSH_KEY` | 部署专用私钥（**新建一把**，不要用你日常的） |
| `VPS_HOST` | 服务器 IP |
| `VPS_USER` | 部署用户（建议非 root，只对该目录有写权限） |

**注意：**
- 部署私钥只授权服务器，不用于 GitHub 推送；
- 服务器上 `chmod 700 ~/.ssh`，禁用密码登录；
- 数据库/后台密钥（未来阶段）单独管理，不进 CI。

---

## 九、版本与回滚

```
/var/www/sitawhile/
├── releases/
│   ├── a1b2c3d4/
│   └── e5f6g7h8/     ← 每次部署新建
└── current -> releases/e5f6g7h8
```

**回滚**（10 秒）：

```bash
ssh vps "ln -sfn /var/www/sitawhile/releases/<旧SHA> /var/www/sitawhile/current"
```

---

## 十、待办清单

### 必须先做（代码侧）

- [ ] `export_presets.cfg`：`custom_template/release` 改为 `""`
- [ ] 确认 `.github/workflows/deploy-web.yml` 已提交
- [ ] 本地验证 `godot --headless --export-release "Web"` 在**没有 custom_template** 时能成功（需先装 nothreads 模板或改回默认）

### 服务器侧（需你决定）

- [ ] 选服务器：香港/新加坡轻量（免备案）还是大陆 + 备案
- [ ] 配 SSH 密钥登录、建部署用户
- [ ] nginx + certbot
- [ ] 域名解析（可选）

### GitHub 侧

- [ ] 添加 3 个 Secrets
- [ ] 开启 Actions

---

## 十一、需要你提供的信息

1. **服务器**：有没有现成的？在哪（阿里云/腾讯云/海外）？什么配置？
2. **域名**：有吗？打算用哪个？
3. **面向用户**：国内为主还是全球？
4. **预算**：能接受多少/月的服务器成本？

> 有服务器我就能直接写死配置；没有的话，我建议先花 5 分钟接 Cloudflare Pages 验证，再决定要不要买服务器。

---

## 十二、本项目确定方案（caelus.cc + 阿里云深圳）

### 域名与线路

| 子域名 | 指向 | 备案 | 用途 |
|---|---|---|---|
| **`play.caelus.cc`** | Cloudflare Pages | **免备案**（海外节点） | 主站，海内外都能访问 |
| `cn.caelus.cc` | 阿里云深圳（轻量/ECS） | **需 ICP 备案** | 备案通过后启用，国内加速 |

> 主域名 `caelus.cc` 已在阿里云万网，DNS 也在阿里云 —— 加一条 CNAME 就能把子域名指到 Cloudflare Pages。

### 为什么先只上 Cloudflare Pages

- 免费、自动 HTTPS、全球 CDN；
- **不需要备案**（内容不在大陆服务器）；
- 今天就能让手机打开。

深圳服务器那条线等备案下来再接。

### 备案要点（深圳服务器）

| 项 | 说明 |
|---|---|
| 主体 | 个人或企业（阿里云备案系统） |
| 前提 | 阿里云**大陆**服务器（轻量应用服务器即可），域名已实名 |
| 周期 | 1–3 周 |
| 网站内容 | 备案时如实填写。**若填写"游戏"可能触发版号相关审核**，建议按"个人作品/网页应用"类目申报，并确保实际内容不涉及收费运营 |
| 之后 | 备案号需在页面底部展示 |

### 部署步骤（海外线，现在就能做）

1. 注册 Cloudflare（免费），创建 Pages 项目，项目名 `sitawhile`；
2. 在 Cloudflare 生成 **API Token**（权限：Cloudflare Pages - Edit），记下 **Account ID**；
3. GitHub 仓库 → Settings → Secrets and variables → Actions，添加：
   - `CLOUDFLARE_API_TOKEN`
   - `CLOUDFLARE_ACCOUNT_ID`
4. 推送代码 → Actions 自动构建并部署；
5. 阿里云 DNS 添加 CNAME：`play` → `sitawhile.pages.dev`；
6. Cloudflare Pages → Custom domains 添加 `play.caelus.cc`。

### 国内线（备案通过后）

1. 深圳服务器装 nginx；
2. `certbot --nginx -d cn.caelus.cc`；
3. 在 workflow 里加一个 `deploy-domestic` job，用 rsync 推到服务器（密钥见第八节）；
4. 阿里云 DNS 添加 `cn` 的 A 记录指向服务器 IP。

### 已完成的代码侧准备

- `export_presets.cfg`：`custom_template/release` 已清空（原来指向本机 `/tmp/...`，CI 上不存在）；
- `.github/workflows/deploy-web.yml`：构建 + Cloudflare Pages 部署；
- 构建产物在 `build/web/`，CI 每次全新生成。

---

## 服务器实际部署记录（2026-12-07）

### 环境

| 项 | 值 |
|---|---|
| 服务器 | 47.115.57.172（阿里云深圳，Ubuntu 24.04） |
| 已占用端口 | 80/81/443 = **Nginx Proxy Manager**（容器）；3000/3001/3100/3101/3200/8081/9000 已有其他服务 |
| 内存 | 1.6 GB（吃紧，只剩 ~180 MB 可用） |
| 磁盘 | 59 GB，用了 21 GB |

**注意：服务器上不能另装 nginx（80/443 已被 NPM 占用），必须接在 NPM 后面。**

### 实际架构

```
公网 :443 (NPM)
   └─ proxy host: play.caelus.cc → http://sitawhile-web:80
        └─ 容器 sitawhile-web（nginx:alpine）
             ├─ /usr/share/nginx/html ← 挂载 /var/www/sitawhile/current
             └─ gzip + application/wasm + 长缓存
```

### 部署命令（已验证可用）

```bash
SHA=$(git rev-parse --short HEAD)
ssh root@47.115.57.172 "mkdir -p /var/www/sitawhile/releases/$SHA"
rsync -az --delete build/web/ root@47.115.57.172:/var/www/sitawhile/releases/$SHA/
ssh root@47.115.57.172 "ln -sfn /var/www/sitawhile/releases/$SHA /var/www/sitawhile/current"
```

容器只需创建一次：

```bash
docker run -d --name sitawhile-web --restart unless-stopped \
  --network compose_default -p 3201:80 \
  -v /var/www/sitawhile/current:/usr/share/nginx/html:ro \
  -v /var/www/sitawhile/nginx.conf:/etc/nginx/conf.d/default.conf:ro \
  nginx:alpine
```

### 已验证

| 项 | 结果 |
|---|---|
| 容器状态 | Up，监听 3201 |
| 页面标题 | `SitAwhile` ✅ |
| `index.wasm` | `application/wasm`，39.5 MB ✅ |
| gzip | `Content-Encoding: gzip` 生效 ✅ |
| NPM → 容器 | 200 ✅ |

### 剩余步骤（需在控制台操作）

1. **DNS**：阿里云解析 → 添加 A 记录 `play` → `47.115.57.172`
2. **NPM**：http://47.115.57.172:81 → Proxy Hosts → Add：
   - Domain：`play.caelus.cc`
   - Forward：`http` / `sitawhile-web` / `80`
   - SSL 页签：Request a new certificate + Force SSL

### 踩坑记录

- **Cloudflare Pages 不可用**：单文件上限 25 MB，Godot 的 `index.wasm` 是 37.7 MB；
- **Cloudflare 报「项目不存在」**：wrangler v4 不再自动建项目，需先 `pages project create`（但受上一条限制，最终放弃）；
- 从本机直接访问 `:3201` 会得到 502，返回体是中文网关错误页 → **是本地网络（热点/企业网关）拦截非标准端口**，不是服务器问题；
- 服务器上没有 `wget`（NPM 容器内），验证连通性用 `curl` 或 `node`。

---

## 最终形态（2026-12-12）

### 结论：CI 只构建，部署在本地跑

实测所有「美国 GitHub runner → 中国服务器」的批量传输都会卡死：

| 路径 | 速度 | 结果 |
|---|---|---|
| Mac → 阿里云深圳 | 1.7 MB/s | ✅ 39 MB 约 20 秒 |
| GitHub runner → 深圳 ECS (rsync/scp) | ~20 KB/s | ❌ 卡住 12 分钟 |
| GitHub runner → OSS cn-shenzhen | — | ❌ `write operation timed out` |

所以：**GitHub Actions 只负责构建验证，部署由本机执行。**

### 目录结构

```
deploy/
├── deploy-local.sh      # 构建 + rsync 上传 + 软链切换（22 秒）
├── deploy-oss.sh        # 构建 → OSS → 服务器内网拉取（16 秒）
├── oss.py               # 无依赖的 OSS 上传 + 预签名 URL
├── nginx-sitawhile.conf # 容器内 nginx 配置
└── setup-server.sh      # 服务器一次性初始化
```

### 日常发布

```bash
cd ~/Documents/deepseek-harness/default-workspace/sit-awhile
./deploy/deploy-local.sh     # 或 ./deploy/deploy-oss.sh
```

### CI

`.github/workflows/deploy-web.yml` 只做：装 Blender 5.3 → Godot 导入 → 导出 Web → 上传 artifact。
push 后约 45 秒完成，用来确认「代码能构建」。

### 服务器

- NPM（80/443）反代 → 容器 `sitawhile-web:80`
- 容器挂载 `/var/www/sitawhile`，root 指向 `current` 软链
- 切换版本只改软链，**不需要重启容器**

---

## 服务器卡死事故（2026-12-20）

### 症状

- `ping` 正常（~45ms）
- `nc` 22/80/443 端口都显示能连上（TCP 握手成功）
- 但 **SSH 卡在 `Connection timed out during banner exchange`**、HTTPS 超时、阿里云云助手命令一直 Pending 后 Aborted

### 定位过程

1. 阿里云 API `DescribeInstances` → 实例状态 `Running`，不是关机；
2. 云监控：CPU 仅 13–30%（不是跑飞），但 **磁盘读 IOPS 连续 24 小时 1400–1700**；
3. 云助手下发诊断命令 → 一直 Pending，说明 **guest 里的用户态已经不动了**；
4. `RebootInstance` 后实例卡在 `Stopping` 超过 3 分钟（guest 不响应正常关机），最终自行完成；
5. 重启后翻上次开机的内核日志：

```
Dec 16  OOM Killer: java (jenkins) anon-rss:461MB → killed
Dec 17  OOM Killer: java (jenkins) anon-rss:377MB → killed
Dec 19  OOM Killer: java (jenkins) anon-rss:504MB → killed
Dec 20 12:34  OOM Killer: java (jenkins) anon-rss:409MB → killed
Dec 20 15:4x  systemd-journald: "Under memory pressure, flushing caches" 持续
```

### 根因

**2 核 2GB 实例 + 无 swap + Jenkins JVM 未限内存**

- Jenkins 的 `JAVA_OPTS` 只有 `-Djava.awt.headless=true`，**没有 `-Xmx`**，堆可以无限涨；
- 服务器上还跑着 MongoDB、3 个 Node 站点、NPM、9 个 Docker 容器；
- 内存被吃满 → 内核疯狂回收内存 → 大量进程进 D 状态 → 用户态整体卡死（所以端口能连、但没有响应）。

### 处置

| 动作 | 效果 |
|---|---|
| 阿里云 API `RebootInstance`（卡在 Stopping 只能等） | 恢复登录 |
| 加 2GB swap（`/swapfile` + fstab） | 兜底，避免 OOM 直接卡死 |
| Jenkins 加 `-Xmx384m -XX:MaxMetaspaceSize=192m`（systemd drop-in `/etc/systemd/system/jenkins.service.d/override.conf`） | 限制 JVM 无限膨胀 |
| 升级实例到 4GB | 根本解决 |

升级后：内存 3.5G（可用 2.3G）、负载 0.1、OOM 0 次、站点 200。

### 经验

1. **端口能连 + ping 通 ≠ 服务正常**：用户态卡死时 TCP 握手仍由内核完成；
2. Java 服务在 2G 机器上**必须**显式 `-Xmx`；
3. 小内存服务器建议**默认加 swap**；
4. 排查顺序：`DescribeInstances` 状态 → 云监控 CPU/IOPS → 云助手 → 内核日志 `journalctl -k | grep -i oom`。
