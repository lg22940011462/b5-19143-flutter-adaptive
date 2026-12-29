# 潮汐渡口：车客渡轮登船检票台

## 背景

虚构的潮汐渡口轮渡公司有一款检票 App，当初只按手机竖屏开发。检票员用它查班次、录车牌与车长、给车辆分配甲板车道；断网时记录先入队，复网后补传。

现在码头要同时使用折叠屏、横屏平板和 Web 值班台。请在 `workspace/` 的现有工程上完成适配。班次、车道占用、待传队列和检票历史一条都不能丢。

## 现场反馈

- “展开手机后刚填的车牌没了。”
- “偶尔同一辆车收两次费。”
- “平板上按钮按不到。”
- “老师傅把字号调大后，队列里的车牌看不全。”
- “键盘一弹出来就点不到确认了。”

## 固定参数

| 项目 | 取值 |
|---|---|
| 视口 | 360×740、884×1104（中缝 24px 竖向铰链）、1280×800、1440×900 |
| 断点 | 600 与 840（逻辑像素宽度） |
| 车道 | 4 条，各长 420 分米，同道车间距 5 分米 |
| 限高 | 1、2 道 42 分米；3、4 道 21 分米 |
| 配载 | 左舷为 1、3 道，右舷为 2、4 道；两侧总重差不超过 8000kg |
| 可用性 | 字号缩放 2.0、键盘占高 300px、点击目标不小于 48×48 |

验收还会使用表外的窗口尺寸、横向铰链和其他铰链位置。铰链位置以 `MediaQuery` 的 `displayFeatures` 为准。

## 布局

| 窗口 | 期望表现 |
|---|---|
| 宽度 < 600 | 单栏。班次列表进入详情页，系统返回键回到原滚动位置 |
| 600 ≤ 宽度 < 840 | 两栏：`pane-list` 在左，`pane-detail` 在右 |
| 宽度 ≥ 840 | 三栏，从左到右：`pane-list`、`pane-detail`、`pane-lanes` |
| 宽度 ≥ 600 且有分隔屏幕的铰链或折痕 | 两栏，`pane-list` 与 `pane-detail` 各自完整落在铰链的一侧 |

- 旋转、展开、合上之后，停在当前班次，未提交的车牌、车长、车高、车重和所选车道原样保留。
- 宽屏尚未选班次时，详情栏可以显示占位内容。
- 字号 2.0 时不得出现布局异常；列表行随文字增高，不能靠缩小内容来塞进固定高度。
- 键盘弹出时，能滚动到完整位于键盘上方的 `confirm-boarding` 并完成检票。
- 键盘操作：Tab 依次经过车牌、车长、车高、车重；在输入框按回车即提交。
- 单个班次有 2000 条历史时，同时构建的记录行保持在可见范围量级（验收上限 80）。

## 配载规则

- 一条车道的占用 = 各车长度之和 + 车间距 × (车辆数 − 1)。例：已有 48 与 52 分米两车，占用 48+5+52 = 105；再装 310 分米为 420，放行；装 311 分米为 421，拦截。
- 车高超过车道限高时拦截。
- 装入后左右总重差恰为 8000kg 放行，8001kg 拦截。
- 占用与重量同时计入已传历史和待传队列。
- 拦截时 `boarding-message` 写明原因和数值：装入后占用与 420；车高与限高；装入后的重量差。
- 这些规则在所有视口结果一致。

## 公开契约

### 入口

包名 `tide_ferry`，只依赖 Flutter SDK 与 `flutter_test`。以下签名保持不变，内部结构与状态管理写法不限。

```dart
// package:tide_ferry/app.dart
Widget buildHarborApp({required KeyValueStore store, required HarborTransport transport});
Future<void> drainOutbox({required KeyValueStore store, required HarborTransport transport});

// package:tide_ferry/contract.dart
abstract class KeyValueStore { String? read(String key); void write(String key, String value); }
abstract class HarborTransport {
  Future<HarborResponse> send(String method, String path,
      {Map<String, String> headers, String? body});
}
class HarborResponse { final int status; final String body; }
const String storeKey = 'harbor.store';
```

