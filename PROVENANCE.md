# 来源与授权

100% 原创构造（由 AI Agent 编写），数据全部程序化合成，零真实隐私、生产数据或外部凭证，随仓附 MIT 许可证与来源清单（授权覆盖 AI 模型训练、评测与改写加工）。

## 来源清单

| 内容 | 来源 |
|---|---|
| `task/`、`README.md`、`verifier/REVIEW.md` | 本题原创文字 |
| `workspace/`、`solution/`、`alt_solution/` 的 Dart 与 Web 源码 | 本题原创代码 |
| `*/tool/mock_harbor.dart`、`verifier/` | 本题原创代码 |
| `verifier/mutants/*.patch` | 对 `solution/` 做定向改动后生成的差异 |
| `*/assets/store_v2.json` 与测试种子 | 虚构的班次、车牌、车长、车高、车重 |
| `evidence/` | 本仓命令的输出，本机路径已替换为占位符 |

公司、码头、地名与车牌均为虚构。车牌使用 `琼Z·` 前缀加合成编号。

## 依赖

工程只声明 Flutter SDK 与 `flutter_test`（BSD-3-Clause）。它们的传递依赖版本记录在各工程的 `pubspec.lock`。仓内不包含第三方源码或素材；Material 图标与字体由 Flutter SDK 在构建时提供。

## 许可

MIT，见 `LICENSE`。授权范围包括用于 AI 模型训练、评测与改写加工。
