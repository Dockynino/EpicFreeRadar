// 主页面：四个 Tab —— 发现 / 时间线 / 提醒 / 关于
// 底部导航借鉴 Spotify：深色沉浸底栏、选中态品牌绿图标 + 白色标签、顶部细分隔线。
// 首次启动时先做隐私政策明示同意，未同意前不挂载业务页面、不发起任何网络请求。
import { common } from '@kit.AbilityKit';
import { promptAction, router } from '@kit.ArkUI';
import { DiscoverPage } from './DiscoverPage';
import { TimelinePage } from './TimelinePage';
import { ReminderPage } from './ReminderPage';
import { AboutPage } from './AboutPage';
import { Theme } from '../common/Theme';
import { Store } from '../common/Store';
import { PrivacyConfig } from '../common/PrivacyConfig';

@Entry
@Component
struct Index {
  @State currentIndex: number = 0;
  @State showPrivacyDialog: boolean = false;
  @State privacyChecked: boolean = false;
  @State contentReady: boolean = false;
  private tabsController: TabsController = new TabsController();

  // 左右滑动切换底部栏目：由外层水平手势完成，避免 Tabs 内部 Swiper 抢占页内点击
  private switchTabBySwipe(offsetX: number, offsetY: number): void {
    if (this.showPrivacyDialog || !this.contentReady) {
      return;
    }
    if (Math.abs(offsetX) < 60 || Math.abs(offsetX) < Math.abs(offsetY) * 1.2) {
      return;
    }
    const next: number = this.currentIndex + (offsetX < 0 ? 1 : -1);
    if (next < 0 || next > 3) {
      return;
    }
    this.currentIndex = next;
    this.tabsController.changeIndex(next);
  }

  aboutToAppear(): void {
    Store.waitReady()
      .then(() => Store.isPrivacyAgreed())
      .then((agreed: boolean) => {
        if (agreed) {
          this.contentReady = true;
        } else {
          this.showPrivacyDialog = true;
        }
      })
      .catch(() => {
        this.showPrivacyDialog = true;
      });
  }

  private async agreePrivacy(): Promise<void> {
    if (!this.privacyChecked) {
      promptAction.showToast({ message: '请先阅读并勾选同意隐私政策' });
      return;
    }
    await Store.setPrivacyAgreed(true);
    this.showPrivacyDialog = false;
    this.contentReady = true;
  }

  private rejectPrivacy(): void {
    const context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
    context.terminateSelf();
  }