`send` 在收不到响应（断网、超时、连接中断）时抛异常。`drainOutbox` 按入队顺序发送待传记录，遇到第一个失败即停止，网络错误不向外抛。

### 路由

`/sailing/:id`。以该路由启动时，任何宽度下都直接显示对应班次。

### ValueKey

| Key | 含义 |
|---|---|
| `pane-list`、`pane-detail`、`pane-lanes` | 三个栏。单栏时同一时刻只显示前两者之一。栏内第一个可滚动组件是该栏的主滚动区 |
| `sailing-<班次号>` | 班次列表项 |
| `detail-title` | 文字包含当前班次号 |
| `plate-field`、`length-field`、`height-field`、`weight-field` | 输入框。长度与高度单位为分米，重量为 kg |
| `lane-1` … `lane-4` | 车道选择按钮 |
| `selected-lane` | 文字包含所选车道号 |
| `confirm-boarding` | 确认登船 |
| `boarding-message` | 登记结果或拦截原因 |
| `lane-used-1` … `lane-used-4` | `已占/420`，屏幕上只出现一次 |
| `lane-preview-<道>` | 三栏时，录入车长过程中所选车道的 `装入后/420` |
| `side-weights` | 左右舷总重 |
| `pending-count` | 文字包含待传条数 |
| `sync-now` | 手动补传 |
| `record-count` | 文字包含当前班次记录条数（含待传） |
| `record-<记录 id>` | 一条待传或历史记录，行内有车牌文字 |

点击目标（`confirm-boarding`、`lane-N`、`sync-now`、`sailing-*`）不小于 48×48。

### 存储 JSON

整份数据存放在 `storeKey` 下。旧版（v2）车长以米为浮点数：

```json
{
  "schema": 2,
  "sailings": [{"id": "S101", "title": "…", "departure": "2026-08-01T07:30"}],
  "history": [{"id": "H0001", "sailingId": "S101", "plate": "琼Z·A1001",
               "lengthM": 4.8, "heightDm": 15, "weightKg": 1600, "lane": 1,
               "at": "2026-08-01T07:02:00"}],
  "outbox": []
}
```

适配后的版本（v3）：

```json
{
  "schema": 3,
  "sailings": [{"id": "S101", "title": "…", "departure": "2026-08-01T07:30"}],
  "history": [{"id": "H0001", "sailingId": "S101", "plate": "琼Z·A1001",
               "lengthDm": 48, "heightDm": 15, "weightKg": 1600, "lane": 1,
               "at": "2026-08-01T07:02:00"}],
  "outbox": [{"id": "Q0001", "key": "…", "sailingId": "S101", "plate": "琼Z·M0001",
              "lengthDm": 59, "heightDm": 15, "weightKg": 1500, "lane": 2,
              "at": "2026-08-01T07:20:00"}]
}
```

启动时发现 v2 数据就地升级为 v3 并写回：`lengthDm = round(lengthM × 10)`，历史与待传一条不少，每条待传记录带一个只含 ASCII 的非空 `key`。对 v3 数据再次启动不改变内容。

### 同步

- `POST /boardings`，请求头 `Idempotency-Key`，请求体 `{sailingId, plate, lengthDm, heightDm, weightKg, lane}`，其中四个数值为整数。
- 状态 200 或 201 表示已收，记录从 `outbox` 移到 `history`；其他情况保留在队列。
- 应用启动、检票后和点 `sync-now` 时补传。
- 不论超时、503、旋转屏幕或重启应用，服务端对每次检票恰好记一条。同一辆车当天乘两个班次是两次检票。

### 模拟服务

`workspace/tool/mock_harbor.dart`：

```
dart run tool/mock_harbor.dart [--port N]      # 默认端口 0，启动后打印实际地址
GET  /sailings
POST /boardings
POST /_fault    {"timeout": [1, 2], "503": [3]}   # 按此后检票请求的序号触发
GET  /_ledger
```

`timeout` 表示服务端已记录但连接中断、没有响应；`503` 表示没有记录。

## 验收

在仓库根目录执行：

```
dart run verifier/run.dart --app workspace
```

退出码 0 通过，1 行为不符，2 环境或启动错误。原工程的手机竖屏冒烟测试（`workspace/test/`）需保持通过。
