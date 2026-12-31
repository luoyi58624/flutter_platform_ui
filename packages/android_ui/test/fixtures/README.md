# M3 波纹参考帧

[`aosp_ripple.png`](aosp_ripple.png) 是 Android 硬件 Canvas 的输出，不是 Flutter 截图。为了固定每一帧的时钟，使用 Android SDK 36.1 的 [RippleShader.java](https://github.com/aosp-mirror/platform_frameworks_base/blob/main/graphics/java/android/graphics/drawable/RippleShader.java) 单独绘制。测试宿主是 API 33 模拟器，只调整 Java 包名、移除内部颜色注解，不使用老系统自带的 `RippleDrawable`。

每格 220 × 68 **物理像素**。原点 (110, 34)，颗粒色 `0x8dffffff`，无额外蒙版。颜色按 ARGB 给出：

| 列 | 底色 | 波纹色 | 触点 | 半径 |
| --- | --- | --- | --- | --- |
| 左 | `0xff252038` | `0x1aeadfff` | (32, 46) | 半对角线向下取整 |
| 右 | `0xffeadeff` | `0x336750a4` | (110, 34) | 32 |

1. 自上而下分别取按下后 20、55、80、100、125、150、200、300、450、550、690、825 ms。模拟立即松手。
2. 按 [RippleAnimationSession](https://github.com/aosp-mirror/platform_frameworks_base/blob/main/graphics/java/android/graphics/drawable/RippleAnimationSession.java) 计算进度：前 450 ms 为 Android `PathInterpolator(.4f, 0, .2f, 1)` 输出的一半，后 375 ms 从 0.5 线性到 1。噪声相位固定为 `2048f + t * 32f / 7000f`。
3. 每格裁到矩形边界，画底色后用带抗锯齿的 `Paint` 和该 shader 在原点画圆。用 `PixelCopy` 读取 440 × 816 区域，直接保存 PNG。

[回归测试](../ripple_test.dart) 在 1×、2× 像素密度下对照相同的物理尺寸。不同后端在圆边和颗粒格点处的舍入不完全一致，因此逐帧限制 RGB 平均绝对误差，不要求文件字节完全相同。
