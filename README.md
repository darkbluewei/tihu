# PelicanRide3D

macOS 原生 3D 应用：鹈鹕骑单车穿越 5 个场景 × 4 个季节，支持实时换装。
**渲染：SceneKit（Metal 后端）+ 自定义 Metal 后期着色器 + SwiftUI 界面。所有模型、贴图、天空都在代码中程序化生成，没有任何外部素材。**

## 一、在 GitHub 上编译（本机不需要安装任何东西）

1. 在 GitHub 新建一个仓库（Public / Private 都可以）。
2. 把本压缩包解压后的**全部内容**上传到仓库根目录，注意包含隐藏文件夹 `.github`
   （Finder 里按 `Cmd + Shift + .` 显示隐藏文件；或者在 GitHub 网页 “Add file → Create new file” 里手动创建
   `.github/workflows/build.yml` 并粘贴内容）。
3. 打开仓库的 **Actions** 页，会自动运行 `Build PelicanRide3D`（也可以点 “Run workflow” 手动运行）。
4. 运行成功后，在该次运行页面底部的 **Artifacts** 下载 `PelicanRide3D-macOS`，解压得到 `PelicanRide3D-macOS.zip` → 里面是 `PelicanRide3D.app`。
5. 首次打开会被 Gatekeeper 拦截（应用未签名），任选其一：
   - 在 `PelicanRide3D.app` 上右键 → 打开；
   - 或终端执行：`xattr -cr PelicanRide3D.app`，然后双击打开。

如果编译失败：下载同一次运行的 `build-log` artifact（或直接看 Actions 日志），把报错贴给我，我来改。

## 二、操作说明

| 操作 | 说明 |
|---|---|
| 鼠标/触控板拖拽 | 环绕旋转相机（拖拽会自动切到“自由观察”） |
| 滚轮 / 双指捏合 | 缩放远近 |
| 单击画面 或 空格键 | 切换“自动巡游 / 自由观察” |
| 底部控制栏 | 手动选择场景、季节；开关“自动换场景 / 自动换季”；打开“换装”面板 |
| HUD（左上角） | 当前场景、季节、镜头模式、换装状态 |

- **场景自动循环**：每 75 秒切换一个，交叉淡入淡出 3.2 秒。
- **季节自动循环**：每 50 秒切换一个，与场景循环完全独立（场景 × 季节组合）。
- **季节**改变植被颜色（春绿/夏深绿/秋橙红/冬落叶+积雪）、光色温，并叠加花瓣/萤光/落叶/飘雪粒子。

### 换装面板
分类标签：**帽子 / 衣服 / 鞋子 / 车身颜色 / 车身样式 / 配件**。点击缩略图立即在 3D 场景中替换。

- 帽子：渔夫帽、礼帽、圣诞帽；衣服：马甲、围巾、雨衣；鞋子：运动鞋、长靴、蛙鞋（每类都有“无”）。
- 车身颜色：10 种预设 + 自定义调色盘。
- 车身样式：复古款 / 公路款 / 越野款（车架、轮胎、车把、前叉几何各不相同，鹈鹕的双翅会自动重新对准车把）。
- 配件：车铃、车筐、尾灯。

## 三、代码结构

```
project.yml                     XcodeGen 工程描述（CI 里自动生成 .xcodeproj）
.github/workflows/build.yml     macos-latest 上 xcodebuild 无人值守编译
PelicanRide3D/
  App/         AppState（场景/季节/模式/换装状态）、App 入口
  UI/          ContentView（HUD + 控制栏）、CustomizationPanel、ThumbnailProvider（程序化缩略图）
  Engine/      Director（场景循环/淡入淡出/后期/主循环）、CameraRig、SceneHost（鼠标与触控板输入）
  Procedural/  MeshKit（程序化网格）、TextureKit（噪声/法线/窗户/文字贴图）、Materials（PBR + shader modifier）
  Pelican/     鹈鹕模型与挂载点、Rider（IK 蹬车、翅膀、换装应用）
  Bike/        单车三种款式与配件
  Wardrobe/    Catalog（JSON 数据驱动）、Wardrobe（帽子/衣服/鞋子网格生成）
  Worlds/      World 基类 + 5 个场景
  Seasons/     季节调色板与季节粒子
  Lighting/    程序化天空 / IBL 环境图
  FX/          粒子工厂
  Shaders/     PostFX.metal（光束/体积光、色差、调色、暗角）
```

### 新增换装款式（数据驱动）
编辑 `Wardrobe/Catalog.swift` 里的 JSON：给 `hats / clothes / shoes / bikeColors / bikeStyles` 追加一项，
设置 `shape`（选择网格生成器）、`color`、`accent`、`params`。新增全新形状时在 `Wardrobe.swift` 的对应 `switch` 加一个 case。

## 四、实现说明与已知取舍

- **渲染技术选型**：SceneKit。Apple 已将其标记为“仅维护”，新 SDK 下会有弃用警告，但不影响编译与运行；换来的是成熟的 PBR、阴影、粒子、shader modifier 与多 pass 后期接口，适合无人值守 CI。
- **无限跑道**：鹈鹕留在原点，场景分块循环滚动，首尾无缝衔接。
- **光影**：方向光级联阴影（shadow map）、程序化天空作为 IBL、SceneKit 距离雾 + 自定义 Metal 屏幕空间光束（god ray，太阳被建筑遮挡时自动关闭）、HDR 泛光。
- 唐人街/雨夜/赛博朋克的“近处灯光”为固定点光源，灯笼/霓虹的发光由自发光材质 + 泛光 + 地面光斑贴片提供。
- 雨夜路面反光为 IBL 反射 + 灯下的拉伸光带（没有屏幕空间反射）。
- 代码在无 macOS 环境下撰写，**首次在 Actions 上编译可能需要根据报错再修正一两处**。
