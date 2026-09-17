# 一笺 · 首次发布核对（2026-09-17）

功能层面已接近 v1.0：离线诗库、全文阅读与搜索、集合筛选、收藏及备份、原生设置、桌面自动轮换与交互。正文注记和长诗排版保留。

## 当前尚未完成

- 胭脂/赭金在实际小组件或 App 中切换验证；已调整文字刷新身份，不能把渲染预览当作问题已解决的证据。Mac 锁屏，待用户解锁及确认问题发生位置。
- 实际桌面小/中/大尺寸的详情跳转、字体和颜色设置；真实关闭 App 自动轮换此前通过，后续需要最终发布包回归。
- 正式 Bundle ID、开发者团队和分发签名；当前 com.example.yijian 与 ad-hoc 仅供本机预览。
- 代码整体许可证与作者信息；第三方诗库 MIT 许可及来源已随包提供。
- 隐私政策、App Store 数据隐私申报与所用 API 的隐私清单审核；当前使用本机 UserDefaults 与用户所选收藏备份文件，无分析 SDK。
- 商店说明、支持联系方式及网页、截图和 App Store Connect 上传/验证/送审。
- 在另一台 Mac 安装、首次添加小组件、升级保留收藏与备份恢复的体验检查。

## 两种分发方式

App Store：先配置正式签名并归档，完成隐私资料和截图，再提交验证与审核。中国画不是当前版本发布的前提，可作为 v2 更新。

直接分发安装包：需要 Developer ID 分发签名与 Apple 公证，当前本机 ad-hoc 预览不能当作正式分发包。

依据：
- [Apple 分发签名](https://developer.apple.com/documentation/xcode/creating-distribution-signed-code-for-the-mac/)
- [Apple 提交资料](https://developer.apple.com/app-store/submitting/)
- [App 隐私](https://developer.apple.com/help/app-store-connect/manage-app-information/manage-app-privacy)
- [商店截图](https://developer.apple.com/help/app-store-connect/manage-app-information/upload-app-previews-and-screenshots)
- [Developer ID](https://developer.apple.com/developer-id/)
