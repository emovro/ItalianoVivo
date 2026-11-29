<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/assets/hero-dark.webp">
    <img src="docs/assets/hero-light.webp" alt="卷卷的被窝" width="100%">
  </picture>
</p>

<p align="center">
  一个背外语单词的 App。拍照或粘贴文字就能导入生词，每天学一点、按时复习，不懂的地方让 AI 讲给你听。
</p>

<p align="center">
  <a href="https://github.com/emovro/ItalianoVivo/releases/latest"><img alt="Android 9+" src="https://img.shields.io/badge/Android-9%2B-D3302A?style=flat-square&labelColor=1F1F1F&logo=android&logoColor=white"></a>
  <a href="https://github.com/emovro/ItalianoVivo/releases/latest"><img alt="iOS 自签安装" src="https://img.shields.io/badge/iOS-%E8%87%AA%E7%AD%BE%E5%AE%89%E8%A3%85-D3302A?style=flat-square&labelColor=1F1F1F&logo=apple&logoColor=white"></a>
  <img alt="学习语言 9 种" src="https://img.shields.io/badge/%E5%AD%A6%E4%B9%A0%E8%AF%AD%E8%A8%80-9%20%E7%A7%8D-D3302A?style=flat-square&labelColor=1F1F1F">
  <img alt="Flutter 3.47" src="https://img.shields.io/badge/Flutter-3.47-D3302A?style=flat-square&labelColor=1F1F1F&logo=flutter&logoColor=white">
  <a href="LICENSE"><img alt="许可证 GPL-3.0" src="https://img.shields.io/badge/%E8%AE%B8%E5%8F%AF%E8%AF%81-GPL--3.0-D3302A?style=flat-square&labelColor=1F1F1F"></a>
</p>

<br>

<a id="download"></a>
<h3 align="center">下载</h3>

<p align="center">在 GitHub Releases 下载最新版：Android 直接安装 APK；iOS 提供未签名的 IPA，需要自己签名后安装。</p>

<p align="center">
  <a href="https://github.com/emovro/ItalianoVivo/releases/latest"><img alt="从 GitHub Releases 下载" src="https://img.shields.io/badge/GitHub%20Releases-%E4%B8%8B%E8%BD%BD%E6%9C%80%E6%96%B0%E7%89%88-D3302A?style=for-the-badge&labelColor=1F1F1F&logo=github&logoColor=white"></a>
</p>

<p align="center">
  <a href="https://github.com/emovro/ItalianoVivo/stargazers"><img alt="GitHub Star 数" src="https://img.shields.io/github/stars/emovro/ItalianoVivo?style=flat-square&logo=github&label=Star&color=D3302A&labelColor=1F1F1F"></a>
</p>

<p align="center">
  <sub>导入生词和 AI 讲解需要你自己的 API Key，设置方法见 <a href="#ai-设置">AI 设置</a>。</sub><br>
  <sub>签名不同的安装包不能覆盖旧版；卸载旧版前，先在「设置 → 导出备份」保存词库和进度。</sub>
</p>

<br>

<h3 align="center">每天一点点，学过的词不会忘</h3>

<p align="center">定好每天学几个新词，一张张翻卡片记住；复习时做选择、排序和拼写题，记得牢的词隔得越来越久才出现，答错的第二天再来。</p>

<p align="center">
  <img src="docs/assets/feature-study.webp" width="100%" alt="今日目标、新词卡片和复习选择题">
</p>

<br>

<h3 align="center">词库自己攒，讲解交给 AI</h3>

<p align="center">拍照、从相册选图或粘贴一段文字，AI 认出里面的生词，你核对后存进词库。每个词都带词性、难度、固定搭配和例句；想弄透就点「AI 讲解」，长得像、容易混的词也能放在一起比一比。</p>

<p align="center">
  <img src="docs/assets/feature-words.webp" width="100%" alt="词库列表、单词详情和复习页">
</p>

<br>

<h3 align="center">进度看得见，外观随你换</h3>

<p align="center">掌握了多少、这一周学了几天，统计页一眼就能看清。主题可以跟随系统，也可以固定浅色或深色，主题色随你挑，Android 12 及以上还能跟着壁纸变色。</p>

<p align="center">
  <img src="docs/assets/feature-more.webp" width="100%" alt="学习统计、主题和设置页">
</p>

<br>

## 可以做什么

- **导入生词**：拍照、相册或粘贴文字，AI 识别出生词，核对后加入词库；每次导入单独成一批，可以整批删除或导出成 CSV。
- **9 种语言**：英语、德语、荷兰语、意大利语、西班牙语、法语、葡萄牙语、罗马尼亚语、加泰罗尼亚语。
- **学习与复习**：设定每日目标，翻卡片学新词，按间隔重复安排复习。
- **练习题**：选择题、排词成句、拼写输入。
- **AI 讲解**：词义、固定搭配、常见错误和例句；同一个词讲过一次就会记下来，再看不会重复请求。
- **易混词辨析**：从你的词库里挑出真正容易混的词，放在一起对照着记。
- **发音**：在线获取读音，语速可调；拿不到时改用手机自带的语音。
- **统计、主题与备份**：学习统计，浅色、深色主题和主题色；词库和学习进度可以整体导出、导入。

## 安装

