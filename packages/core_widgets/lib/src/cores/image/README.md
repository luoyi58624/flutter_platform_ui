# Image

导入 `package:el_flutter/views.dart`。图片视图把图像加载与 El 的样式、事件和选择信息接在一起。

```dart
Image(
  'assets/photo.png',
  alt: '山间公路',
  width: 160,
  height: 100,
  fit: BoxFit.cover,
  placeholder: const Center(child: Text('加载中')),
  error: const Center(child: Text('图片加载失败')),
);
```

- `http://` 或 `https://` 加载网络图片，`asset://` 或 `assets/` 加载已登记的应用资源。支持本地文件系统的平台也可传 `file://` 或裸文件路径。浏览器上的用户文件可读为字节，再传给 `Image.memory(bytes)`。
- `width / height / fit / alignment` 决定显示区域和裁剪。加载前就知道尺寸时显式约束宽高，便于保持示例排版。
- `placeholder / error` 提供加载和错误内容。`onLoad` 接收 `ImageLoadInfo` 的宽高，`onError` 接收实际错误对象。
- `alt` 是图片语义和文档选区的文本来源。交互通过 `event`，禁用通过 `disabled` 独立声明，外层形状和装饰通过 `style`。

单独预览、翻页和缩放可组合 [Preview](../../../../../base_ui/lib/src/data/preview/README.md)。
