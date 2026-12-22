// 关于页：合规说明 + 数据来源边界。提醒配置已移到「提醒」栏目。
import { common, Want } from '@kit.AbilityKit';
import { router } from '@kit.ArkUI';
import { Theme } from '../common/Theme';
import { PrivacyConfig } from '../common/PrivacyConfig';

@Component
export struct AboutPage {
  private openBeianSite(): void {
    const context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
    const want: Want = {
      action: 'ohos.want.action.viewData',
      entities: ['entity.system.browsable'],
      uri: PrivacyConfig.BEIAN_URL
    };
    context.startAbility(want).catch(() => {});
  }
  @Builder
  section(title: string, content: string) {
    Column() {
      Text(title)
        .fontSize(15)
        .fontWeight(FontWeight.Bold)
        .fontColor(Theme.TEXT)
        .width('100%')
      Text(content)
        .fontSize(12)
        .fontColor(Theme.TEXT_SUB)
        .lineHeight(20)
        .width('100%')
        .margin({ top: 8 })
    }
    .width('100%')
    .padding(16)
    .backgroundColor(Theme.SURFACE)
    .border({ width: 0.5, color: Theme.BORDER })
    .borderRadius(14)
    .margin({ bottom: 12 })
  }

  build() {
    Column() {
      Column() {
        Text('ABOUT · 关于与隐私')
          .fontSize(10)
          .fontWeight(FontWeight.Bold)
          .fontColor(Theme.ACCENT)
        Text('关于与隐私')
          .fontSize(28)
          .fontWeight(FontWeight.Bold)
          .fontColor(Theme.TEXT)
          .margin({ top: 6 })
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
      .padding({ left: 20, right: 20, top: 20, bottom: 16 })
      .linearGradient({
        angle: 180,
        colors: [[0.0, 0xFF183A30], [0.65, 0xFF101A1F], [1.0, 0xFF0B0E13]]
      })

      Scroll() {
        Column() {
          // App logo 样式：透明底启动图标叠深色底（与桌面图标同色）+ 字标
          Row() {
            Image($r('app.media.startIcon'))
              .width(78)
              .height(78)
              .backgroundColor('#0E1118')
              .borderRadius(18)
              .clip(true)
            Column() {
              Text('E宝限免助手')
                .fontSize(21)
                .fontWeight(FontWeight.Bold)
                .fontColor(Theme.TEXT)
              Text('v1.0.0')
                .fontSize(11)
                .fontColor(Theme.TEXT_MUTED)
                .margin({ top: 6 })
            }
            .alignItems(HorizontalAlign.Start)
            .margin({ left: 16 })
          }
          .width('100%')
          .padding(16)
          .backgroundColor(Theme.SURFACE)
          .border({ width: 0.5, color: Theme.BORDER })
          .borderRadius(16)
          .margin({ bottom: 14 })

          Row() {
            Text('⚑')
              .fontSize(20)
              .fontColor(Theme.WARN)
              .margin({ right: 10 })
            Column() {
              Text('提醒在「提醒」栏目里配置')
                .fontSize(14)
                .fontWeight(FontWeight.Bold)
                .fontColor(Theme.WARN)
              Text('可自选提醒方式、提醒内容、频率与到期提前量，并实时预览通知文案')
                .fontSize(11)
                .fontColor(Theme.TEXT_SUB)
                .margin({ top: 4 })
            }
            .layoutWeight(1)
            .alignItems(HorizontalAlign.Start)
          }
          .width('100%')
          .padding(16)
          .backgroundColor(Theme.WARN_SOFT)
          .borderRadius(14)
          .margin({ bottom: 14 })

          // 用 Button 承载可点击卡片：Scroll 内普通 Row.onClick 会被滚动手势竞争拦截
          Button() {
            Row() {
              Column() {
                Text('隐私政策')
                  .fontSize(14)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(Theme.TEXT)
                Text(`开发者：${PrivacyConfig.DEVELOPER_NAME} · 点击查看完整隐私政策`)
                  .fontSize(11)
                  .fontColor(Theme.TEXT_SUB)
                  .margin({ top: 4 })
              }
              .layoutWeight(1)
              .alignItems(HorizontalAlign.Start)
              Text('›')
                .fontSize(20)
                .fontColor(Theme.ACCENT)
            }
            .width('100%')
          }
          .width('100%')
          .padding(16)
          .backgroundColor(Theme.SURFACE)
          .border({ width: 0.5, color: Theme.BORDER })
          .borderRadius(14)
          .margin({ bottom: 14 })
          .onClick(() => {
            router.pushUrl({ url: 'pages/PrivacyPolicyPage' });
          })

          if (PrivacyConfig.BEIAN_NO !== '') {
            Button() {
              Column() {
                Text(PrivacyConfig.BEIAN_NO)
                  .fontSize(12)
                  .fontColor(Theme.TEXT_SUB)
                  .width('100%')
                Text('点击前往工信部备案管理系统核对  ›')
                  .fontSize(11)
                  .fontColor(Theme.ACCENT)
                  .width('100%')
                  .margin({ top: 4 })
              }
              .width('100%')
            }
              .width('100%')
            .padding(14)
            .backgroundColor(Theme.SURFACE)
            .border({ width: 0.5, color: Theme.BORDER })
            .borderRadius(14)
            .margin({ bottom: 14 })
            .onClick(() => this.openBeianSite())
          }

          this.section('领取时限与轮换',
            '常规周免每周四 16:00 UTC（北京时间周五 00:00）轮换，领取窗口约 7 天；节日档（如 12 月的 15 天免费）改为每日 00:00 轮换，每款仅 24 小时可领，错过不补。App 按窗口时长自动分档，24 小时内的当日限免会置顶并显示实时倒计时。');

          this.section('历史免费档案',
            'Epic 公开接口不提供历史免费清单。因此 App 内置了一份公开社区维护的历史赠送日期档案（2018 年至今，按档期推算窗口时长），首次启动即导入，安装后立刻能看到历史时间线；此后每次打开发现页，还会把看到的真实促销窗口追加进档案，用得越久越准确。时间线里标「历史限免」的条目来自历史清单，标「本机记录」的来自本 App 运行时抓取，两者与已领取状态分别用节点、标签、底色区分。历史限免条目也可以补记为已领取。');

          this.section('这个 App 做什么',
            '通过 Epic 官方公开的促销接口，发现每周免费游戏，在你设定的时间提醒你，并帮你记录「我已领取」的时间。领取动作本身在 Epic 官方页面完成。');

          this.section('这个 App 不做什么',
            '不保存你的 Epic 账号、密码、Cookie 或 Token；不自动登录；不自动下单；不使用任何非公开的领取接口；不破解验证码；不为多个账号批量代领。');

          this.section('为什么要这样设计',
            'Epic 服务条款禁止使用机器人自动化使用许可产品，违规可能导致账号被暂停或永久终止。把领取的主导权留在你自己的官方页面会话里，是对你账号最安全的做法。');

          this.section('数据来源与准确性',
            '实时免费列表来自 Epic 公开促销接口；安装前的历史时间线来自公开社区赠送日期清单（josephmate/EpicFreeGamesList，并与 NerdZap 历史页交叉核对），窗口时长按档期推算，属参考信息而非官方精确窗口。领取时间线是你手动确认的本地记录，并非 Epic 官方回执。若需核对是否入库，请登录 Epic 账户查看库（Library）。该社区仓库未提供 LICENSE 文件，内置数据仅使用游戏名与赠送日期这类事实性信息；若用于商用上架，建议自行核实授权或改用官方渠道。');

          this.section('封面与居中裁剪',
            '封面取 Epic 官方横版主视觉。App 内所有卡片封面（发现页各档期卡片、时间线各状态卡片）统一由 CoverImage 组件渲染，尺寸规范也集中在该组件：保持宽高比缩放填满卡片，再从中心等量裁掉溢出部分，让游戏主体始终留在画面中央；同时裁剪到圆角范围并保留深色占位，官方图加载失败时不会出现破图或白块。历史限免只有游戏名与赠送日期，没有官方封面，由组件统一显示游戏名标题占位，不编造或错配图片。');

          this.section('Logo 与 FREE 字标',
            'Logo 以最初的雷达设计稿为基础：渐隐扫描扇形、三道同心环、十字准线、四方位刻度与青绿/橙信号点，深色渐变底。中心放置掌上游戏机——青绿细线描边的圆角机身、深蓝屏幕与扫描线、左侧 D-pad、橙/白双按钮、底部 Start/Select，与雷达同一套细线语言，一眼可辨是游戏机。FREE 改为徽章式环形铭文，沿雷达最外侧环绕：五组 FREE 等距排布（在初版四组环绕的基础上增加一组，样式规则完全一致），字体高度为圆环距离的一半，字本身离最外环也是一半，下半圈逆序翻转保证正读，青绿低对比细体，配组间分隔点与内外两道徽章细线，低调地包住雷达而不抢中心。字标与图形均为自绘，未使用 Epic Games 商标或官方素材，符合「非官方产品」声明。');

          this.section('Logo 出现位置与适配',
            'Logo 会出现在桌面与应用抽屉图标、最近任务与设置应用列表、通知栏小图标、本 App 关于页、启动页与服务卡片、应用市场与分享素材，以及浏览器预览。分层图标（背景 + 前景 + 启动图标）由系统按设备遮罩自动裁成圆角方形或圆形；通知栏已提供 128×128 纯白镂空小图标，由系统按主题着色；启动窗口改为与图标同色的深色背景 #0E1118 加透明底 256×256 启动图标；关于页字标、预览与演示页、96/64/48/32px 多尺寸也均已适配。仍待补齐或验证：服务卡片与应用市场宣传截图、平板/折叠屏等逐设备实机效果，以及真机桌面与通知栏的实际着色（已完成华为账号自动签名与真机安装验证）。完整清单见 README 与 logo_scenarios.png 场景适配板。');

          this.section('隐私与开发者信息',
            `开发者：${PrivacyConfig.DEVELOPER_NAME}。反馈渠道：本项目 GitHub Issues。本应用仅请求 Epic 公开促销接口获取限免信息，不收集账号密码、不上传个人数据；所有领取记录与提醒偏好仅保存在本机数据库中，卸载应用即删除全部本地数据。完整说明见上方「隐私政策」（生效日期：${PrivacyConfig.POLICY_EFFECTIVE_DATE}）。`);

          Text('E宝限免助手 v1.0.0\n非 Epic Games 官方产品，与 Epic Games 无关联。')
            .fontSize(11)
            .fontColor(Theme.TEXT_MUTED)
            .textAlign(TextAlign.Center)
            .width('100%')
            .margin({ top: 16, bottom: 30 })
        }
        .width('100%')
        .padding({ left: 16, right: 16 })
      }
      .width('100%')
      .layoutWeight(1)
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Theme.BG)
  }
}
