# 篝火改造 · 截图存档

> 完整说明见 [../CAMPFIRE-REWORK.md](../CAMPFIRE-REWORK.md)

所有图都放在 `pixel-campfire/shots/`，本文件是索引。后面写总结文档时直接按编号引用，**注意「状态」列**：有些图是中间实验或已经回滚的版本，不要当成现状。

- 来源标 **Blender**：离线渲染，用于验证「3D 渲成像素」的参数
- 来源标 **Godot**：`--campfire-shot`（第 8 帧）或 `--campfire-late`（第 110 帧）实机截图

| # | 文件 | 内容 | 来源 | 状态 |
|---|---|---|---|---|
| 01 | `01-blender-smooth-128.png` | 原始洋葱体在 128×128 正交、无 AA 下直接渲染（对照组） | Blender | 参考 |
| 02 | `02-blender-pixel-128.png` | 同上，再加 20 色量化 + 1px 描边，证明「只降分辨率不够」 | Blender | 参考 |
| 03 | `03-godot-mesh-fire.png` | 工程最初的网格火（白底场景），后续所有改动的基线 | Godot | 历史基线 |
| 04 | `04-shader-5band.png` | 第一个改动：`campfire_flame.gdshader` 改成 5 色硬 ramp（左原始 / 右改动） | Godot | 已被 P0 替换 |
| 05 | `05-p0-first-volume.png` | P0 第一版体积火：7 舌 + 3 色阶 + 透明，但体量偏小 | Godot | 中间版 |
| 06 | `06-p0-fat.png` | 加大加胖后（box 1.0×1.2×1.0，radius 0.30） | Godot | 中间版 |
| 07 | `07-dark-scene-v1.png` | 换暗底第一版：暖光铺得太大，整片地面发红（问题图） | Godot | 已修正 |
| 08 | `08-snow-banded.png` | 雪地 + 色带版：同心圆环明显（问题图） | Godot | 已放弃 |
| 09 | `09-snow-white.png` | 雪地白为主 + 小暖光池（你说「外面蓝了」的那版） | Godot | 已回滚 |
| 10 | `10-warm-dark-ab.png` | 暖暗底 A/B：A 远场近黑 / B 暗棕（回滚依据） | Godot | 已回滚 |
| 11 | `11-particles-frame8.png` | P2 粒子：第 8 帧，粒子刚生成 | Godot | 已被修复版取代 |
| 12 | `12-particles-frame110.png` | P2 粒子：第 110 帧，修复半径复利 bug 之后 | Godot | 中间版 |
| 13 | `13-particles-compare.png` | 第 8 帧 vs 第 110 帧对照 | Godot | 中间版 |
| 14 | `14-burn-sweep.png` | P3+burn：burn 0.25 / 0.6 / 1.0 三档 | Godot | 现行参数 |
| 15 | `15-stones-5band.png` | P6：石头/木柴五档色阶（v2 暖灰） | Godot | **现行** |
| 16 | `16-stones-before-after.png` | 石头色阶 v1 土棕 vs v2 暖灰 | Godot | 现行 |
| 17 | `17-tongues-onion-lobes.png` | 洋葱体 + 4 个侧瓣的方案（你否掉了） | Godot | 已回滚 |
| 18 | `18-tongues-cones.png` | 三圆锥火舌方案（你说「变火苗了」的那版） | Godot | 已回滚 |
| 19 | `19-seam-before.png` | 火/木柴交界修正前：底部一条平直切线，木头被盖住 | Godot | 修正前 |
| 20 | `20-seam-after.png` | 交界修正后：底部包络 + 暗红描边 + 余烬光斑 + 木柴补光 | Godot | **现行** |
| 20b | `20b-seam-compare.png` | 19/20 并排对照（含局部） | Godot | **现行** |
| 21 | `21-five-band-dither.png` | 五档色阶 + 2×2 Bayer 抖动 + 不对称场（B1/B3） | Godot | **现行** |
| 21b | `21b-bands-compare.png` | 三档无抖动 vs 五档抖动，局部对照 | Godot | **现行** |
| 22 | `22-stones-handdrawn.png` | 石头改用手绘感：面法线 + 逐石头色调 | Godot | **现行** |
| 22b | `22b-stones-compare.png` | 石头平滑法线 vs 面法线，局部对照 | Godot | **现行** |
| 22c | `22c-stones-dither-bad.png` | 反面教材：石头也加抖动 → 整面变成棋盘格 | Godot | 已放弃 |
| 23 | `23-outer-b24a07.png` | 外焰最暗档改回 #b24a07，不再血红 | Godot | **现行** |
| 23b | `23b-outer-compare.png` | 血红边缘 vs #b24a07 边缘，局部对照 | Godot | **现行** |
| 24 | `24-base-flow.png` | 底部改成随角度起伏 + 四条外淌的火舌 | Godot | **现行** |
| 24b | `24b-base-flow-compare.png` | 椭圆底 vs 流体底，局部对照 | Godot | **现行** |
| 25 | `25-wider-waist.png` | 腰部加宽（腹部权重 +40%） | Godot | **现行** |
| 25b | `25b-waist-compare.png` | 收腰 vs 加宽，局部对照 | Godot | **现行** |
| 26 | `26-stones-cozy.png` | 石头改「温馨卡通」：圆润渐变 + 火光反弹 + 柔和描边 | Godot | **现行** |
| 26b | `26b-stones-cozy-compare.png` | 面法线硬切 vs 圆润卡通，局部对照 | Godot | 中间版 |
| 27 | `27-stones-soft.png` | 石头顶点圆化（40%）+ 软描边，边角不再锐 | Godot | **现行** |
| 27b | `27b-stones-soft-compare.png` | 硬描边 vs 软描边对照 | Godot | 中间版 |
| 28 | `28-stones-bevel.png` | 石头在 Blender 里加 Bevel + 平滑（边角真正变圆） | Godot | **现行** |
| 28b | `28b-stones-bevel-compare.png` | 只有 shader 圆化 vs 几何 Bevel，局部对照 | Godot | **现行** |
| 28c | `28c-stones-bevel-wide.png` | 整体效果（石圈 + 篝火） | Godot | 中间版 |
| 29 | `29-stones-rounder.png` | 石头更圆：Bevel 0.022 / 3 段 | Godot | **现行** |
| 29b | `29b-stones-rounder-compare.png` | 0.012/2 段 vs 0.022/3 段，局部对照 | Godot | **现行** |
| 29c | `29c-stones-rounder-wide.png` | 更圆之后的整体效果 | Godot | 中间版 |
| 30 | `30-stones-irregular.png` | 石头打散：逐块非均匀缩放 + 噪声位移，不再像饼干 | Godot | **现行** |
| 30b | `30b-stones-irregular-compare.png` | 统一圆饼 vs 不规则石块，整体对照 | Godot | 中间版 |
| 31 | `31-stones-exaggerated.png` | 夸张版：缩放 ±40%、位移 0.06–0.12、细分 2 级 | Godot | **现行** |
| 31b | `31b-stones-exaggerated-compare.png` | 中等 vs 夸张，整体对照 | Godot | 中间版 |
| 32 | `32-stones-cel.png` | 石头改赛璐璐：三档纯色 + 深色描边 + 暖调 | Godot | **现行** |
| 32b | `32b-stones-cel-compare.png` | 平滑三维光照 vs 赛璐璐，整体对照 | Godot | 中间版 |
| 33 | `33-stones-cute.png` | 石头调暖：暖高光 + 暖描边 + 逐块色相差 | Godot | **现行** |
| 33b | `33b-stones-cute-compare.png` | 偏冷 vs 偏暖可爱，整体对照 | Godot | 中间版 |
| 34 | `34-stones-grey-small.png` | 石头改小 + 低面数 + 暗灰白配色 | Godot | **现行** |
| 34b | `34b-stones-grey-compare.png` | 暖棕/大/密 vs 灰白/小/低模，整体对照 | Godot | 中间版 |
| 35 | `35-stones-warmgrey.png` | 去掉金属感：暖灰石色（R ≥ B）、降高光 | Godot | **现行** |
| 35b | `35b-stones-warmgrey-compare.png` | 银白 vs 暖灰，整体对照 | Godot | 中间版 |
| 36 | `36-stones-earth.png` | 石头更“土”：土黄灰三档 | Godot | **现行** |
| 36b | `36b-stones-earth-compare.png` | 暖灰 vs 土色，整体对照 | Godot | 中间版 |
| 37 | `37-stones-lowpoly-earth.png` | 出土味：逐面抖动 + 不再细分，12 块共 993 面 | Godot | **现行** |
| 37b | `37b-stones-lowpoly-compare.png` | 3261 面 vs 993 面，整体对照 | Godot | 中间版 |
| 38 | `38-stones-marble.png` | 石头加程序化大理石纹（不导入贴图） | Godot | **现行** |
| 38b | `38b-stones-marble-compare.png` | 纯土色 vs 大理石纹，整体对照 | Godot | 已放弃（脉纹像刮痕） |
| 39 | `39-stones-mottled.png` | 去掉脉纹，改成不规则斑块花纹（程序化） | Godot | **现行** |
| 39b | `39b-stones-mottled-compare.png` | 脉纹 vs 斑块，整体对照 | Godot | **现行** |
| 40 | `40-figure-blockout.png` | 坐姿人物占位 + 构图 | Godot | 已改为站姿 |
| 41 | `41-figure-standing.png` | 站姿人物占位（1.7m）+ 机位拉远 | Godot | 已替换 |
| 42 | `42-figure-girl-blockout.png` | 瘦小短发女生占位（1.42m，火保持不变） | Godot | 已替换 |
| 43 | `43-figure-first-pass.png` | 第一版人物模型：短发、淡蓝条纹长袖、黑皮短裤 | Godot | **现行** |
| 43b | `43b-figure-zoom.png` | 人物局部（条纹版） | Godot | 已替换 |
| 44 | `44-figure-blue-shirt.png` | 去掉条纹，改纯蓝衬衫 | Godot | **现行** |
| 44b | `44b-figure-blue-zoom.png` | 人物局部（纯蓝衬衫 + 眼睛） | Godot | 中间版 |
| 45 | `45-figure-chestnut.png` | 栗色 bob 发型（后脑鼓、侧发贴脸、短刘海） | Godot | **现行** |
| 45b | `45b-figure-chestnut-zoom.png` | 人物局部（发型细节） | Godot | 中间版 |
| 46 | `46-figure-socks.png` | 灰鞋 + 白袜子 | Godot | **现行** |
| 46b | `46b-figure-socks-zoom.png` | 人物局部（灰鞋白袜） | Godot | 中间版 |
| 47 | `47-figure-black-shoes.png` | 黑鞋 + 白袜（最终配色） | Godot | **现行** |
| 47b | `47b-figure-black-zoom.png` | 人物局部（黑鞋白袜） | Godot | 中间版 |
| 48 | `48-figure-static-final.png` | 人物定稿（静态，骨架试验已回退） | Godot | **现行** |
| 48b | `48b-figure-static-zoom.png` | 人物局部 | Godot | 中间版 |
| 49 | `49-figure-v3-white-ahoge.png` | 人物 v3：圆柱四肢、圆头、窄肩、白发 + 呆毛 | Godot | **现行** |
| 49b | `49b-figure-v3-zoom.png` | 人物局部（圆头/圆柱四肢） | Godot | 中间版 |
| 50 | `50-figure-bangs.png` | 齐刘海 + 直发垂落（正面） | Godot | **现行** |
| 50b | `50b-figure-bangs-zoom.png` | 人物局部（齐刘海，脸被挡住） | Godot | 已回退 |
| 51 | `51-figure-face-restored.png` | 回退到软 bob，脸露出来 | Godot | **现行** |
| 51b | `51b-figure-face-restored-zoom.png` | 人物局部（软 bob） | Godot | 中间版 |
| 52 | `52-figure-straight-hair.png` | 直发 + 两侧垂落到肩 | Godot | **现行** |
| 52b | `52b-figure-straight-zoom.png` | 人物局部（直发条，像蘑菇） | Godot | 已放弃 |
| 53 | `53-figure-hair-shell.png` | 头发改为「切球壳」：发际线贴合头骨 | Godot | **现行** |
| 53b | `53b-figure-hair-shell-zoom.png` | 人物局部（发际线 + 呆毛） | Godot | 中间版 |
| 54 | `54-figure-legs-fixed.png` | 修好腿部：脚落回地面 | Godot | **现行** |
| 54b | `54b-figure-legs-fixed-zoom.png` | 全身局部（鞋子、袜子、发型） | Godot | 中间版 |
| 55 | `55-figure-blonde-fluffy.png` | 淡黄发色 + 蓬松位移 | Godot | **现行** |
| 55b | `55b-figure-blonde-fluffy-zoom.png` | 人物局部（蓬松短发贴脸） | Godot | 中间版 |
| 56 | `56-figure-hair-fall.png` | 发盖 + 独立下垂的发帘，发尾离开脸 | Godot | **现行** |
| 56b | `56b-figure-hair-fall-zoom.png` | 人物局部（发帘垂到肩，像水桶） | Godot | 已放弃 |
| 57 | `57-figure-bob-front.png` | 旋转成型的 bob：发尾平齐到下巴 | Godot | **现行** |
| 57b | `57b-figure-bob-back.png` | 背面：后颈露出 | Godot | **现行** |
| 57c | `57c-figure-bob-frontback.png` | 正/背对照（露额头） | Godot | 已修正 |
| 59 | `59-figure-bangs-fixed-front.png` | 刘海并入 bob，额头被盖住 | Godot | **现行** |
| 59b | `59b-figure-bangs-fixed-back.png` | 背面（后颈露出、发尾平齐） | Godot | 中间版 |
| 60 | `60-figure-crown-smooth.png` | 去掉头顶鼓包，顶部圆顺 | Godot | **现行** |
| 60b | `60b-figure-crown-smooth-zoom.png` | 人物局部（刘海、顶部、呆毛） | Godot | 中间版 |
| 61 | `61-rig-idle.png` | 骨架完成：Idle 站姿 | Godot | **现行** |
| 61b | `61b-rig-walk.png` | 骨架完成：Walk 迈步 | Godot | **现行** |
| 61c | `61c-rig-walk-scene.png` | 场景内走动（--walk-demo） | Godot | 中间版 |
| 62 | `62-figure-cartoon-idle.png` | 卡通化：色板/三档硬光/flat shading/大头 | Godot | **现行** |
| 62b | `62b-figure-cartoon-walk.png` | 5 姿态走路 + 骨盆起伏 | Godot | **现行** |
| 62c | `62c-figure-cartoon-scene.png` | 场景内行走 | Godot | 中间版 |
| 63 | `63-rig15-idle.png` | 15 骨骨架：Idle | Godot | **现行** |
| 63b | `63b-rig15-walk.png` | 15 骨骨架：Walk | Godot | **现行** |
| 63c | `63c-rig15-walk-frame8.png` | Walk 另一相位（膝盖/肘部） | Godot | 中间版 |
| 64 | `64-moonlight-scene.png` | 全场月光：人物/石头/地面/木柴统一方向光 | Godot | **现行** |
| 64b | `64b-moonlight-figure.png` | 月光下的人物（不再有"盖子"） | Godot | 中间版 |
| 65 | `65-walk-side-strip.png` | 侧视走路四帧（肘、膝、前倾修正后） | Blender | **现行** |
| 65b | `65b-elbow-direction-test.png` | 肘部方向测试：+45 反 / -45 正 | Blender | **现行** |
| 65c | `65c-walk-elbow-fixed.png` | Godot 内修正后的走路（肘弯曲很小） | Godot | 中间版 |
| 66 | `66-walk-elbow-flexion.png` | 侧视：小臂前屈加大（-14 ~ -34°） | Blender | **现行** |
| 66b | `66b-walk-elbow-godot.png` | Godot 内同一版走路 | Godot | 中间版 |
| 67 | `67-camera-wide.png` | 视角拉远：正交尺寸 3.35 → 4.30 | Godot | **现行** |
| 67b | `67b-camera-before.png` | 拉远前的同机位（对比用） | Godot | 参考 |
| 68 | `68-walk-fixed-a.png` | 修复后：走路相位 A（通过） | Godot | **现行** |
| 68b | `68b-walk-fixed-b.png` | 修复后：走路相位 B（迈步） | Godot | 中间版 |
| 69 | `69-run-cycle-side.png` | 小跑循环 4 帧（16f / 2.625 m/s） | Blender | **现行** |
| 69b | `69b-run-godot-a.png` | 默认小跑（相位 A） | Godot | **现行** |
| 69c | `69c-run-godot-b.png` | 默认小跑（相位 B，抬膝） | Godot | 中间版 |
| 70 | `70-run-highknee-side.png` | 高抬腿 + 腾空 + 大臂带动小臂 | Blender | **现行** |
| 70b | `70b-run-highknee-a.png` | 小跑 A（单脚支撑） | Godot | **现行** |
| 70c | `70c-run-highknee-b.png` | 小跑 B（脚跟后收，像踮脚） | Godot | 已修正 |
| 71 | `71-run-knee-waist-side.png` | 膝盖抬到腰高、小腿 45° 下垂、小臂放低 | Blender | **现行** |
| 71b | `71b-run-knee-waist-a.png` | Godot：膝在身前 | Godot | **现行** |
| 71c | `71c-run-knee-waist-b.png` | Godot：抬膝到腰 | Godot | 中间版 |
| 72 | `72-ref-camera55.png` | 参考机位：俯角 55°、视高 4.10 | Godot | **现行** |
| 72b | `72b-ref-character.png` | 参考配色：红外套、白领、深色紧身裤、金长发 | Godot | **现行** |
| 72c | `72c-ref-compare.png` | 与参考截图的上下对比 | 参考 | 中间版 |
| 73 | `73-slim-body-front.png` | 收窄的锥形身体、黑超短裤、肤色腿、白袜 | Godot | **现行** |
| 73b | `73b-slim-body-zoom.png` | 人物局部 | Godot | **现行** |
| 73c | `73c-slim-body-scene.png` | 场景内（55° 俯角） | Godot | 中间版 |
| 74 | `74-clip-fix-run-a.png` | 修穿模：外套收到腰、短裤包住大腿根 | Godot | **现行** |
| 74b | `74b-clip-fix-run-b.png` | 同上，另一相位 | Godot | **现行** |
| 74c | `74c-clip-fix-side.png` | 侧视：抬腿不再穿外套 | Blender | 中间版 |
| 75 | `75-hair-follows-head-back.png` | 修复：头发随头部运动（背后视角） | Godot | **现行** |
| 75b | `75b-hair-follows-head-run.png` | 修复后的小跑（正面） | Godot | 中间版 |
| 76 | `76-run-lean-side.png` | 小跑前倾 11°/抬腿更高 | Blender | **现行** |
| 76b | `76b-run-lean-front.png` | Godot 正面：前倾 + 抬膝 | Godot | **现行** |
| 76c | `76c-run-lean-back.png` | Godot 背面（错误：身体后仰） | Godot | 已修正 |
| 77 | `77-run-lean-forward-side.png` | 修正方向：躯干真正前倾 | Blender | **现行** |
| 77b | `77b-run-lean-forward-front.png` | Godot 正面 | Godot | **现行** |
| 77c | `77c-run-lean-forward-back.png` | Godot 背面 | Godot | 中间版 |
| 78 | `78-head-smaller.png` | 头（含头发）缩小 11% | Godot | **现行** |
| 78b | `78b-head-smaller-zoom.png` | 人物局部 | Godot | 中间版 |
| 79 | `79-black-socks.png` | 袜子改黑（与鞋同色系） | Godot | **现行** |
| 79b | `79b-black-socks-zoom.png` | 脚部局部（黑袜 + 黑鞋） | Godot | 中间版 |
| 80 | `80-no-shoes-idle.png` | 去掉鞋子，黑袜直接落地 | Godot | **现行** |
| 80b | `80b-no-shoes-run.png` | 跑动时不穿鞋 | Godot | **现行** |
| 80c | `80c-no-shoes-feet.png` | 脚部局部 | Godot | **现行** |
| 45 | `45-pixel180-preview.png` | 320×180 重采样预演 A/B（左 960 / 右 320→×3 最近邻） | PIL 重采样 | 预演，非真机渲染 |
| 46 | `46-pixel180-fire-detail.png` | 同上，火焰 4× 细节对照，看 5 档掉档情况 | PIL 重采样 | 预演，非真机渲染 |

