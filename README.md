# GameStudio

给孩子做的原创小游戏，用 [Godot 4.7](https://godotengine.org/) 制作。

**在线玩：<https://windysha.github.io/GameStudio/>**（电脑、手机、平板的浏览器都可以，不用安装）

[![Build](https://github.com/WindySha/GameStudio/actions/workflows/build.yml/badge.svg)](https://github.com/WindySha/GameStudio/actions/workflows/build.yml)

| | 熊猫汤圆大冒险 | 谜语城堡 | 提灯小狐 |
| --- | --- | --- | --- |
| | ![熊猫汤圆大冒险](mario_game/docs/shot_menu.png) | ![谜语城堡](riddle_castle/docs/shot_title.png) | ![提灯小狐](lantern_fox/docs/shot_title.png) |
| 适合 | 7 岁左右 | 8 岁到大人（五章，越往后越难） | 10 到 15 岁 |
| 玩法 | 横版闯关：跑、跳、踩怪、收集，20 个世界 100 关，还有飞行关、快跑关、星星商店和机器人帮手 | 密室逃脱解谜：找线索、解机关，30 间密室分五章，39 种谜题 | 立体小岛解谜冒险：一边操纵小狐走路跳跃，一边亲手拖浮石、转桥、摆镜子，20 盏星灯分四章 |
| 在线玩 | <https://windysha.github.io/GameStudio/PandaAdventure/> | <https://windysha.github.io/GameStudio/RiddleCastle/> | <https://windysha.github.io/GameStudio/LanternFox/> |
| 源码和详细说明 | [`mario_game/`](mario_game/) | [`riddle_castle/`](riddle_castle/) | [`lantern_fox/`](lantern_fox/) |

三款游戏的角色、美术、音乐和关卡都是为这个仓库原创的，没有使用任何现成游戏的素材。

## 下载安装包

每次推送到 `main`，GitHub Actions 都会重新打出三款游戏在四个平台上的包。
到 [Actions → Build](https://github.com/WindySha/GameStudio/actions/workflows/build.yml?query=branch%3Amain+is%3Asuccess)
里点开最新一次成功的运行，页面最下面的 **Artifacts** 就是（下载需要登录 GitHub，文件保留 90 天）：

| 文件 | 平台 | 怎么用 |
| --- | --- | --- |
| `PandaAdventure-android.apk`<br>`RiddleCastle-android.apk`<br>`LanternFox-android.apk` | Android 7.0 以上的手机和平板 | `adb install -r 文件名.apk`，或者把文件传到手机上点开安装（需要允许"安装未知来源的应用"） |
| `PandaAdventure-macos.zip`<br>`RiddleCastle-macos.zip`<br>`LanternFox-macos.zip` | Mac（Intel 和 Apple 芯片通用） | 解压后双击 `.app`。没有做苹果公证，第一次会被拦住：到"系统设置 → 隐私与安全性"里点"仍要打开"，或者在终端运行 `xattr -dr com.apple.quarantine 游戏名.app` |
| `PandaAdventure-linux-x86_64.tar.gz`<br>`RiddleCastle-linux-x86_64.tar.gz`<br>`LanternFox-linux-x86_64.tar.gz` | Linux（x86_64） | `tar -xzf 文件名.tar.gz`，然后运行里面的 `.x86_64` 文件 |
| `PandaAdventure-web`<br>`RiddleCastle-web`<br>`LanternFox-web` | 网页 | 和 GitHub Pages 上的是同一份。解压后整个目录放到任意静态网站上即可（要通过网页服务器打开，直接双击 `index.html` 不行） |

前三种在网页上点一下，下载到的就是文件本身（`.apk`、`.zip`、`.tar.gz`），不会再包一层压缩包。请在网页上下载：目前的 `gh run download` 会把它们当压缩包解开。

**关于 Android 签名**：自动打出的 APK 用仓库里公开的调试密钥 `ci/debug.keystore` 签名，每次都一样，所以新包可以直接覆盖安装旧包、存档不丢；
但它和在自己电脑上用 Godot 打出的包签名不同，两种包不能互相覆盖，要先卸载（存档会丢）。这种包也不能上架应用商店。
想用自己的密钥，给仓库加三个 secret 就行（Settings → Secrets and variables → Actions，或者用命令行）：

```bash
base64 < 我的密钥.keystore | gh secret set ANDROID_KEYSTORE_BASE64 -R WindySha/GameStudio
gh secret set ANDROID_KEYSTORE_USER -R WindySha/GameStudio       # 密钥别名
gh secret set ANDROID_KEYSTORE_PASSWORD -R WindySha/GameStudio   # 密码
```

## 自动打包是怎么做的

[`.github/workflows/build.yml`](.github/workflows/build.yml) 在 Linux 机器上做三件事：

1. `ci/install_godot.sh`：下载 Godot 和导出模板（校验过文件指纹，之后有缓存），告诉 Godot Android SDK、Java 和密钥在哪。
2. `ci/export.sh <游戏目录> <包名> dist`：把一款游戏导出成 Android、macOS、Linux、Web 四个版本，三款游戏同时进行。
3. `ci/make_site.sh`：把三个 Web 版和 [`site/index.html`](site/index.html)（游戏列表页）拼成一个网站，发布到 GitHub Pages。只有 `main` 分支会发布；Pull Request 只打包。

在自己电脑上也可以用同一个脚本打包（需要装好 Godot 4.7 和导出模板；Android 还需要在 Godot 的编辑器设置里配好 Android SDK 和 Java 17）。全程不会打开窗口：

```bash
ci/export.sh riddle_castle RiddleCastle dist             # 四个平台
PLATFORMS="web" ci/export.sh mario_game PandaAdventure dist   # 只打某几个：android macos linux web
ci/make_site.sh dist/web _site                           # 几个 Web 版都打好以后，拼出整个网站
```

## 目录

```
mario_game/       熊猫汤圆大冒险（Godot 工程，说明见里面的 README）
riddle_castle/    谜语城堡（Godot 工程，说明见里面的 README）
lantern_fox/      提灯小狐（Godot 工程，说明见里面的 README）
site/             GitHub Pages 首页
ci/               打包脚本和公开的调试密钥
.github/          GitHub Actions 工作流
```

想再加一款游戏：把 Godot 工程放进一个新目录，在它的 `export_presets.cfg` 里准备好名叫 `Android`、`macOS`、`Linux`、`Web` 的四个导出预设，
然后在 `build.yml` 的 `matrix` 里加一项，在 `site/index.html` 里加一张卡片。

## 素材与许可

- 中文字体：[站酷快乐体](https://github.com/googlefonts/zcool-kuaile)，SIL Open Font License（许可全文在各游戏的 `assets/fonts/OFL.txt`）。
- 引擎：[Godot Engine](https://godotengine.org/)，MIT 许可。