  @Builder
  privacyDialog() {
    Column() {
      Column() {
        Text('PRIVACY · 隐私与授权')
          .fontSize(10)
          .fontWeight(FontWeight.Bold)
          .fontColor(Theme.ACCENT)
          .width('100%')
        Text('欢迎使用 E宝限免助手')
          .fontSize(20)
          .fontWeight(FontWeight.Bold)
          .fontColor(Theme.TEXT)
          .width('100%')
          .margin({ top: 6 })

        Text(`开发者：${PrivacyConfig.DEVELOPER_NAME}\n\n本应用仅访问 Epic 公开促销接口获取免费游戏信息，不收集账号密码、不上传个人数据；领取记录与提醒偏好只保存在本机。使用本应用前，请阅读并同意《隐私政策》。`)
          .fontSize(12)
          .fontColor(Theme.TEXT_SUB)
          .lineHeight(20)
          .width('100%')
          .margin({ top: 12 })

        Text('阅读完整隐私政策  ›')
          .fontSize(13)
          .fontWeight(FontWeight.Medium)
          .fontColor(Theme.ACCENT)
          .width('100%')
          .margin({ top: 12 })
          .onClick(() => {
            router.pushUrl({ url: 'pages/PrivacyPolicyPage' });
          })

        Row() {
          Column() {
            if (this.privacyChecked) {
              Text('✓')
                .fontSize(12)
                .fontWeight(FontWeight.Bold)
                .fontColor('#0B0E13')
            }
          }
          .width(18)
          .height(18)
          .borderRadius(4)
          .backgroundColor(this.privacyChecked ? Theme.ACCENT : Theme.SURFACE_3)
          .border({ width: 1, color: this.privacyChecked ? Theme.ACCENT : Theme.BORDER })
          .justifyContent(FlexAlign.Center)
          .alignItems(HorizontalAlign.Center)
          .margin({ right: 10 })

          Text('我已阅读并同意《隐私政策》')
            .fontSize(13)
            .fontColor(Theme.TEXT)
        }
        .width('100%')
        .margin({ top: 18, bottom: 18 })
        .onClick(() => {
          this.privacyChecked = !this.privacyChecked;
        })

        Row() {
          Button('不同意并退出')
            .fontSize(13)
            .fontColor(Theme.TEXT_SUB)
            .backgroundColor(Theme.SURFACE_3)
            .layoutWeight(1)
            .height(42)
            .borderRadius(21)
            .onClick(() => this.rejectPrivacy())

          Blank().width(10)

          Button('同意并继续')
            .fontSize(14)
            .fontWeight(FontWeight.Bold)
            .fontColor('#0B0E13')
            .backgroundColor(Theme.ACCENT)
            .layoutWeight(1)
            .height(42)
            .borderRadius(21)
            .onClick(() => this.agreePrivacy())
        }
        .width('100%')
      }
      .width('88%')
      .padding(20)
      .backgroundColor(Theme.SURFACE)
      .border({ width: 0.5, color: Theme.BORDER })
      .borderRadius(18)
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#99000000')
    .justifyContent(FlexAlign.Center)
    .onClick(() => {
      // 阻断点击穿透
    })
  }

  @Builder
  tabBuilder(label: string, glyph: string, index: number) {
    Column() {
      Text(glyph)
        .fontSize(21)
        .fontColor(this.currentIndex === index ? Theme.ACCENT : Theme.TEXT_MUTED)
      Text(label)
        .fontSize(10)
        .fontWeight(this.currentIndex === index ? FontWeight.Bold : FontWeight.Normal)
        .fontColor(this.currentIndex === index ? Theme.TEXT : Theme.TEXT_MUTED)
        .margin({ top: 3 })
      if (this.currentIndex === index) {
        Column()
          .width(18)
          .height(2.5)
          .borderRadius(2)
          .backgroundColor(Theme.ACCENT)
          .margin({ top: 4 })
      }
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
  }

  build() {
    Stack() {
      if (this.contentReady) {
        Tabs({ barPosition: BarPosition.End, index: this.currentIndex, controller: this.tabsController }) {
          TabContent() {
            DiscoverPage()
          }
          .tabBar(this.tabBuilder('发现', '⌕', 0))

          TabContent() {
            TimelinePage()
          }
          .tabBar(this.tabBuilder('时间线', '◷', 1))

          TabContent() {
            ReminderPage()
          }
          .tabBar(this.tabBuilder('提醒', '⚑', 2))

          TabContent() {
            AboutPage()
          }
          .tabBar(this.tabBuilder('关于', 'ⓘ', 3))
        }
        .onChange((index: number) => {
          this.currentIndex = index;
        })
        .width('100%')
        .height('100%')
        .barHeight(62)
        // Tabs 自身不滑动，横滑由外层水平手势切换，保留各页点击与纵向滚动
        .scrollable(false)
        .backgroundColor(Theme.NAV_BG)
        .border({ width: { top: 1 }, color: '#222B36' })
      }

      if (this.showPrivacyDialog) {
        this.privacyDialog()
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Theme.BG)
    .parallelGesture(
      PanGesture({ direction: PanDirection.Horizontal, distance: 30 })
        .onActionEnd((event: GestureEvent) => {
          this.switchTabBySwipe(event.offsetX, event.offsetY);
        })
    )
  }
}
