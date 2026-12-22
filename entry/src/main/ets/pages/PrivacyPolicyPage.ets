// 隐私政策页：优先加载托管的 HTTPS 版本；未配置链接时展示与之一致的本地副本。
import { router } from '@kit.ArkUI';
import { webview } from '@kit.ArkWeb';
import { Theme } from '../common/Theme';
import { PrivacyConfig } from '../common/PrivacyConfig';

@Entry
@Component
struct PrivacyPolicyPage {
  controller: webview.WebviewController = new webview.WebviewController();

  build() {
    Column() {
      Row() {
        Text('‹')
          .fontSize(26)
          .fontColor(Theme.TEXT)
          .width(36)
          .height(36)
          .textAlign(TextAlign.Center)
          .onClick(() => router.back())
        Text('隐私政策')
          .fontSize(17)
          .fontWeight(FontWeight.Bold)
          .fontColor(Theme.TEXT)
          .layoutWeight(1)
          .textAlign(TextAlign.Center)
        Blank().width(36)
      }
      .width('100%')
      .height(52)
      .padding({ left: 8, right: 8 })
      .backgroundColor(Theme.NAV_BG)
      .border({ width: { bottom: 0.5 }, color: Theme.BORDER })

      if (PrivacyConfig.PRIVACY_POLICY_URL !== '') {
        Web({ src: PrivacyConfig.PRIVACY_POLICY_URL, controller: this.controller })
          .width('100%')
          .layoutWeight(1)
          .backgroundColor(Theme.BG)
      } else {
        Web({ src: $rawfile('privacy_policy.html'), controller: this.controller })
          .width('100%')
          .layoutWeight(1)
          .backgroundColor(Theme.BG)
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Theme.BG)
  }
}
