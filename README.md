# 提篮桥

[![Android](https://github.com/fuukangun/tilanqiao/actions/workflows/android.yml/badge.svg)](https://github.com/fuukangun/tilanqiao/actions/workflows/android.yml)
[![Release](https://img.shields.io/github/v/release/fuukangun/tilanqiao)](https://github.com/fuukangun/tilanqiao/releases/latest)

> 别做假账骗自己。

一个**纯本地、不联网**的安卓记账 App。用 Flutter 写，数据只存在你自己的手机上。

名字来自上海提篮桥——「会计的尽头是提篮桥」的那个提篮桥。图标是一扇铁窗，窗棂恰好构成一个 `¥`。

<img src="docs/app-icon-1024.png" width="120" alt="提篮桥图标">

## 下载

到 [Releases](https://github.com/fuukangun/tilanqiao/releases/latest) 下最新的 `tilanqiao-*.apk`，传到手机安装（需允许「安装未知来源应用」）。

本地脚本产出的名字带时间戳（`tilanqiao-1.6.0-20261204-204335.apk`），CI 打 tag 时产出 `tilanqiao-v1.6.0.apk`，两者内容一样。

Android 7.0（API 24）及以上，约 58 MB，**debug 签名**，仅供个人自用安装。

不想下 APK 的话，这个仓库可以自己构建——见下面的快速开始，或者直接看 [Actions](https://github.com/fuukangun/tilanqiao/actions/workflows/android.yml) 里每次提交产出的构建产物。

## 特点

- **不联网**。App 不申请网络权限，没有账号、没有同步、没有统计上报。账目存在本机 App 私有目录的 SQLite 里。
- **备份可控**。导出成一份 JSON（含 SHA-256 校验），用系统文件选择器存到你想放的地方；导入时先校验格式与 checksum，再按 ID 合并预览，确认后才落库。
- **不替你改数据**。删除是软删除（保留墓碑记录），撤销浮层有 5 秒反悔时间，导入遇到冲突以 `updatedAt` 较新的一方为准。
- **预算只负责生成，不负责改写**。默认每月预算在你打开 App 时给「还没有任何记录」的月份生成一条快照；已生成的月份是历史，改默认不会回头改它。清除本月会留下「明确不设」标记，不会被默认值再次填上。
- **桌面上有一只猫替你盯着预算**。小组件把「已用比例」映射成猫的体型，越吃越圆，超过 100% 就翻肚皮。金额可以单独关掉（变成 `¥•••`），但体型、百分比与体重始终在——藏起来的是数字，不是警告。

## 功能

| | |
| --- | --- |
| 首页 | 本月结余、本月预算卡（未设置 / 已关闭 / 正常 / 接近上限 / 超支）、收支小指标、最近 5 条流水、空状态引导 |
| 记一笔 | 收支切换、自建数字键盘、4 列分类网格（超两行可上下滑动）、20 枚图标可选、备注（限 12 字）、日期时间滚轮 |
| 明细 | 按月份分组（含月合计）、类型/分类/日期三枚筛选 Chip、关键词搜索、左滑编辑与删除 |
| 筛选面板 | 类型单选、分类多选（随类型联动）、日期范围、关键词，250ms 防抖实时结果数 |
| 报表 | 月份切换、收支结余三宫格、`yyyy-MM` 分类支出 Top5、近 12 个月消费趋势（可点选看浮层）、预算 vs 实际叠加柱 |
| 桌面小组件 | 2×2 与 4×2 两套布局、5 档体型阶梯 + 撑爆、点击进 App、金额显示开关、设置页添加入口与引导 |
| 设置 | 分类管理（拖动排序）、默认每月预算、桌面小组件（添加 / 预览 / 显示金额）、导出/导入备份、清空全部数据、主题模式、关于与隐私 |
| 全局 | 撤销浮层、删除确认、导入导出、分类增删改、提示避让底部导航 |

## 快速开始

需要 Flutter 3.50+ / Dart 3.14+。

```bash
git clone https://github.com/fuukangun/tilanqiao.git
cd tilanqiao
flutter pub get
flutter test
./scripts/build_apk.sh
```

`scripts/build_apk.sh` 会做完这些事：设好隔离工具链的环境变量 → 从 `pubspec.yaml` 读版本号 → `flutter build apk --release` → 把产物按 `tilanqiao-<版本号>-<时间戳>.apk` 复制到 `dist/`。原始文件仍留在 `build/app/outputs/flutter-apk/app-release.apk`。

也可以直接跑 `flutter build apk --release`，产物就是 `build/app/outputs/flutter-apk/app-release.apk`（约 56 MB）。

也可以在 GitHub 上构建：`.github/workflows/android.yml` 会在每次推 `main` 或提 PR 时跑 `analyze` + `test` + `build`，产物作为 artifact 保留 14 天；**打 `v*` 标签时会自动把 APK 挂到对应的 Release 上**，不用本地出包。

<details>
<summary>本机为什么用隔离工具链</summary>

这台机器的系统默认 Java 是 JDK 8（Zulu），而 Android Gradle Plugin 需要 JDK 17。为了不动系统环境，编译依赖全部隔离在 `~/.tilanqiao-build-tools/`：

```bash
export JAVA_HOME="$HOME/.tilanqiao-build-tools/jdk17/Contents/Home"
export ANDROID_HOME="$HOME/.tilanqiao-build-tools/android-sdk"
export PATH="$JAVA_HOME/bin:$PATH"
```

装好了 JDK 17 和 Android SDK 的话，直接用系统的 `flutter` 即可，不需要这一段。
</details>

## 项目结构

```
lib/
├── core/       常量、金额与时间格式化、预算纯函数、小组件阶段与文案、结果类型
├── data/       SQLite（含预算表与 v1→v2 迁移）、模型、备份编解码、合并引擎、文件服务、仓储、
│               小组件快照与 MethodChannel 桥
├── state/      Riverpod providers（含报表聚合、12 个月窗口、小组件同步）
├── theme/      设计变量（颜色/圆角/文本）与亮暗主题
├── router/     go_router：常驻页 ShellRoute + 二级页 push
├── ui/
│   ├── pages/      首页、记一笔、明细、详情、报表、设置、分类、导入导出、关于、
│   │               小组件预览与添加引导
│   ├── sheets/     筛选、月份、日期时间、预算（本月 / 默认双模式）
│   ├── dialogs/    确认弹窗、分类编辑
│   └── widgets/    底部导航、分类方块、流水行、左滑操作、撤销浮层、预算卡、虚线框、统一提示、
│                   小组件卡片复刻、分类图标（含两枚自绘）
├── app.dart    MaterialApp 配置
└── main.dart   入口与数据库初始化（含当月预算物化）
android/app/src/main/kotlin/.../widget/   小组件原生层：Provider、渲染、快照解析、跨月闹钟、Channel
android/app/src/main/res/{layout,xml,drawable*}   两套 RemoteViews 布局、预览布局与图、语义色
assets/pet/     猫图（App 内预览用，与 res/drawable-nodpi 同一批，必须同步替换）
scripts/        构建脚本（build_apk.sh：隔离工具链 + 版本号命名）
test/           单元测试 + 组件测试（152 项）
docs/           PRD、技术方案、视觉稿、图标与素材存档
```

## 技术选型

`flutter_riverpod` 状态管理 · `go_router` 路由 · `sqflite` 本地库 · `fl_chart` 图表 · `file_picker` + `share_plus` 导入导出 · `intl` 中文本地化。

没有代码生成，没有 DI 框架，没有后端。

## 几个踩过的坑

**1. `AsyncValue.value` 在出错时会重新抛出**

Riverpod 2.6 的 `AsyncValue.value` 遇到 `AsyncError` 会把错误抛出去（`riverpod-2.6.1/lib/src/common.dart:493`）。所以 `asyncValue.value ?? []` 这种写法在 `build` 里会直接炸——release 模式下 ErrorWidget 是一块**纯灰屏**，看不出任何线索。全部改成 `asData?.value`。

**2. 数据库列名是 snake_case，模型 JSON 是 camelCase**

写库时列名是 `amount_cents` / `category_id`，而备份 JSON 是 `amountCents` / `categoryId`。查询结果直接用 `fromJson` 解析会在 `(null as num)` 上抛 `TypeError`，表现是「记一笔之后所有页面变灰」。现在模型有两套构造：`fromJson` 给备份用，`fromRow` 给 SQLite 用，两种键名都兼容。

**3. `ShellRoute` 里的弹层会被底部导航裁掉**

go_router 的 `ShellRoute` 会为每个分支创建嵌套 Navigator。`showModalBottomSheet` 默认 `useRootNavigator: false`，弹层就被塞进 Shell 的 body 里，被底部导航盖住并裁剪——表现为「弹层没有确定按钮」「键盘把 tab 顶起来」。所有弹层一律 `useRootNavigator: true`。

**4. 自适应图标只显示中间的 72**

Android 自适应图标是 108×108，但启动器只显示中间 72×72，外圈 18 是出血；遮罩画在 72 上，圆形遮罩半径是 **36 而不是 54**。直接把设计铺满 108 会放大 1.5 倍，圆形遮罩下四角必被裁。正确做法是 `viewportWidth=72` + `<group translateX/Y=18>`。

**5. `ChangeNotifierProvider` 直接交单例，容器销毁时会顺手 dispose 掉**

`AppDatabase.changes` 是个全局单例。最初写成 `ChangeNotifierProvider((ref) => AppDatabase.instance.changes)`，第一个 `ProviderScope` 卸载时单例被 dispose，第二个 widget 测试再读就抛 `A ChangeNotifier was used after being disposed`。现在中间加了一层 `DbChangeRelay` 转发通知，单例的生命周期交回数据库自己管。

**6. fl_chart 的 `SideTitles` 不显式给 `interval`，标签会被悄悄抽稀**

12 个月的柱图 X 轴，只写了 `getTitlesWidget` 没写 `interval`，fl_chart 按自己的步长挑着画，结果 12 个月只标出零星几个月。设成 `interval: 1` 才会逐月出标签。

**7. 桌面小组件里，字段「改个名」和「改语义」是两件事**

小组件的快照是 App 推给原生的一坨 JSON，原生按 schema 版本决定认不认。把「隐私模式驱动的金额隐藏」改成「独立开关驱动的金额隐藏」时，字段从 `privacyHidden` 改名 `amountHidden`，语义也变了。只改名不升 `widgetSchemaVersion` 的话，原生会把旧快照里的「用户要隐藏」读成「用户要显示」，升级后第一批用户会突然看到金额。改名 + 升版本缺一不可。

**8. 推快照时读内存 StateProvider，冷启动会推错值**

`WidgetSync` 原本监听金额开关的 `StateProvider` 再推快照。问题在冷启动：`bootstrap` 还没把库里的值读进内存，Provider 停在默认值 `true`（显示），于是「隐藏」被推成「显示」。改成直接读库 `repository.widgetShowAmount()` 才稳。这类 bug 只在重启后首次渲染出现，热重载永远复现不了。

**9. 小组件的预览图，只配 `previewLayout` 是不够的**

「添加至桌面」的系统确认弹窗里显示成应用图标，有两个叠加的原因：一是 `previewLayout` 是 Android 12 才有的属性，低版本读不到、又没有 `previewImage` 兜底，系统只能画 App 图标；二是 `previewLayout` 如果指向**运行时布局**，猫图没有 `android:src`、文案没有 `android:text`，系统静态渲染出来的是一张空卡。所以要么给一份静态预览布局，要么给一张静态 PNG，最好两样都给。

**10. `flutter test` 里图标和中文都是豆腐块**

测试环境默认字体是 Ahem，MaterialIcons 不加载就全是方块，中文也是方块——所以 golden 图默认什么都看不出来。要 `FontLoader('MaterialIcons')` 加载 `MaterialIcons-Regular.otf`，中文还得另加载一个含 CJK 的真字体（如 `Arial Unicode.ttf`），再用 `DefaultTextStyle` 套上去。另外 Ahem 下每个字符都是方块，长标签会把 `Row` 撑爆，得先 `setSurfaceSize` 拉宽画布。

## 图标

铁窗，窗棂恰好构成 `¥`：中竖杆贯穿上下，两道横杠充当窗棂，顶部 V 是 ¥ 的撇捺。远看是钱，近看是窗。

- 底色品牌蓝 `#3B6EF6`；窗框用 `#80FFFFFF`（50% 白）往后退，窗棂和 ¥ 用纯白，让「钱」先跳出来。
- `mipmap-anydpi-v26/` 是自适应图标（纯色背景 + 矢量前景）；`mipmap-anydpi-v33/` 追加 `<monochrome>`，支持 Android 13 主题化图标。
- monochrome 层单独一份、窗框改实心白——系统只取单色层的 alpha 再染色，保留半透明会让窗框被染到看不见。
- 图形在 0.186~0.814 之间，换算到 108 坐标系后四角距中心 31.7 < 安全半径 33，方形 / squircle / 圆形遮罩都不裁角。

设计存档见 `docs/app-icon-1024.png`，遮罩与尺寸预览见 `docs/app-icon-preview.png`。

## 数据格式

备份是一个 `tilanqiao-backup` v1 JSON：

```json
{
  "format": "tilanqiao-backup",
  "schemaVersion": 1,
  "appVersion": "1.6.0",
  "exportedAt": "2026-12-03T21:30:00.000+08:00",
  "checksum": "sha256:...",
  "data": {
    "categories": [],
    "transactions": [],
    "settings": {
      "theme": "system",
      "defaultBudgetCents": 300000,
      "budgets": { "2026-12": 300000 },
      "clearedBudgetMonths": ["2026-11"]
    }
  }
}
```

checksum 对 `data` 做键递归排序后压缩成 JSON 再算 SHA-256，所以同样的数据在任何机器上算出来都一样。导入时如果 `schemaVersion` 比当前程序新，直接拒绝——避免把不认识的字段读坏。

`settings` 里的预算字段是 v1.5 追加的，老备份没有这一段：导入时整段跳过，不会把已有预算清空。`clearedBudgetMonths` 表示「明确不设」的月份，导入后这些月份不会再被默认预算自动填上。

## 已知限制

- 报表固定为「选中月快照 + 近 12 个月窗口」两段：环比、指标切换、分类占比环形图、自定义区间（近 3 / 24 个月）与图表导出都未实现。
- 预算只有支出维度，没有分类预算、周预算、年度预算，也不做超支硬拦截。
- 只做了安卓，没有 iOS 工程。
- 没有接入 golden 测试做回归（只在改图标 / 改小组件时临时出图人工目检，看完即删），也没有多机型兼容测试。
- `flutter analyze` 有 85 条 info 级提示（主要是 Flutter 3.50 对 `package:flutter/material.dart` 的弃用提示），0 error / 0 warning。
- 桌面小组件**未做真机验证**：各家 Launcher 的 2×2 实际尺寸、圆角裁切、深色跟随差异较大，代码按 110–176dp 的自适应写法处理，但没有覆盖测试。

## License

[MIT](LICENSE)
