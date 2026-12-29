# #19143 潮汐渡口：车客渡轮登船检票台（Flutter 跨端适配题）

一款只按手机竖屏开发的检票 App，要适配折叠屏、横屏平板和 Web。难点在于换布局时保住草稿、离线队列不重复提交、避开铰链和容纳大字号，这几项互相牵连。

## 环境

- Windows 11
- Flutter 3.50.4（Dart 3.14.4）。下文命令假定 `flutter` 与 `dart` 在 `PATH` 上；否则用 SDK 的 `bin` 目录全路径。
- 只用 Flutter SDK 与 `flutter_test`，不声明任何外部 pub 包。`--offline` 需要本机 pub 缓存里已有 Flutter SDK 的传递依赖（装好 SDK 并联网执行过一次 `flutter pub get` 即可）。

## 目录

| 路径 | 内容 |
|---|---|
| `task/README.md` | 题面：现场反馈与公开契约 |
| `workspace/` | 初始工程（交给解题者） |
| `solution/` | 参考解：根部 `ChangeNotifier` + 自绘分栏 |
| `alt_solution/` | 备选解：`GlobalKey` 迁移子树 + `DisplayFeatureSubScreen` |
| `verifier/` | 黑盒验收、变异负例、覆盖矩阵 |
| `evidence/` | 命令日志与 JSON 报告 |

解题者只应拿到 `task/` 与 `workspace/`。验收时另需 `verifier/`。

## 命令与期望退出码

所有命令从仓库根目录开始。

```powershell
# 依赖（三个工程各执行一次）
cd workspace;    flutter pub get --offline; cd ..
cd solution;     flutter pub get --offline; cd ..
cd alt_solution; flutter pub get --offline; cd ..

dart run verifier/check_layout.dart                                        # 0

cd solution;     flutter analyze --fatal-infos; cd ..                      # 0
cd alt_solution; flutter analyze --fatal-infos; cd ..                      # 0
cd solution;     flutter build web --release; cd ..                        # 0
cd workspace;    flutter test; cd ..                                       # 0
cd solution;     flutter test; cd ..                                       # 0

dart run verifier/run.dart --app workspace --repeat 3 --report evidence/workspace_report.json   # 1
dart run verifier/run.dart --app solution --report evidence/solution_report.json                # 0
dart run verifier/run.dart --app alt_solution --report evidence/alt_solution_report.json        # 0
dart run verifier/mutants.dart --report evidence/mutants_report.json                            # 0
```

`run.dart` 退出码：0 通过，1 行为不符，2 复制、依赖解析、编译或运行失败，以及多次运行结果不一致。`--app` 也接受任意工程路径。

## 本地运行

```powershell
cd solution
dart run tool/mock_harbor.dart --port 8787     # 终端 1
flutter run -d chrome                          # 终端 2
```

服务地址可用 `--dart-define=HARBOR_URL=http://127.0.0.1:<端口>` 指定。

## 说明

- Flutter 3.50 将 `package:flutter/material.dart` 标记为弃用，建议改用外部包 `material_ui`。本题不引入外部包，因此在 `lib/ui/material.dart` 一处忽略该提示并转出。
- 仓内只带 `web/` 平台目录。要在 Android 或 iOS 设备上运行，先在工程目录执行 `flutter create --platforms=android,ios .`。
- Web 端数据存 `localStorage`；其他平台写入系统临时目录下的文件，足够演示重启恢复，不适合生产。

## 来源与许可

见 `PROVENANCE.md` 与 `LICENSE`（MIT）。
