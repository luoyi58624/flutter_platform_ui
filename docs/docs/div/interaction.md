# 点击与状态

## 点击签到

点 Check in。把计数器本身传给 `child`，只更新数字。

<flutter-preview name="divLive" expanded>

::: code-group

```dart [Usage]
HookBuilder(
  builder: (_) {
    final count = useValueNotifier(0);
    return Div(
      event: .new(onTap: (_) => count.value++),
      child: count,
    );
  },
)
```

<<< @/../lib/examples/div/live.dart [Full example]

:::

</flutter-preview>

## 按压与选中 {#选中和按压}

按住 + Follow 看透明度变化，松开切换选中状态。再点一次取消。

<flutter-preview name="divChoice">

::: code-group

```dart [Usage]
HookBuilder(
  builder: (_) {
    final following = useState(false);
    return Div(
      selected: following.value,
      style: const .new(
        onTap: .new(opacity: 0.7),
        onSelected: .new(
          bgColor: .new(0xff087568),
          color: .new(0xffffffff),
        ),
      ),
      event: .new(onTap: (_) => following.value = !following.value),
      child: following.value ? 'Following' : '+ Follow',
    );
  },
)
```

<<< @/../lib/examples/div/choice.dart [Full example]

:::

</flutter-preview>

## 禁用按钮

先加两件商品，再选 Off。禁用期间点击无效，恢复后保留原数量。

<flutter-preview name="divDisabled">

::: code-group

```dart [Usage]
HookBuilder(
  builder: (_) {
    final count = useState(0);
    return Div(
      disabled: soldOut,
      style: const .new(
        onDisabled: .new(
          bgColor: .new(0xffe1e5ea),
          color: .new(0xff637083),
        ),
      ),
      event: .new(onTap: (_) => count.value++),
      child: 'Add to bag  ·  ${count.value}',
    );
  },
)
```

<<< @/../lib/examples/div/disabled.dart [Full example]

<<< @/../lib/examples/picker.dart [Picker]

:::

</flutter-preview>

## 让装饰层穿透点击

按钮保持可用，只让遮罩忽略指针。

```dart
Stack(
  children: [
    button,
    const Positioned.fill(
      child: IgnorePointer(
        child: Div(style: .new(bgColor: .new(0x22000000))),
      ),
    ),
  ],
)
```

[列表里的按压反馈](../event/input#press) · [键盘操作](../event/input#keyboard) · [读屏提示](./usage#semantics)