1. **Android**：从 [Releases](https://github.com/emovro/ItalianoVivo/releases/latest) 下载 APK，按系统提示允许安装。需要 Android 9 及以上的 64 位手机。
2. **iOS**：下载未签名的 IPA，用你习惯的自签方式签名后安装；有 Mac 的话，也可以按[从源码构建](#从源码构建)自己编译。
3. **第一次打开**：在「设置」里选好学习语言和每日目标，再到「AI 模型」填好 API Key，就可以开始导入单词了。

## AI 设置

AI 只用在三件事上：导入时识别生词、单词的「AI 讲解」、易混词辨析。学习、复习和做练习都用不到 AI。

在「设置 → AI 模型」里选服务商并填入 API Key。内置 DeepSeek、Claude、OpenAI、通义千问、智谱 GLM 几种预设；其他兼容 OpenAI 接口的服务，选「自定义模型」，填上接口地址和模型名就能用。

- 请求从手机直接发给你选的服务商，费用按服务商的价格结算。
- API Key 只保存在手机上：Android 用系统密钥库加密，iOS 存在钥匙串里；两者都不会进入系统备份，也不会写进 App 导出的备份文件。

## 数据与隐私

- 不需要注册，也没有服务器，词库和学习进度只存在你的手机里。
- 会离开手机的只有两类数据：发给 AI 服务商的导入内容和要讲解的单词；为了播放读音，发给 Google 翻译朗读服务的单词文本。
- 换手机时，在「设置 → 导出备份」导出一个文件，到新手机上「导入备份」即可。

## 常见问题

<details>
<summary><b>要花钱吗？</b></summary>
<br>

App 本身免费开源。导入生词和 AI 讲解按你选的 AI 服务商计费；只用学习、复习和练习，不会产生任何费用。

</details>

<details>
<summary><b>没有网络能用吗？</b></summary>
<br>

学习、复习和练习都能离线进行，没缓存过的单词读音会改用手机自带的语音。导入生词和 AI 讲解需要联网。

</details>

<details>
<summary><b>iPhone 能用吗？</b></summary>
<br>

可以。Releases 里的 IPA 没有签名，需要自己签名后安装；有 Mac 的话也可以从源码编译。

</details>

<details>
<summary><b>新版为什么装不上？</b></summary>
<br>

安装包的签名和手机上的旧版不同时，系统不允许直接覆盖安装。先在旧版里导出备份，卸载后装上新版，再导入备份。

</details>

<details>
<summary><b>可以换学习语言吗？</b></summary>
<br>

可以，在「设置 → 学习语言」里切换，目前支持 9 种语言。

</details>

## 从源码构建

需要 Flutter 3.47（stable）、Android SDK（compileSdk 37）和 JDK 17 及以上；编译 iOS 版还需要 macOS 和 Xcode。

```bash
git clone https://github.com/emovro/ItalianoVivo.git
cd ItalianoVivo
flutter pub get
flutter build apk --release
```

APK 在 `build/app/outputs/flutter-apk/app-release.apk`。

编译未签名的 iOS 包：

```bash
flutter build ios --release --no-codesign
mkdir -p Payload && cp -R build/ios/iphoneos/Runner.app Payload/
zip -qr ItalianoVivo-unsigned.ipa Payload && rm -rf Payload
```

`android/app/build.gradle.kts` 里 release 版默认使用 debug 签名，方便直接编译。正式分发时请换成你自己的签名，签名文件不要提交到仓库。

## 目录

| 路径 | 内容 |
| --- | --- |
| `lib/data/` | 词库、学习进度、AI 请求、提示词和语言定义 |
| `lib/features/` | 学习、复习、词库、导入、统计、设置等页面 |
| `lib/pages/`、`lib/ui/`、`lib/views/`、`lib/widgets/` | 通用页面和界面组件 |
| `plugins/prism_ui/` | 界面组件库 |
| `plugins/dynamic_color/` | 读取 Android 壁纸颜色 |
| `android/`、`ios/` | 原生代码：发音、照片处理、API Key 加密存储 |
| `design/icon/` | App 图标源文件 |
| `docs/assets/` | 本页用到的图片 |

## 参与贡献

遇到问题或有想法，欢迎提交 [Issue](https://github.com/emovro/ItalianoVivo/issues)，也欢迎直接发 Pull Request。

## 许可证与致谢

本项目以 [GPL-3.0](LICENSE) 开源。项目中包含以下第三方作品，各自遵循原有的许可证：

| 作品 | 许可证 | 位置 |
| --- | --- | --- |
| [prism_ui](https://github.com/chen08209/prism_ui) | GPL-3.0 | `plugins/prism_ui` |
| [dynamic_color](https://github.com/material-foundation/flutter-packages/tree/main/packages/dynamic_color)（有改动） | Apache-2.0 | `plugins/dynamic_color` |
| [material_color_utilities](https://github.com/material-foundation/material-color-utilities) | Apache-2.0 | `plugins/prism_ui/lib/hct` |
| Flutter 的 ink_sparkle 着色器 | BSD-3-Clause | `plugins/prism_ui/shaders/ink_sparkle.frag` |
| [Twemoji](https://github.com/twitter/twemoji)（Mozilla 的 [twemoji-colr](https://github.com/mozilla/twemoji-colr) 字体） | CC-BY 4.0 | `assets/fonts/Twemoji.Mozilla.ttf` |
| [Lucide](https://lucide.dev) 图标（部分源自 Feather） | ISC / MIT | `lib/ui/icons`、`plugins/prism_ui/lib/icons` |
| [Tabler Icons](https://tabler.io/icons) | MIT | `lib/ui/icons` |
| Noto Sans SC、Roboto 字体 | SIL OFL 1.1 | `ios/Runner/Fonts` |

<br>

<p align="center"><sub>卷卷的被窝 · 做给每一个在背单词的人</sub></p>
