# 构建 ClipRail 官网

在仓库根目录运行 `scripts/build-website.sh`。生成的 `build/website/` 包含网页和 `files/` 下的 macOS DMG、Mac 源码 ZIP、Windows 便携 ZIP 及 `SHA256SUMS.txt`。校验通过后会清除输出目录里过期的文件。可用下面的命令预览。

```sh
python3 -m http.server 8000 --bind 127.0.0.1 --directory build/website
```

首页推荐 0.2.0，保留 0.1.0 的原下载地址。两个版本共六个文件，均使用 [Mac 发布页](https://github.com/1372484434/ClipRail/releases/tag/v0.2.0) 和 [Windows 发布页](https://github.com/1372484434/ClipRail-Windows/releases/tag/v0.2.0) 的原始文件。脚本优先读取 `CLIPRAIL_RELEASE_DIR` 中的同名文件，其次查找本机已校验的发布副本，缺失时通过 HTTPS 下载。离线构建时，将六个文件按原名放在同一目录，然后运行下面的命令。

```sh
CLIPRAIL_RELEASE_DIR="$HOME/Downloads/ClipRail" scripts/build-website.sh
```

更新版本时，在脚本末尾追加对应的仓库、发布标签、文件名和 SHA-256，并同步网页链接、版本号、测试用例。构建会根据入口脚本的 SHA-256 生成文件名，避免浏览器复用旧脚本。有 Node.js 时也会检查模块语法。指定目录或下载的文件校验失败时，原有网站输出保持不变。

在安装了 Node.js 22 的环境中，运行 `node --test scripts/tests/platform.test.mjs` 可检查系统推荐逻辑、版本一致性、双端下载和中英文指南。用浏览器打开预览页，在中英文之间切换，核对推荐顺序、两个下载地址和安装说明。移动设备与无法识别的系统应并列显示两个版本。
