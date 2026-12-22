#!/usr/bin/env python3
"""生成可公开分发的干净源码包 site/download/EpicFreeRadar-source.zip。

排除私钥/证书/Profile、构建产物与依赖目录，并将 build-profile.json5 中的
本机自动签名配置置空，让接收者使用 DevEco Studio 自动签名即可编译安装。
"""
import re
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / 'site/download/EpicFreeRadar-source.zip'
EXCLUDE_DIRS = {'signing', 'build', 'oh_modules', 'node_modules', '.hvigor', '.idea', '.git', 'site', 'screenshots', 'release_assets', 'preview_assets'}
EXCLUDE_FILES = {'local.properties'}

INSTALL_TXT = """E宝限免助手 · HarmonyOS 侧载说明
==================================

本压缩包已剔除作者本机的私钥、证书、调试 Profile 与构建缓存。
安装时必须用你自己的华为账号（建议实名，免费）签发调试证书并对应用签名；
签名在本机完成，不依赖作者账号或设备。

通用准备
- HarmonyOS 6.0.1 (API 21) 及以上真机
- 设置 -> 关于本机 -> 连点「软件版本」7 次开启开发者模式
- 设置 -> 系统 -> 开发者选项 -> 打开 USB 调试或无线调试
- 登录华为账号并建议完成实名认证（未实名调试证书通常仅 14 天有效）

方式一：轻启·安装器（首次借电脑装好轻启，之后手机自助）
1. 从 https://github.com/thx853068675-dev/quietstart/releases
   下载最新轻启安装器 HAP / 电脑整合包，用方式二的小白调试助手或
   HoKit（https://github.com/yabi-zzh/HoKit/releases）将轻启装进手机。
2. 手机打开轻启，登录华为开发者账号并授权。
3. 从项目落地页下载 EpicFreeRadar-unsigned.hap 传到手机，
   在轻启中选中该文件一键安装；后续更新与重签续期也在轻启里完成。

方式二：小白调试助手（图形化自动签名，无需 DevEco）
1. 从 https://github.com/likuai2010/auto-installer/releases 下载
   Windows / macOS / Linux 版；无电脑时也可用另一台安卓手机装其 APK 作中转。
2. 点「登录账号」，浏览器完成华为账号登录并点「允许」，确认选用有效调试证书。
3. 填无线调试的 IP / 端口（或走 USB 连接），手机弹窗点「始终允许使用本机调试」。
4. 「选择文件」选中 EpicFreeRadar-unsigned.hap，点「开始调试」，
   等待签名与安装全部完成。

方式三：DevEco Studio 自动签名编译
1. 解压本压缩包，用 DevEco Studio 6.0.1 打开 EpicFreeRadar 目录。
2. 手机连上电脑并允许 USB 调试；DevEco 登录华为账号。
3. File -> Project Structure -> Project -> Signing Configs，
   勾选「Automatically generate signature」。
4. 点击工具栏 Run（▶），或 Build -> Build Hap(s)/APP(s) -> Build Hap(s)，
   然后在终端执行：
   hdc install -r entry/build/default/outputs/default/entry-default-signed.hap

若提示 9568322 signature verification failed 或 FAILED_SIGNATURE：
   说明尚未用自己的调试证书重签。确认工具已登录华为账号、
   开发者模式与调试连接已开启，重新签名安装一次即可。

覆盖安装提示签名不一致：
   不同签名证书被视为不同应用，先执行
   hdc uninstall com.epicfreeradar.app 卸载旧版再安装（会清除本机数据）。

完整图文指南：https://dockynino.github.io/EpicFreeRadar/#sideload
隐私政策：https://dockynino.github.io/EpicFreeRadar/privacy/index.html
非 Epic Games 官方产品，与 Epic Games 无关联。
"""


def main() -> None:
    OUT.parent.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(OUT, 'w', zipfile.ZIP_DEFLATED, compresslevel=9) as z:
        for path in sorted(ROOT.rglob('*')):
            rel = path.relative_to(ROOT)
            if any(part in EXCLUDE_DIRS for part in rel.parts) or path.name in EXCLUDE_FILES:
                continue
            if path.is_file():
                if rel.as_posix() == 'build-profile.json5':
                    # build-profile.json5 是 JSON5（可含尾逗号），按文本块清除本机签名配置
                    content = path.read_text(encoding='utf-8')
                    content, n = re.subn(r'"signingConfigs"\s*:\s*\[.*?\]', '"signingConfigs": []',
                                         content, count=1, flags=re.S)
                    assert n == 1, '未找到 signingConfigs 块'
                    content = re.sub(r'^\s*"signingConfig"\s*:\s*"[^"]*",?\s*\n', '', content, flags=re.M)
                    assert 'keyPassword' not in content and 'storePassword' not in content
                    z.writestr('EpicFreeRadar/build-profile.json5', content)
                else:
                    z.write(path, 'EpicFreeRadar/' + rel.as_posix())
        z.writestr('EpicFreeRadar/INSTALL.txt', INSTALL_TXT)

    # 安全检查：压缩包内不得出现任何签名私钥/证书/Profile
    with zipfile.ZipFile(OUT) as z:
        bad = [n for n in z.namelist() if n.endswith(('.p12', '.cer', '.p7b')) or '/signing/' in n]
        assert not bad, f'检测到敏感文件: {bad}'
        cfg = z.read('EpicFreeRadar/build-profile.json5').decode('utf-8')
        assert 'keyPassword' not in cfg and 'storePassword' not in cfg
        print(f'已生成 {OUT.name}：{len(z.namelist())} 个文件，{OUT.stat().st_size:,} 字节')
        print('敏感文件检查通过，signingConfigs 已清空')


if __name__ == '__main__':
    main()