## 写总结时可用的现状口径

- 火：`flame_volume.gdshader` 体积场（7 舌 + 1 主舌 + 底部包络 + 20 粒子），**5 色阶 + 2×2 Bayer 抖动 + 暗红描边 + 不对称剪切**，28 步 raymarch；
- 火星：`fire_sparks.gdshader`，45 个 MultiMesh quad，2px 像素对齐；
- 地面：`ground.gdshader` 暖暗棕 + `exp(-d*0.62)` 火光衰减；
- 余烬：`_build_fire_glow()` 里一块贴地的加法光斑（0.46×0.30）；
- 石头：几何**缩小到 0.70–0.86、不细分、Clouds 位移 0.02–0.04 + Bevel 0.008/1 段**，12 块共 **993 面 / 1555 点**；材质**土色赛璐璐 + 逐面亮度抖动 + 程序化斑块花纹**（两套噪声量化为三档，无贴图导入），软光照版备份 `.soft.bak`；木柴仍是五档色阶；
- burn：0–1 驱动火焰高度、光晕、火星数量、火光灯能量；
- 性能：M3 / 960×540 / Compatibility，200 帧平均 **118–120 FPS**（五档+抖动后仍是 119.98）；
- `.blend` 全程未改，原始模型备份 `art/campfire-stones.blend.bak`，全量基线 `archive/2026-11-29-p0-baseline/`。

