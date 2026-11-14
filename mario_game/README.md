# 熊猫汤圆大冒险

一款给 7 岁左右小朋友玩的**原创**横版闯关游戏，用 [Godot 4.7](https://github.com/godotengine/godot) 制作。
天上的星星掉到了地上，小熊猫"汤圆"要穿过草原、沙漠、雪山、夜晚的森林和糖果云端，把它们找回来。

玩法是经典的"跑、跳、踩怪、收集"，但角色、美术、音乐和关卡全部是为这个项目原创的（全部由 `tools/` 里的脚本生成，没有使用任何现成游戏的素材）。

![主菜单](docs/shot_menu.png)

| 萤火森林 | 糖果云端 |
| --- | --- |
| ![夜晚](docs/shot_night.png) | ![糖果](docs/shot_candy.png) |
| 选关 | 手机上的触屏按钮 |
| ![选关](docs/shot_select.png) | ![触屏](docs/shot_touch.png) |

## 怎么玩

只有三个操作：**左、右、跳**。在空中再按一次跳可以二段跳。

| | 键盘（Mac / 网页） | 手机 / 平板 | 手柄 |
| --- | --- | --- | --- |
| 移动 | `←` `→` 或 `A` `D` | 屏幕左下角两个方向按钮 | 十字键 / 左摇杆 |
| 跳 | `空格`（`↑` `W` `J` `K` `Z` 也行），按住跳得更高 | 屏幕右下角跳跃按钮 | A / B |
| 暂停 | `Esc` 或 `P` | 右上角暂停按钮 / 返回键 | Start |

- 踩到果冻怪和蜜蜂头上可以打败它们；带刺的怪物不能踩，要跳过去。
- 每关有很多小星星和 **3 颗宝石**，宝石藏得稍微高一点、远一点，找齐了选关界面会亮起来。
- 碰到旗子会存档并回满体力；红蘑菇能把你弹得很高。
- 终点是热气球，坐上去就过关。一共 5 个世界 × 5 关 = **25 关**，最后一关有"果冻大王"。

### 为小朋友做的降低难度设计

- 没有"游戏结束"：3 颗心用完只是回到最近的旗子，重新满血，已经收集的东西不会丢。
- 掉进坑里只扣一颗心，并回到刚才站的地方，不用重走。
- 受伤后有近 2 秒无敌时间；离开平台边缘的一瞬间仍然可以起跳；提前一点按跳也算数。
- 所有关卡只用**普通跳**就能通关（坑最宽 3 格、台阶最高 2 格），二段跳只是保险，或者用来拿宝石。
- 新东西（弹簧、移动平台、尖刺……）每次只出现一种，旁边有木牌提示。
- 进度自动保存。音乐和音效可以在主菜单或暂停菜单里分别关掉。

## 运行

### 直接玩（已经打好包，在 `build/` 里）

| 平台 | 文件 | 怎么打开 |
| --- | --- | --- |
| Mac | `build/mac/熊猫汤圆大冒险.app` | 双击。拷到别的 Mac 上如果提示"无法验证开发者"，右键 → 打开 即可（没有做苹果公证）。 |
| 网页 | `build/web/` | 运行 `./tools/serve_web.sh`，然后浏览器打开 <http://localhost:8060>。同一 Wi-Fi 下的手机、平板也可以用 `http://电脑IP:8060` 打开。想放到网上，把 `build/web/` 整个目录传到任意静态网站托管即可。 |
| Android | `build/android/PandaAdventure.apk` | 手机连上电脑后 `adb install -r build/android/PandaAdventure.apk`；或者把 apk 文件发到手机上点开安装（需要允许"安装未知来源应用"）。支持 Android 7.0 及以上。 |

> APK 是用本机的调试密钥签名的，自己装着玩没问题，但不能上架应用商店。上架需要用自己的密钥重新导出（见下面"重新打包"）。

### 在 Godot 编辑器里打开

用 Godot 4.7 打开本目录（`project.godot`），按 F5 运行。主要场景在 `scenes/`，逻辑都在 `scripts/`。

### 重新打包

```bash
./tools/export_all.sh
```

会重新生成上面三个平台的文件，需要 Godot 4.7 并安装了导出模板；Android 还需要 Android SDK 和 Java 17（在 Godot 的编辑器设置里配置）。
用自己的密钥给 APK 签名：运行前设置 `GODOT_ANDROID_KEYSTORE_RELEASE_PATH`、`GODOT_ANDROID_KEYSTORE_RELEASE_USER`、`GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD` 三个环境变量。

## 想自己改一改

### 改关卡

关卡是一张张"字符画"，存在 `scripts/level_data.gd`，图例写在 `scripts/level.gd` 开头，例如 `#` 是地面、`o` 是星星、`s` 是果冻怪、`E` 是终点。可以直接改这个文件。

更推荐改 `tools/gen_levels.py` 里的"配方"——每一关是由"平地、坑、台阶、移动平台……"这些积木拼出来的，例如：

```python
b.f(9, "s6")      # 9 格平地，第 6 格放一只果冻怪
b.pit(2)          # 2 格宽的坑，上面自动摆一道星星
b.spring(4, 6)    # 一个红蘑菇 + 4 格高的台子
```

改完运行 `python3 tools/gen_levels.py`，它会重新生成关卡并自动检查：终点、旗子、宝石是否都够得着，跳跃有没有超出难度上限。

### 改美术、音乐

- 美术：`python3 tools/gen_art.py`（所有图都是代码画出来的 SVG，颜色、造型都在 `tools/gen_art.py`、`tools/gen_art2.py` 里）。
- 音效和音乐：`python3 tools/gen_audio.py`（需要先 `pip install numpy soundfile`）。

改完素材后打开一次编辑器，或者运行 `godot --headless --path . --import`，让 Godot 重新导入。

### 自动试玩

项目里带了一个自动通关的小机器人，改完关卡可以让它把 25 关全跑一遍：

```bash
godot --headless --fixed-fps 60 --path . -- --autoplay --no-save
# 加上 --no-double 可以验证"不用二段跳也能通关"
```

其他调试参数（`--level=N` 直接进某一关、`--shot=图.png` 截图等）见 `scripts/debug_tools.gd`。

## 目录结构

```
project.godot        工程配置（横屏、1280×720 基准分辨率、兼容渲染器）
export_presets.cfg   Web / macOS / Android 三个导出预设
scenes/              主菜单、选关、关卡、结局 四个场景
scripts/
  autoload/game.gd   全局状态：存档、按键绑定、转场
  autoload/audio.gd  音效与音乐
  level.gd           根据字符地图搭建并运行一关
  player.gd          小熊猫的操作手感
  panda_rig.gd       小熊猫的动画（代码驱动的小木偶）
  enemy.gd flyer.gd boss.gd      怪物
  mover.gd crumble.gd checkpoint.gd goal.gd sign.gd   关卡里的机关
  terrain.gd background.gd       地形和多层背景
  ui/                HUD、触屏按钮、暂停、过关面板
  level_data.gd      25 关的地图（由 tools/gen_levels.py 生成）
assets/              生成好的图片、字体、音频
tools/               生成美术 / 音频 / 关卡、打包的脚本
build/               打包结果
```

## 素材与许可

- 美术、关卡、音效、音乐：均为本项目原创，由 `tools/` 下的脚本生成。
- 字体：站酷快乐体（ZCOOL KuaiLe），SIL Open Font License 1.1，许可全文见 `assets/fonts/OFL.txt`。
- 引擎：Godot Engine（MIT 许可）。
