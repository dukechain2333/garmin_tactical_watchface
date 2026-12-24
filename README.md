# TacFace

Garmin **Instinct 2X Solar / Solar Tactical** 的表盘（Connect IQ，Monkey C）。
黑白 176×176 屏幕，只放用得上的基础信息：时间、日期、时区、第二时区、日出日落、
月相、气压及其变化、海拔、电池剩余天数、心率。

![抬腕 / 休眠](docs/faces.png)

左：抬腕（多出秒数和心率）；右：休眠。图为模拟器里的演示数据。

## 显示内容

![布局](docs/layout.png)

| 区域 | 内容 | 说明 |
| --- | --- | --- |
| 左上 | **第二时区** | 另一个时区的当前时间，上方是它的 UTC 偏移；那边已经是另一天时，偏移后面多一个星期（`UTC+8 THU`）。时区在设置里选。 |
| 左上 | **日出、日落** | 一行并排。按最近一次已知位置和当前时区计算；没有位置时显示 `--:--`。 |
| 右上圆窗 | **月相** | 画出今晚月亮的样子（南半球自动左右镜像），下方是照亮比例。 |
| 中间 | **时间** | 固定 24 小时制，补零（`07:05`）。 |
| 中间右 | **星期、日期、时区** | `WED` / `23 DEC` / `UTC+8`；抬腕时右上角多一个秒数、右下角多一个心率。 |
| 中间右下角 | **心率** | 只在抬腕时显示；手表没在测时显示 `--`。它和本地时区共用一行，所以时区标签比 `UTC-6` 长时（两位数或半小时偏移）省掉 “UTC”，显示成 `-10`、`+5:45`。 |
| 底部第一行 | **气压** | 近 6 小时曲线、当前气压（hPa）、过去 3 小时的变化量和趋势箭头。 |
| 底部第二行 | **海拔、电池** | 海拔跟随手表的单位设置（m / ft）；电池显示剩余天数，不足一天时显示小时，充电时多一个闪电。 |

趋势箭头：3 小时变化小于 0.5 hPa 为 `→`，0.5–1.6 为 `↗ ↘`，超过 1.6 为 `↑ ↓`。
3 小时内跌 3.5 hPa 以上时，变化量反白显示（天气可能转坏）：

![气压骤降](docs/face-storm.png)

气压曲线和变化量默认是折算到海平面之后的：手表同时记录气压和海拔，每个气压采样先用
同一时刻的海拔折算，所以爬山、下楼不会被当成变天。

## 设置

侧载的表盘没法在手机上配置，选项做在手表上：选表盘时进入 **Customize**。

| 选项 | 取值 | 默认 |
| --- | --- | --- |
| 2nd zone | 第二时区的 UTC 偏移，从 UTC-12 到 UTC+14 共 34 档（含 +5:30、+5:45 等） | UTC+8 |
| Theme | Dark（黑底白字）/ Light（白底黑字） | Dark |
| Pressure | Sea level（海平面气压）/ Ambient（实测气压，不做海拔折算） | Sea level |

第二时区是固定偏移，不会自动跟随夏令时：对方地区换夏令时后要重新选一次。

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

模拟器里用 Settings → Display Mode → Always-Active / High Power 切换休眠 / 抬腕，
Settings → Trigger App Settings 打开设置菜单。跑完单元测试后模拟器有时会停在空白窗口，
重启模拟器即可。

## 数据从哪来

表盘类应用拿不到 `Toybox.Sensor`，所以全部走表盘允许的接口：

| 数据 | 来源 | 备注 |
| --- | --- | --- |
| 海拔 | `Activity.Info.altitude`，取不到时用 `SensorHistory` 最新一条 | |
| 气压（数值） | `Activity.Info.meanSeaLevelPressure`；选 Ambient 时用 `ambientPressure` | 手表不给时用历史里最新的一条。 |
| 气压（曲线、变化量） | `SensorHistory` 的气压和海拔历史 | 这块表各保存 6 小时（180 条，2 分钟一条）。两段历史读一遍在真机上要 2 秒左右，所以只在休眠时读，最多 20 分钟一次，结果在表盘关闭时存下来，下次打开直接用。 |
| 电池 | `System.getSystemStats().batteryInDays` | 固件不提供时退回显示百分比。 |
| 心率 | `Activity.Info.currentHeartRate`，取不到时读 `ActivityMonitor` 里最新的一条 | 只在抬腕期间读取。 |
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
  Baro.mc               气压：海平面折算、曲线、3 小时变化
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

Instinct 2X 最小的系统字体行高也有 23 px，放不下这些内容。小字用的是公有领域的
X11 misc-fixed 位图字体（6x10 和 7x14 粗体），加上几个自绘图标，由
`scripts/make_fonts.py` 转成 Connect IQ 的 BMFont 格式。时间、日期数字和第二时区
用系统数字字体。来源说明见 [assets/bdf/README.md](assets/bdf/README.md)。

## 已知限制

- 只为 Instinct 2X Solar（`instinct2x`，176×176）做了布局。
- 文字是英文缩写（`WED`、`DEC`）：国际版固件没有中文字库。
- 没有罗盘。第一版做过抬腕罗盘，真机日志显示固件在表盘状态下只在抬腕后的头几秒更新
  航向，之后数值长时间不动，表盘里没法修，所以删掉了。
- 读不到手表自带的倒计时计时器和秒表：Connect IQ 没有这类接口，表盘也收不到按键、
  不能震动提醒，所以表盘上做不了计时器。
- 气压只有 hPa 一种单位（Connect IQ 读不到手表的气压单位设置）。
- 海平面折算依赖手表自己的海拔读数；如果把手表的传感器模式固定为“高度计”，气压变化
  会全部被算成海拔变化，变化量就一直接近 0。

## 验证状态

- 模拟器（Instinct 2X Solar，CIQ 3.4.3）：布局、休眠 / 抬腕切换、两种主题、缺数据的
  显示、19 项单元测试均已通过。设置菜单和时区列表能打开，选项的存取由单元测试覆盖，
  但没有在模拟器里逐项手动点过。
- 真机：第一版（带罗盘）在 Instinct 2X Solar Tactical 上跑过，没有崩溃，占用内存约
  23.5 KB（上限约 60 KB），每帧重绘约 165 ms。当前这一版改了布局和气压的算法，
  还没有真机数据。
