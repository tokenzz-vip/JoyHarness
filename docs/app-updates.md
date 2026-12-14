# 应用更新

JoyHarness 使用 SwiftPM 固定版本的 Sparkle 2.10.1，提供与 RcHarness 一致的原生检查、下载、签名校验和重启安装流程。应用不会静默安装更新；开启「自动检查更新」后，Sparkle 定期检查新版本，安装仍由用户确认。

## 用户行为

点击「设置」版本区的「检查更新」后，Sparkle 会显示检查结果。展示版本按数字分段比较，例如 `0.2.10` 高于 `0.2.9`。相同数字版本按 `alpha.1 < beta.1 < beta.2 < beta.10 < rc.1 < 正式版` 排序。相同展示版本即使构建号更高也不提示升级，避免本机构建号与 CI 运行编号混用导致误报。「版本历史」直接打开 GitHub Releases。

「自动检查更新」默认关闭，开关直接读写 Sparkle 的偏好。Sparkle 启动成功后「检查更新」才可用。更新失败详情只写入 `vip.tokenzz.joyharness` 的 `settings` 分类日志，不占用主面板操作提示。

「包含预发布版」默认关闭，选择保存在本机的 `JoyHarness.includesPrereleases`。它独立于自动检查偏好，从下次手动或自动检查起生效。关闭后仍会收到比当前预发布版更新的正式版，包括同一数字版本的正式版。

## 更新源

当前安装包和更新源分别提供 Apple Silicon 与 Intel 版本：

```text
https://github.com/tokenzz-vip/JoyHarness/releases/latest/download/appcast-arm64.xml

https://github.com/tokenzz-vip/JoyHarness/releases/latest/download/appcast-x86_64.xml
```

每个架构的 appcast 都指向同一 Release 中对应架构的带版本 DMG。README 中的固定 DMG 地址与带版本号 DMG 内容相同，方便首次安装；Sparkle 使用带版本地址，确保更新源和安装包一致。

[GitHub 的 latest 入口](https://docs.github.com/en/rest/releases/releases#get-the-latest-release)只提供正式版。勾选「包含预发布版」后，应用会先查询 GitHub Releases 的最近 100 条记录，忽略草稿和缺少对应架构 appcast 的条目。只有当版本最高的候选是预发布版时，才从该标签的固定下载地址读取 appcast，允许 Sparkle 的 [`prerelease` 频道](https://sparkle-project.org/documentation/publishing/#channels)。其他情况（包括查询失败或限流）沿用正式版入口。发布列表仅用于定位更新源，更新源和安装包仍由 Sparkle 校验签名。

## 签名密钥

Tokenzz 的 RcHarness 与 JoyHarness 共用一把 Sparkle Ed25519 签名密钥，避免多应用部署多份同等权限的长期私钥。公钥写在 `SUPublicEDKey`，应用要求更新源和更新包均通过 Ed25519 校验。本机私钥保存在登录钥匙串，生成工具使用的账户为 `vip.tokenzz.rcharness`。

首次导出到其他机器或 GitHub Actions 时，使用 Sparkle 自带的 `generate_keys` 工具：

```bash
.build/artifacts/sparkle/Sparkle/bin/generate_keys \
  --account vip.tokenzz.rcharness \
  -x "$RUNNER_TEMP/sparkle-private-key"
gh secret set SPARKLE_PRIVATE_KEY --repo tokenzz-vip/JoyHarness \
  < "$RUNNER_TEMP/sparkle-private-key"
rm -f "$RUNNER_TEMP/sparkle-private-key"
```

私钥不要提交到仓库、写入文档或输出到终端日志。需要轮换密钥时，先同时更新 JoyHarness 与 RcHarness 的 `SUPublicEDKey`，再更新仓库 secret 并发布新版本；旧应用只能验证旧公钥。

## 发布流程

Release 工作流在最终 DMG 完成 Developer ID 签名、Apple 公证和 stapling 后运行 `scripts/generate_update_feed.sh`。脚本从 DMG 读取应用元数据，生成全量更新项，写入 Ed25519 签名，再校验：

- appcast 文件名与应用内的固定更新地址一致；
- 展示版本与 Release 标签一致，预发布版还须匹配 `prerelease` 频道和包内的 `JoyHarnessPrerelease` 后缀。
- 构建号、最低系统版本和下载大小来自实际交付的 DMG；
- 更新 URL 与本 Release 的具体 DMG 一致；
- appcast 与更新包的 Ed25519 签名有效。

发布附件包括两个架构各自的带版本 DMG、固定名称 DMG、`appcast-arm64.xml`、`appcast-x86_64.xml` 和 `SHA256SUMS`。构建脚本把 Sparkle framework、XPC 服务和 Updater 辅助程序嵌入应用，裁剪为目标架构，并由内到外使用同一次 Developer ID 身份重新签名。应用和更新包最低支持 macOS 14。
