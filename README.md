# TacFace

Garmin **Instinct 2X Solar / Solar Tactical** 的多功能表盘（Connect IQ，Monkey C）。
黑白 176×176 屏幕上同时显示十项信息，抬腕时右上角小圆窗切换为罗盘。

![抬腕 / 休眠](docs/faces.png)

左：抬腕（罗盘 + 秒）；右：休眠（月面）。图为模拟器里的演示数据。

## 显示内容

![布局](docs/layout.png)

| 区域 | 内容 | 说明 |
| --- | --- | --- |
| 右上圆窗 | **罗盘** | 抬腕时显示：白底盘面，三角始终指北，数字是表头（12 点方向）的方位角，下方是八方位。休眠时改为显示月面。 |
| 中间 | **时间** | 固定 24 小时制，补零（`07:05`）。 |
| 中间右 | **星期、日期、时区** | `WED` / `23 DEC` / `UTC+8`；抬腕时右上角多一个秒数。 |
| 左上 | **日出、日落** | 按最近一次已知位置和当前时区计算；没有位置时显示 `--:--`。 |
| 左上 | **月相进度条** | 一个朔望月从左走到右：两端是朔（新月），正中是望（满月），下方四个小图标对应 朔 / 上弦 / 望 / 下弦。右侧百分比是月面被照亮的比例。 |
| 底部第一行 | **气压** | 近 6 小时曲线、当前气压（hPa）、过去 3 小时的变化量和趋势箭头。 |
| 底部第二行 | **海拔、电池** | 海拔跟随手表的单位设置（m / ft）；电池显示剩余天数，不足一天时显示小时。 |

趋势箭头：3 小时变化小于 0.5 hPa 为 `→`，0.5–1.6 为 `↗ ↘`，超过 1.6 为 `↑ ↓`。

## 设置

侧载的表盘没法在手机上配置，所以两个选项做在手表上：选表盘时进入 **Customize**。

| 选项 | 取值 | 默认 |
| --- | --- | --- |
| Theme | Dark（黑底白字）/ Light（白底黑字） | Dark |
| Pressure | Sea level（海平面气压）/ Ambient（实测气压） | Sea level |

## 安装到手表

手表用 USB 连上电脑后：

```sh
make install
```

它会编译发布版并复制到 `GARMIN/APPS/TACFACE.PRG`。然后推出手表、拔线，在手表上
长按 MENU → Watch Face → 选 **TacFace**。

不想装工具链也可以手动复制一个已编译好的 `TACFACE.PRG` 到手表的 `GARMIN/APPS/` 目录。

## 开发环境

1. 安装 Garmin 的 [Connect IQ SDK Manager](https://developer.garmin.com/connect-iq/sdk/)，
   登录后下载一个 SDK（本项目用 9.3.1 开发）和设备 **Instinct 2X Solar**。
2. 需要 Java 运行时（`java` 在 PATH 里）。
3. 首次构建前生成签名密钥：`make key`（密钥不入库）。

常用命令：

| 命令 | 作用 |
| --- | --- |
| `make` | 编译调试版 |
| `make run` | 编译并在模拟器里运行 |
| `make run-demo` | 用固定的演示数据运行（截图用） |
| `make test` | 在模拟器里跑单元测试 |
| `make release` | 编译发布版 `bin/release/TACFACE.PRG` |
| `make install` | 发布版装到手表 |
| `make install-diag` | 诊断版装到手表，并打开日志 |
| `make log` | 查看手表上的日志和崩溃报告 |
| `make fonts` / `make icon` | 重新生成字体 / 图标 |

模拟器里用 Settings → Display Mode → Always-Active / High Power 切换休眠 / 抬腕。

## 数据从哪来

表盘类应用拿不到 `Toybox.Sensor`，所以全部走表盘允许的接口：

| 数据 | 来源 | 备注 |
| --- | --- | --- |
| 航向 | `Activity.getActivityInfo().currentHeading` | 只在抬腕（高功耗）期间每秒刷新一次；手表不给航向时圆窗退回显示月面。 |
| 海拔 | `Activity.Info.altitude`，取不到时用 `SensorHistory` 最新一条 | |
| 气压 | 当前值优先用海平面气压 `meanSeaLevelPressure`；曲线和 3 小时变化来自 `SensorHistory.getPressureHistory` | 这块表只保存 6 小时历史（180 条，2 分钟一条）。历史是站点气压，爬升或下降也会表现为“气压变化”。 |
| 电池 | `System.getSystemStats().batteryInDays` | 固件不提供时退回显示百分比。 |
| 位置 | 活动中的实时位置 → 最近一次 GPS 定位 / 手机天气的观测位置（取较新者） → 上次保存的位置 | 只用于算日出日落；保存在手表本地。 |
| 日出日落、月相 | `source/Astro.mc` 自行计算 | 不依赖手机。 |

天文算法是低精度级数，全程 32 位浮点。`scripts/astro_check.py` 用 astropy 做对照：
2026–2028 年间月相角最大偏差 0.35°，日出日落在 9 个地点（赤道到北极圈内）误差不超过
0.1 分钟，极昼极夜能正确识别。单元测试里的参考值也由它生成。

## 目录

```
manifest.xml            应用清单（目标设备、权限）
monkey.jungle           正常构建
demo.jungle             演示数据构建（截图用，不要装到手表）
diag.jungle             诊断构建（带日志）
source/
  TacFaceApp.mc         入口
  TacFaceView.mc        绘制
  FieldData.mc          数据采集与缓存
  Astro.mc              日出日落、月相
  Fmt.mc                文本格式化
  Settings.mc           手表端设置菜单
  Variants.mc           演示 / 诊断构建的钩子
  tests/                单元测试
resources/              字符串、图标、字体（字体由脚本生成）
assets/bdf/             字体源文件
scripts/                生成字体、图标，校验天文算法
docs/                   截图
```

## 字体

Instinct 2X 最小的系统字体行高也有 23 px，放不下这么多内容。小字用的是公有领域的
X11 misc-fixed 位图字体（6x10 和 7x14 粗体），加上几个自绘图标，由
`scripts/make_fonts.py` 转成 Connect IQ 的 BMFont 格式。时间和大数字用系统字体。
来源说明见 [assets/bdf/README.md](assets/bdf/README.md)。

## 已知限制

- 只为 Instinct 2X Solar（`instinct2x`，176×176）做了布局。
- 文字是英文缩写（`WED`、`DEC`）：国际版固件没有中文字库。
- 表盘最多占用 64 KB 内存，目前约用 22 KB。
- 手表在表盘状态下是否持续更新航向取决于固件；见下方验证状态。

## 验证状态

- 模拟器（Instinct 2X Solar，CIQ 3.4.3）：布局、休眠 / 抬腕切换、两种主题、缺数据和
  极端值、13 项单元测试均已通过。设置菜单能打开，开关的存取由单元测试覆盖，但没有在
  模拟器里逐项手动点过。
- 真机：尚未完成。罗盘在真机上的刷新情况需要用 `make install-diag` 的日志确认。