## 调试参数（截图脚本）

```bash
Godot --path <项目> -- --campfire-shot     # 第 8 帧
Godot --path <项目> -- --campfire-late     # 第 110 帧
Godot --path <项目> -- --burn=0.25         # 指定燃烧值
Godot --path <项目> -- --perf              # 200 帧平均帧率
```

| 83 | `83-view10.png` | 视野 10.0（对照参考的远视角） | Godot | **现行** |

| 84 | `84-fixed-camera-a.png` | 相机固定：火在画面中心不动 | Godot | **现行** |
| 84b | `84b-fixed-camera-b.png` | 人物走到 2.6m 边界 | Godot | **现行** |

| 85 | `85-run-stride-cycle.png` | 跑：8 相位循环，大腿带小腿迈开 | Blender | **现行** |
| 85b | `85b-run-stride-scene.png` | 场景内跑动（固定机位） | Godot | **现行** |

| 86 | `86-follow-camera-a.png` | 相机跟随：人物居中、世界固定 | Godot | **现行** |
| 86b | `86b-follow-camera-b.png` | 跑远后火堆向左移出 | Godot | **现行** |

| 87 | `87-no-pixel-mask.png` | 关闭像素遮罩后的火焰（不再像纸片） | Godot | **现行** |
| 87b | `87b-pixel-mask-compare.png` | 遮罩开/关对比 | Godot | 参考 |

