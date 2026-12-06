# 动作系统

## 骨骼旋转符号（最容易出错的地方）

| 骨头朝向 | 向前 | 向后 |
|---|---|---|
| 朝下（大腿/小腿/上臂/小臂） | `−rx` | `+rx` |
| 朝上（spine / chest / head） | **`+rx`** | `−rx` |

验证方法：单独把 `forearm_l` 摆 +45 / −45 各渲一张（`shots/65b-elbow-direction-test.png`）。

## 骨架

15 根：`root, hips, spine, chest, head, upperarm/forearm/thigh/shin/foot × L/R`。
关节球绑子骨；肩球绑上臂，避免摆臂时肩部撕裂。

## 步态：两骨 IK 解算，不用手摆角度

```python
# 支撑期：脚在本地空间匀速后退；摆动期：抬起前摆
if p < STANCE:  y = -S/2 + S*(p/STANCE);  z = ANKLE_Z
else:           y = S/2 - S*k;            z = ANKLE_Z + LIFT*sin(pi*k)^0.85

# 二连杆反解
cos(b) = (d² - L1² - L2²) / (2 L1 L2)
a = atan2(dy, -dz) - atan2(L2 sin b, L1 + L2 cos b)
```

脚掌再反向旋转 `-(a+b)`，支撑期鞋底保持水平。

### 参数

| | Walk | Run |
|---|---|---|
| 步幅 | 0.30 m | 0.45 m |
| 支撑相 | 62% | 38%（腾空 24%） |
| 抬脚 | 0.09 m | 0.26 m |
| 前倾 | 3° | 16°（head 反扭保持视线） |
| 移速 | 0.75 m/s | 1.575 m/s |

**速度公式**：`速度 = 步幅 × 2 / 循环时长 × 播放倍率`。改步幅必须同步改速度，否则脚滑。

## 3D 扭转（参考 `study/03-run-cycle/RUN-CYCLE-3D.md`）

- 骨盆 yaw ±12°（`hips` 的**局部 Y**，因为骨头朝上）
- 胸腔 counter-yaw ±14°（反向），spine 只给 ±3° 过渡，不能平分
- 骨盆 roll ±4°、头反扭 −5°
- 上臂三轴：前后 ±、内旋 `ry=12°`、外展 `rz=10°`
- 肘角随摆幅变化：前摆 70°、后摆 110°

## 循环与播放

- Blender Action 导入 Godot 默认 `LOOP_NONE`，必须设 `LOOP_LINEAR`。
- 切换动画时同步 `speed_scale`（Run 播 1.4×）。
- 调试开关不要每帧 `play()`，否则播放头永远停在 0。

## 落地节奏

骨盆曲线用分段 ease，不用纯正弦：

```
踏 −0.044 → 蹲 −0.052（最低）→ 蹬 −0.015 → 跳 +0.018（最高）
```

落地太重就收小前两个值、把脚跟着地角从 −12° 减到 −6°。
