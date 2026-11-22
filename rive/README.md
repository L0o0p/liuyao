# 六爻方孔金币吉祥物

本目录保存可编辑的 Rive RML 源文件、构建产物、离线测试页和结构验证截图。视觉参考是用户提供的方孔金币 PNG；角色没有把 PNG 作为唯一动画对象。

## 结构审计与修复

修复前，Artboard 中的身体、眼睛、高光和嘴部是互相平行的 Shape；旧的 celebrate 只给身体 Shape 写了位移和缩放关键帧，因此五官和纹路没有继承身体运动。四肢虽然有 Bone 节点，但手臂是刚性矩形 Shape，没有 PointsPath、Skin、Tendon 或 Weight，骨骼只能整体旋转，不能让手臂在肘部连续弯曲。旧结构也没有共享的 BodyRoot，容易出现多个对象各自承担整体位移而产生不同步或重复 Transform。

当前 `scene.rml` 的实际层级为：

```text
Artboard LiuyaoMascot
└─ CharacterRoot (0:100)
   └─ BodyRoot (0:101)
      ├─ BodyHighlights (0:120)
      ├─ Face (0:130)
      │  ├─ LeftEye (0:25) + LeftEyeLobe
      │  ├─ RightEye (0:26) + RightEyeLobe
      │  ├─ MouthFrame (0:33) — dark rim
      │  └─ MouthInner (0:34) — transparent placeholder for existing keys
      ├─ BodyShape (0:90) — gold compound path + even-odd square hole
      ├─ Coin Rim Highlight (0:92)
      ├─ Left Arm Rig (0:110)
      │  └─ RootBone 0:40 → Bone 0:41 → Left Hand
      │     └─ Arm Left Skin Path (CubicDetachedVertex + CubicWeight + Skin)
      ├─ Right Arm Rig (0:111)
      │  └─ RootBone 0:42 → Bone 0:43 → Right Hand
      │     └─ Arm Right Skin Path (CubicDetachedVertex + CubicWeight + Skin)
      ├─ Left Upper Leg Bone (0:44) → 0:45 → curved leg/foot
      └─ Right Upper Leg Bone (0:46) → 0:47 → curved leg/foot
```

`CharacterRoot` 只负责场景位置，`BodyRoot` 负责金币整体的缩放、旋转和 squash/stretch；Face、高光、四肢都在 BodyRoot 下，因此身体运动时内部组件通过父子层级同步，不再为每个五官复制整体位置关键帧。动画时间轴只在 CharacterRoot、BodyRoot、骨骼和 Face 的局部属性上写入关键帧，没有 `parentId` 形式的额外父级引用，也没有重复给每个子 Shape 应用整体位移。

手臂现在是实际受骨骼影响的可变形 PointsPath：轮廓使用 `CubicDetachedVertex` 连成连续曲线，肩部、上臂、肘部和前臂使用独立顶点，肘部和 Bézier 手柄使用 `CubicWeight` 做两根骨骼的混合，手掌挂在前臂 Bone 上。左臂默认向下垂，右臂默认向上抬起；这两个根节点不是对称 T-Pose。肩部根节点放在金币轮廓后方，身体覆盖连接处；Draw Order 只负责遮挡，曲线和弯曲由实际路径与 Skin 权重完成。

## 静态造型重建

本阶段暂停动作开发，先把默认姿态重新对齐参考图：左手向下形成柔和曲线，右手向上形成连续弧形，双脚保持稳定站立。腿部改为圆润的自定义曲线路径和独立脚掌，脚掌不再由倾斜矩形组成。

金币中央现在是 BodyShape 内的复合路径：外层椭圆和方孔共同使用 `evenOdd` 填充，方孔中心是真正的透明区域；MouthFrame 只保留深棕色圆角边框，因此测试页换背景时能够看到背景穿过方孔。金币使用更明显的径向金色层次和一条细的外圈高光。

当前静态预览：`liuyao_mascot_cli/previews/arms_refine_02.png`。这张截图用于确认造型，动画关键帧暂时没有继续扩展。

## 动画与状态机

- `idle`：2.8 秒循环，CharacterRoot 轻微上下浮动，BodyRoot 做小幅呼吸，左右眼使用同一组眨眼关键帧。
- `wave`：右上臂和前臂 Bone 交替摆动两次，结束回到默认骨骼姿态。
- `celebrate`：CharacterRoot 蓄力、跳跃和落地；BodyRoot 做 squash/stretch，四肢做次级骨骼动作。
- `surprised`：CharacterRoot 后仰，BodyRoot、双眼和嘴部同步变化，再恢复默认姿态。

State Machine 名称为 `Mascot State Machine`，输入为 `wave`、`celebrate`、`surprised`、`idle`。三个动作状态均使用 exit time 和混合过渡返回 idle，原有交互输入保持不变。

## 结构测试与验证

源文件中保留两个独立验证时间轴：`arm_rig_test` 用于观察两段手臂 Bone 的弯曲，`body_rig_test` 只驱动 CharacterRoot 和 BodyRoot，用于确认 Face、高光、四肢是否继承整体运动。

最近一次 CLI 验证：`6 LinearAnimation`、`11 PointsPath`、`2 Skin`、`27 CubicDetachedVertex`、`19 CubicWeight`、`46 CubicMirroredVertex`、`8 StraightVertex`、`4 RootBone`、`4 Bone`、`4 StateMachineTrigger`，`rive --verify` 结果为 `0 errors, 0 warnings`。

验证截图位于 `liuyao_mascot_cli/previews/`：

- `arms_refine_02.png`：当前只重绘手臂和手掌后的静态验收图。
- `rig_idle_final2.png`：上一轮 Rig 修复版，仅作历史对照。
- `arm_rig_test_final_mid.png`：手臂弯曲测试中间帧。
- `body_rig_test_final_mid.png`：整体弹跳测试中间帧，五官和纹路保持相对位置。
- `rig_celebrate_final_mid.png` / `rig_celebrate_final_end.png`：庆祝中间帧与结束帧。
- `rig_surprised_final_mid.png` / `rig_surprised_final_end.png`：惊讶中间帧与结束帧。

## 构建与测试

```sh
rive doctor
rive rive/liuyao_mascot_cli --verify
rive inspect rive/liuyao_mascot_cli --summary
rive rive/liuyao_mascot_cli --publish
```

可运行文件：[liuyao_mascot_cli.riv](/Users/loopshen/code-playground/liuyao/rive/liuyao_mascot_cli/build/liuyao_mascot_cli.riv)。当前项目没有 `push.fileId`，所以 CLI 发布的 `.riv` 带水印；源文件仍可编辑。

可直接打开交互测试页：[liuyao_mascot_test.html](/Users/loopshen/code-playground/liuyao/rive/liuyao_mascot_test.html)。页面内嵌当前 `.riv`、本地 Rive Web runtime 和 WASM，不依赖 `unpkg.com`；四个按钮触发对应 State Machine 输入，动作结束后自动回到 idle。

Rive CLI 可以完成本次层级、骨骼、Skin、Weight、关键帧和 State Machine 的结构修复，因此这一阶段没有使用编辑器补操作。当前手臂采用带骨骼权重的 Bézier PointsPath；如果后续需要更密的轮廓采样，可以在保留同一骨骼和权重关系的前提下继续增加路径顶点。
