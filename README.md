# GameStudio

给孩子做的原创小游戏，用 [Godot 4.7](https://godotengine.org/) 制作。

**在线玩：<https://windysha.github.io/GameStudio/>**（电脑、手机、平板的浏览器都可以，不用安装）

[![Build](https://github.com/WindySha/GameStudio/actions/workflows/build.yml/badge.svg)](https://github.com/WindySha/GameStudio/actions/workflows/build.yml)

<!-- games:begin (ci/games.py readme) -->

| | 游戏 | 玩法 | 在线玩和下载 |
| --- | --- | --- | --- |
| <img src="mario_game/docs/shot_menu.png" width="240" alt="熊猫汤圆大冒险"> | **[熊猫汤圆大冒险](mario_game/)**<br>7 岁左右 | 横版闯关：跑、跳、踩怪、收集，20 个世界 100 关，还有飞行关、快跑关、星星商店和机器人帮手 | [在线玩](https://windysha.github.io/GameStudio/PandaAdventure/)<br>[Android](https://github.com/WindySha/GameStudio/releases/latest/download/PandaAdventure-android.apk)<br>[Mac](https://github.com/WindySha/GameStudio/releases/latest/download/PandaAdventure-macos.zip)<br>[Linux](https://github.com/WindySha/GameStudio/releases/latest/download/PandaAdventure-linux-x86_64.tar.gz) |
| <img src="riddle_castle/docs/shot_title.png" width="240" alt="谜语城堡"> | **[谜语城堡](riddle_castle/)**<br>8 岁到大人（五章，越往后越难） | 密室逃脱解谜：找线索、解机关，30 间密室分五章，39 种谜题 | [在线玩](https://windysha.github.io/GameStudio/RiddleCastle/)<br>[Android](https://github.com/WindySha/GameStudio/releases/latest/download/RiddleCastle-android.apk)<br>[Mac](https://github.com/WindySha/GameStudio/releases/latest/download/RiddleCastle-macos.zip)<br>[Linux](https://github.com/WindySha/GameStudio/releases/latest/download/RiddleCastle-linux-x86_64.tar.gz) |
| <img src="lantern_fox/docs/shot_title.png" width="240" alt="提灯小狐"> | **[提灯小狐](lantern_fox/)**<br>10 到 15 岁 | 立体小岛解谜冒险：一边操纵小狐走路跳跃，一边亲手拖浮石、转桥、摆镜子，60 盏星灯分十二章 | [在线玩](https://windysha.github.io/GameStudio/LanternFox/)<br>[Android](https://github.com/WindySha/GameStudio/releases/latest/download/LanternFox-android.apk)<br>[Mac](https://github.com/WindySha/GameStudio/releases/latest/download/LanternFox-macos.zip)<br>[Linux](https://github.com/WindySha/GameStudio/releases/latest/download/LanternFox-linux-x86_64.tar.gz) |
| <img src="dot_spot/docs/shot_title.png" width="240" alt="点点找不同"> | **[点点找不同](dot_spot/)**<br>4 到 7 岁 | 给小小孩的找不同：两幅画并排，点出不一样的地方；15 幅童话绘本一样的画，没有倒计时，点错不扣分 | [在线玩](https://windysha.github.io/GameStudio/DotSpot/)<br>[Android](https://github.com/WindySha/GameStudio/releases/latest/download/DotSpot-android.apk)<br>[Mac](https://github.com/WindySha/GameStudio/releases/latest/download/DotSpot-macos.zip)<br>[Linux](https://github.com/WindySha/GameStudio/releases/latest/download/DotSpot-linux-x86_64.tar.gz) |
| <img src="bubble_whale/docs/shot_title.png" width="240" alt="泡泡小鲸"> | **[泡泡小鲸](bubble_whale/)**<br>4 到 10 岁 | 小鲸噗噗吹泡泡：拖一拖瞄准，打墙壁会反弹，三个一样的碰在一起就消掉。有不会输的小小冒险，也有和海洋朋友比一比的泡泡对战 | [在线玩](https://windysha.github.io/GameStudio/BubbleWhale/)<br>[Android](https://github.com/WindySha/GameStudio/releases/latest/download/BubbleWhale-android.apk)<br>[Mac](https://github.com/WindySha/GameStudio/releases/latest/download/BubbleWhale-macos.zip)<br>[Linux](https://github.com/WindySha/GameStudio/releases/latest/download/BubbleWhale-linux-x86_64.tar.gz) |

<!-- games:end -->

所有游戏的角色、美术、音乐和关卡都是为这个仓库原创的，没有使用任何现成游戏的素材。

## 下载安装包

**所有游戏的最新版本：<https://github.com/WindySha/GameStudio/releases/latest>**

这一页汇总了每款游戏的最新版本号、更新日期和安装包，下载不需要登录。地址固定不变，任何一款游戏更新以后，这一页会跟着更新。
想找某款游戏的旧版本，或者看每一版改了什么，到[全部 Releases](https://github.com/WindySha/GameStudio/releases) 里找 `游戏名-v版本号-build编号`。

| 文件 | 平台 | 怎么用 |
| --- | --- | --- |
| `*-android.apk` | Android 7.0 以上的手机和平板 | `adb install -r 文件名.apk`，或者用手机下载后点开安装（需要允许"安装未知来源的应用"） |
| `*-macos.zip` | Mac（Intel 和 Apple 芯片通用） | 解压后双击 `.app`。没有做苹果公证，第一次会被拦住：到"系统设置 → 隐私与安全性"里点"仍要打开"，或者在终端运行 `xattr -dr com.apple.quarantine 游戏名.app` |
| `*-linux-x86_64.tar.gz` | Linux（x86_64） | `tar -xzf 文件名.tar.gz`，然后运行里面的 `.x86_64` 文件 |
| `*-web.zip` | 网页 | 和在线玩的是同一份。解压后放到任意静态网站上即可（要通过网页服务器打开，直接双击 `index.html` 不行） |

> 2026 年 12 月以前从 Actions 页面下载的 APK 用的是调试签名，不能直接升级到现在的版本：要先卸载旧的再装新的，旧的游戏进度会丢失。之后的版本都可以直接覆盖安装，进度不丢。

## 增加一款新游戏

```bash
tools/new_game.py star_catcher StarCatcher 接星星      # 目录名 包名 游戏标题
```

这会新建一个能直接运行的小游戏（点星星），四个平台的导出设置、中文字体、图标都已经配好。然后：

1. 用 Godot 4.7 打开 `star_catcher/`，把它改成你想做的游戏。Godot 生成的 `.import` 和 `.uid` 文件也要提交。
2. 填好 `star_catcher/game.json`：网站上的卡片和上面的表格都是用它生成的。放一张 1280×720 的截图到 `docs/`，把文件名写进 `screenshot`。
3. 运行 `ci/games.py readme` 更新上面的表格，推送到 `main`。

打包、发布到 Releases、上线到网站都会自动完成，不用改工作流，也不用改网页。

一款游戏就是一个带 `game.json` 的目录。`ci/games.py list` 列出所有游戏，`ci/games.py check` 检查每款游戏的配置对不对。

## 发布新版本

改好游戏，推送到 `main` 就行。**改了哪款游戏，就只重新打包和发布哪款**，其他游戏保持原样：

| 改动 | 重新打包 |
| --- | --- |
| 某款游戏目录里的文件 | 只有这一款 |
| 只改了 `README.md`、`game.json`、`docs/`、`tools/`、`site/` | 都不打包，只更新网站和汇总页 |
| Godot 版本（`ci/godot_version`）、导出脚本、签名证书 | 全部 |

- 版本号只写在一个地方：`project.godot` 里的 `config/version`（Godot 里是"项目设置 → 应用 → 配置 → 版本"）。大的更新记得改它；忘了改也没关系，`build` 编号会自动增加，不会和以前的版本混在一起。
- 是和这款游戏上一次**发布成功**的版本比较，所以某次打包失败了，下一次推送会自动补上。
- 想手动重新打包：[Actions → Build](https://github.com/WindySha/GameStudio/actions/workflows/build.yml) → Run workflow，填游戏目录名，或者填 `all` 打包全部。也可以用命令行：`gh workflow run build.yml -f games=lantern_fox`。
- Pull Request 只打包有改动的游戏，不发布；安装包在那次运行页面最下面的 **Artifacts** 里。

## Android 签名

所有游戏的 APK 都用同一个正式密钥签名，不使用 Android 默认的调试签名。证书的指纹（SHA-256）在 [`ci/signing_cert.sha256`](ci/signing_cert.sha256)，每次打包都会核对，不一致就算打包失败；没有密钥也会失败，不会悄悄改用调试签名。

密钥不在仓库里，它在两个地方：

- **GitHub**：仓库的三个 secret `ANDROID_KEYSTORE_BASE64`、`ANDROID_KEYSTORE_USER`、`ANDROID_KEYSTORE_PASSWORD`。
- **自己的电脑**：`~/.gamestudio/` 里的 `release.keystore` 和 `signing.env`。在本机打包时会自动使用，所以本机打的包和 GitHub 打的包可以互相覆盖安装。

**一定要备份 `~/.gamestudio/`**（GitHub 的 secret 存进去以后读不出来）。密钥丢了就再也不能给已经安装的游戏升级，只能换新密钥，让玩家卸载重装。也不要把它提交到仓库或者发给别人。

换电脑时，把 `~/.gamestudio/` 整个复制过去就行。要重新设置 GitHub 的 secret：

```bash
. ~/.gamestudio/signing.env
base64 < ~/.gamestudio/release.keystore | gh secret set ANDROID_KEYSTORE_BASE64 -R WindySha/GameStudio
printf %s "$ANDROID_KEYSTORE_USER" | gh secret set ANDROID_KEYSTORE_USER -R WindySha/GameStudio
printf %s "$ANDROID_KEYSTORE_PASSWORD" | gh secret set ANDROID_KEYSTORE_PASSWORD -R WindySha/GameStudio
```

## 自动打包是怎么做的

[`.github/workflows/build.yml`](.github/workflows/build.yml) 分四步：

1. `ci/games.py plan`：找出所有游戏，和各自最新的 Release 比较，决定这次打包哪几款。
2. `ci/install_godot.sh` 和 `ci/export.sh`：安装 Godot 和导出模板（校验过文件指纹，之后有缓存），把要打包的游戏同时导出成 Android、macOS、Linux、Web 四个版本。
3. `ci/publish.py`：给每款新打包的游戏发布一个 Release，再重新生成汇总所有游戏最新版本的 Release。
4. `ci/make_site.py`：把所有游戏的 Web 版和 [`site/index.html`](site/index.html) 拼成网站，发布到 GitHub Pages。

在自己电脑上也可以用同一个脚本打包（需要 Python 3、Godot 4.7 和导出模板；Android 还需要在 Godot 的编辑器设置里配好 Android SDK 和 Java 17，以及上面说的签名密钥）。全程不会打开窗口：

```bash
ci/export.sh riddle_castle dist                       # 四个平台
PLATFORMS="web" ci/export.sh mario_game dist          # 只打某几个：android macos linux web
ci/make_site.py dist _site                            # 用 dist 里的 Web 版拼出整个网站
```

## 目录

```
mario_game/          熊猫汤圆大冒险（Godot 工程，说明见里面的 README）
riddle_castle/       谜语城堡（同上）
lantern_fox/         提灯小狐（同上）
dot_spot/            点点找不同（同上）
bubble_whale/        泡泡小鲸（同上）
  game.json          每款游戏都有：包名、介绍、截图、按钮颜色
site/                网站首页的模板
tools/new_game.py    新建一款游戏
tools/game_template/ 新游戏的模板
ci/                  打包、发布、生成网站的脚本
.github/             GitHub Actions 工作流
```

## 素材与许可

- 中文字体：[站酷快乐体](https://github.com/googlefonts/zcool-kuaile)，SIL Open Font License（许可全文在各游戏的 `assets/fonts/OFL.txt`）。
- 引擎：[Godot Engine](https://godotengine.org/)，MIT 许可。
