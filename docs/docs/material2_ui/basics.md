# Material 2 · 按钮、卡片与列表

## 按钮和按钮组

先选「3 份」，点「加入清单」，再按撤销图标减掉一份。清单剩 2 份时点「清空」，两个减少数量的操作会变成禁用状态。

<flutter-preview name="m2Buttons" expanded>

<<< @/../lib/examples/material2_ui/buttons.dart

</flutter-preview>

`M2ButtonGroup<int>.single` 保存的是本次要加入的份数，不是总数。每个选项用 `value` 标识，`onChanged` 只更新选项；修改清单的逻辑留在 `M2Button.onTap` 里。给 `M2IconButton` 填写 `tooltip`，让没有文字的操作也能说清用途。

| 场景 | 设置 |
| --- | --- |
| 强调主要操作 | `type: .primary` |
| 降低次要操作的视觉权重 | `variant: .outline` 或 `.text` |
| 当前无法执行 | `disabled: true` |
| 等待异步结果，避免重复提交 | `loading: true`，保留原来的 `child` |

## 整行开关和行尾开关

点击「消息提醒」标题，再试试「提示音」右侧的开关。关闭总开关后，提示音不可操作；重新打开后，之前的偏好还在。

<flutter-preview name="m2Settings">

<<< @/../lib/examples/material2_ui/settings.dart

</flutter-preview>

`M2Card` 提供卡片表面，`M2Divider` 隔开总开关和明细，`M2ListGroup` 统一列表行的间距。整行表示同一个开关时用 `M2Switch.tile`，不要再包一层点击事件。如果只有行尾可切换，就把 `M2Switch` 放到 `M2ListTile.trailing`；时间、数量等短文本也可以直接传给 `trailing`。
