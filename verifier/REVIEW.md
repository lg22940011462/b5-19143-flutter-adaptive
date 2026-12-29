# 覆盖矩阵与复现记录

## 验收方式

`run.dart` 把目标工程复制到临时目录，去掉它自带的 `test/`，注入 `verifier/suite/`，再执行 `flutter pub get --offline` 与 `flutter test`。用例只使用 `task/README.md` 的公开契约。界面用例以内存传输层代替网络；`sync_test.dart` 用纯 `test()` 直连本地 `dart:io` 服务。

失败信息包含视口、操作序列、期望、实际与账本。

## 覆盖矩阵

“初始工程”列为 `workspace/` 的结果。

| 要求 | 用例 | 初始工程 | 变异 |
|---|---|---|---|
| 手机竖屏主流程 | `phone-flow` | 通过 | |
| 缺陷 1：换布局丢草稿与选中班次 | `draft-rotation`、`fold-keeps-detail`、`breakpoints` | 失败 | |
| 缺陷 2：旋转或重启后重复登记 | `rotation-inflight`、`offline-viewports`、`restart-recovery` | 失败 | |
| 超时（已记录、无响应）与 503 | `http-lost-response`、`http-503-order` | 前者失败，后者通过 | |
| 并发补传 | `http-concurrent-drain` | 失败 | |
| 缺陷 3：铰链压住操作区 | `hinge-vertical`、`hinge-horizontal`、`hinge-relocated` | 失败 | M5 |
| 缺陷 4：固定行高与大字号 | `text-scale-rows` | 失败 | M2 |
| 缺陷 5：键盘遮挡 | `scale-keyboard` | 失败 | |
| 三栏、实时预估、48×48 | `wide-three-pane` | 失败 | M1 |
| 断点 599/600、839/840 | `breakpoints` | 失败 | |
| 表外尺寸 412×915、720×1000、1024×600、1600×700 | `unlisted-viewports` | 失败 | |
| 车长 48+5+52=105；+5+310=420 放行，311 拦截 | `loading-length`（360、1280、884 铰链） | 通过 | |
| 限高 21/22、42/43 | `loading-height` | 通过 | |
| 左右重差 8000/8001 | `loading-weight` | 通过 | |
| 2000 条历史按需构建 | `lazy-history` | 通过 | |
| v2→v3、幂等、队列保留 | `migration` | 失败 | M4 |
| 同车两个班次各记一条 | `same-plate-two-sailings` | 通过 | M3 |
| Tab 顺序与回车提交 | `web-tab-enter` | 失败 | |
| `/sailing/:id` | `route-deeplink` | 宽屏失败 | |
| 系统返回恢复列表位置 | `back-scroll` | 通过 | |
| 交付物、许可证、来源、仓内卫生 | `check_layout.dart` | 不适用 | |

装载规则类用例在初始工程上通过，是因为规则本身正确；它们防止适配过程中在某个布局分支里另写一份判断。

## 变异负例

每个补丁单独应用到 `solution/` 的临时副本。`mutants.dart` 先用 `flutter analyze` 确认可编译，再要求 verifier 退出 1 且目标用例在失败清单中。

| 变异 | 改动 | 目标用例 |
|---|---|---|
| M1 | 锁定竖屏，始终单栏 | `wide-three-pane` |
| M2 | 固定 56 行高，用 `FittedBox` 缩小内容 | `text-scale-rows` |
| M3 | 幂等键由车牌推导 | `same-plate-two-sailings` |
| M4 | 迁移时丢弃待传队列 | `migration` |
| M5 | 铰链中心写死在 x=442 | `hinge-relocated` |

一个变异可能同时触发其他用例，完整清单见 `evidence/mutants_report.json`。

## 边界

- 检查在 `flutter test` 环境中进行。`run.dart` 拒绝 `lib/` 引用 `FLUTTER_TEST`、`flutter_test` 或 `verifier_suite`，但静态扫描挡不住所有识别测试环境的写法。
- 字体为测试字体，文字尺寸与真机有差异。
- 铰链、键盘和字号由 `tester.view` 模拟，没有在实体折叠屏上测量。
- 原生平台的文件存储与 `HttpClient` 传输不在黑盒用例内。

## 复现记录

环境：Windows 11，Flutter 3.50.4，Dart 3.14.4。命令见根目录 `README.md`，完整输出在 `evidence/`，逐条退出码见 `evidence/summary.txt`。

| 命令 | 结果 |
|---|---|
| 三个工程 `flutter pub get` 与 `--offline` | 0 |
| `check_layout.dart` | 0 |
| `solution/`、`alt_solution/` 的 `flutter analyze --fatal-infos` | 0 |
| `solution/` 的 `flutter build web --release` | 0 |
| 三个工程的 `flutter test` | 0 |
| `run.dart --app workspace --repeat 3` | 1；三次均为同一份 18 项失败、8 项通过 |
| `run.dart --app solution`、`--app alt_solution` | 0；26 项全部通过 |
| `mutants.dart` | 0；5 个变异均可编译且命中目标用例 |

另行抽查过失败路径：删去 `LICENSE` 或写入本机主目录路径时 `check_layout.dart` 退出 1；应用路径不存在或编译失败时 `run.dart` 退出 2。

Web 存储与 `fetch` 封装另以 `dart compile js` 编译后在无头 Chrome 中实测通过：写入 `localStorage`、v2 升级与跨域补传至模拟服务均正常，同时 `flutter build web --release` 构建通过。