| 88 | `88-deadzone-a.png` | 死区跟随：靠近火时画面不动 | Godot | **现行** |
| 88b | `88b-deadzone-b.png` | 走出 0.9m 后相机开始跟 | Godot | **现行** |

| 89 | `89-low-cam-fire-a.png` | 低机位验证：相机固定时火不动 | Godot | **现行** |
| 89b | `89b-low-cam-fire-b.png` | 同上，另一帧（质心差 0.3px） | Godot | **现行** |
| 89c | `89c-low-cam-fire-zoom.png` | 低机位火焰局部 | Godot | 参考 |

| 90 | `90-flame-box-clipped-a.png` | 火焰限定在盒内采样，贴在木堆上 | Godot | **现行** |
| 90b | `90b-flame-box-clipped-b.png` | 相机移动后仍贴在木堆上 | Godot | **现行** |
| 90c | `90c-flame-before-after.png` | 修复前后对比 | Godot | 参考 |

| 91 | `91-flame-parallel-rays-near.png` | 平行光线采样：火在画面中心时 | Godot | **现行** |
| 91b | `91b-flame-parallel-rays-far.png` | 平行光线采样：火偏到画面边缘仍贴在木堆上 | Godot | **现行** |

| 92 | `92-run-speed-matched.png` | 步幅与移速对齐（1.575 m/s，1.4× 播放） | Godot | **现行** |

| 93 | `93-run-ik-cycle.png` | 跑步改用两骨 IK：支撑脚不滑动 | Blender | **现行** |

| 94 | `94-run-ik-final.png` | Walk / Run 都走 IK 解算后的跑步循环 | Blender | **现行** |

| 95 | `95-no-collar.png` | 去掉白色领子 | Godot | **现行** |
| 95b | `95b-no-collar-zoom.png` | 人物局部 | Godot | **现行** |

| 96 | `96-run-redesign.png` | 按 RUN-CYCLE.md 重做：前倾 16°、腾空 24%、后踢折叠 | Blender | **现行** |
| 96b | `96b-run-redesign-scene.png` | 场景内 | Godot | **现行** |

| 97 | `97-run-soft-landing.png` | 落地减轻：起伏 0.07→0.05、脚跟 6°、蹬离 13° | Blender | **现行** |

| 98 | `98-run-3d-twist.png` | 3D 跑：骨盆 yaw ±12°、胸腔反扭 ±14°、三轴摆臂 | Blender | **现行** |

| 100 | `100-run-round-hips.png` | 臀部改八棱锥、肘角 58°、抬脚 0.20 | Blender | **现行** |

| 100 | `100-orbit-v2.mp4` | 雪夜版绕篝火跑圈（960×540，30fps，约12秒） | Godot --write-movie + ffmpeg | **现行** |

| 128 | `128-scene-pines.png` | 场景第一版：雪松林 + 雪堆 + 月光补光 | Godot | **现行** |
