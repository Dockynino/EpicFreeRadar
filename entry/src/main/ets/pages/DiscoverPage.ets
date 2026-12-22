// 发现页：按领取时限分级展示，一键跳转官方页面领取。
import { FreeGame, ReminderSettings } from '../common/Model';
import { EpicApi } from '../common/EpicApi';
import { Store } from '../common/Store';
import { CoverImage, COVER_CARD_HEIGHT, COVER_CARD_RADIUS } from '../common/CoverImage';
import { Theme } from '../common/Theme';
import { common, Want } from '@kit.AbilityKit';

@Component
export struct DiscoverPage {
  @State games: FreeGame[] = [];
  @State claimedIds: string[] = [];
  @State isLoading: boolean = true;
  @State isRefreshing: boolean = false;
  @State errorText: string = '';
  @State lastUpdated: number = 0;
  @State showUpcoming: boolean = true;
  @State showInAppHint: boolean = false;
  @State inAppHintText: string = '';
  @State now: number = Date.now();
  private timer: number = -1;
  private context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;

  aboutToAppear(): void {
    this.loadData(false);
    // 前台每 30 秒刷新倒计时；到期条目自动移出，预告到点自动重新拉取
    this.timer = setInterval((): void => {
      this.tick();
    }, 30000);
  }

  aboutToDisappear(): void {
    if (this.timer !== -1) {
      clearInterval(this.timer);
      this.timer = -1;
    }
  }

  private tick(): void {
    this.now = Date.now();
    let needReload: boolean = false;
    for (const item of this.games) {
      if (item.isUpcoming && item.startDate <= this.now) {
        needReload = true;
      }
    }
    if (needReload) {
      this.loadData(false);
      return;
    }
    const kept: FreeGame[] = [];
    for (const item of this.games) {
      if (item.endDate > this.now) {
        kept.push(item);
      }
    }
    if (kept.length !== this.games.length) {
      this.games = kept;
    }
  }

  private async loadData(force: boolean): Promise<void> {
    if (force) {
      this.isRefreshing = true;
    } else {
      this.isLoading = true;
    }
    this.errorText = '';
    try {
      const list: FreeGame[] = await EpicApi.fetchFreeGames();
      this.games = list;
      this.now = Date.now();
      this.lastUpdated = this.now;
      // 把看到的促销窗口存入本地档案，逐步积累历史免费游戏
      await Store.waitReady();
      await Store.saveHistory(list);
      const all = await Store.listAll();
      this.claimedIds = all.map((item) => item.id);
      // 应用内提示条：由「提醒」栏目里的提醒方式决定
      const settings: ReminderSettings = await Store.getSettings();
      if (settings.enabled && (settings.channel === 'inapp' || settings.channel === 'both')) {
        const dailyCount: number = this.dailyGames().length;
        const weeklyCount: number = this.weeklyGames().length;
        this.inAppHintText = dailyCount > 0
          ? `今日有 ${dailyCount} 款 24 小时限免，错过不再补领`
          : `本周有 ${weeklyCount} 款免费游戏可领取`;
        this.showInAppHint = true;
      }
    } catch (error) {
      const err = error as Error;
      this.errorText = err.message;
    } finally {
      this.isLoading = false;
      this.isRefreshing = false;
    }
  }

  private officialUrl(game: FreeGame): string {
    // 神秘游戏还没有正式商品页，统一跳到官方免费游戏页
    if (game.slug === '' || game.slug === '[]' || game.slug.startsWith('holidaysale-')) {
      return 'https://store.epicgames.com/zh-CN/free-games';
    }
    return `https://store.epicgames.com/zh-CN/p/${game.slug}`;
  }

  private openOfficialPage(game: FreeGame): void {
    const want: Want = {
      action: 'ohos.want.action.viewData',
      entities: ['entity.system.browsable'],
      uri: this.officialUrl(game)
    };
    this.context.startAbility(want).catch(() => {
      this.errorText = '无法打开浏览器，请检查系统是否安装了浏览器';
    });
  }

  private async confirmClaimed(game: FreeGame): Promise<void> {
    try {
      await Store.markClaimed({
        id: game.id,
        title: game.title,
        imageUrl: game.imageUrl,
        slug: game.slug,
        claimedAt: Date.now(),
        source: 'manual-confirm'
      });
      this.claimedIds = [...this.claimedIds, game.id];
    } catch (error) {
      this.errorText = '记录失败，请重试';
    }
  }

  private dailyGames(): FreeGame[] {
    return this.games.filter((game: FreeGame) => game.isFreeNow && game.isDailyLimited && game.endDate > this.now);
  }

  private weeklyGames(): FreeGame[] {
    return this.games.filter((game: FreeGame) => game.isFreeNow && !game.isDailyLimited && game.endDate > this.now);
  }

  private upcomingGames(): FreeGame[] {
    return this.games.filter((game: FreeGame) => game.isUpcoming);
  }

  private twoDigits(value: number): string {
    return value < 10 ? `0${value}` : `${value}`;
  }

  /** 精确到时分的本地时间（设备时区，国内为北京时间） */
  private formatClock(ts: number): string {
    const date: Date = new Date(ts);
    return `${date.getMonth() + 1}月${date.getDate()}日 ${this.twoDigits(date.getHours())}:${this.twoDigits(date.getMinutes())}`;
  }

  private remainingMs(game: FreeGame): number {
    return game.endDate - this.now;
  }

  /** 剩余时长倒计时文案 */
  private formatCountdown(game: FreeGame): string {
    const left: number = this.remainingMs(game);
    if (left <= 0) {
      return '已结束';
    }
    const totalMinutes: number = Math.floor(left / 60000);
    const hours: number = Math.floor(totalMinutes / 60);
    const minutes: number = totalMinutes % 60;
    if (hours >= 24) {
      const days: number = Math.floor(hours / 24);
      return `剩 ${days} 天 ${hours % 24} 小时`;
    }
    if (hours >= 1) {
      return `剩 ${hours} 小时 ${minutes} 分`;
    }
    return `仅剩 ${minutes} 分`;
  }

  private isEndingSoon(game: FreeGame): boolean {
    const left: number = this.remainingMs(game);
    return left > 0 && left <= 6 * 3600000;
  }

  private badgeText(game: FreeGame): string {
    if (game.isUpcoming) {
      return '即将免费';
    }
    if (game.isDailyLimited) {
      return this.isEndingSoon(game) ? '即将结束' : '今日限免';
    }
    return '本周免费';
  }

  private badgeColor(game: FreeGame): string {
    if (game.isUpcoming) {
      return Theme.INFO_SOFT;
    }
    if (game.isDailyLimited) {
      return this.isEndingSoon(game) ? Theme.DANGER_SOFT : Theme.WARN_SOFT;
    }
    return Theme.ACCENT_SOFT;
  }

  private badgeTextColor(game: FreeGame): string {
    if (game.isUpcoming) {
      return Theme.INFO;
    }
    if (game.isDailyLimited) {
      return this.isEndingSoon(game) ? Theme.DANGER : Theme.WARN;
    }
    return Theme.ACCENT;
  }

  /** 时限主文案：可领取显示截止时刻，预告显示开始时刻 */
  private deadlineText(game: FreeGame): string {
    if (game.isUpcoming) {
      return `${this.formatClock(game.startDate)} 开始`;
    }
    return `领取截止 ${this.formatClock(game.endDate)}`;
  }

  /** 时限副文案：倒计时 + 窗口长度 */
  private windowText(game: FreeGame): string {
    const hoursText: string = game.windowHours <= 24.5
      ? `${Math.round(game.windowHours)} 小时限时`
      : `${Math.round(game.windowHours / 24)} 天窗口`;
    if (game.isUpcoming) {
      return `${hoursText} · ${this.formatClock(game.endDate)} 截止`;
    }
    return `${this.formatCountdown(game)} · ${hoursText}`;
  }

  @Builder
  gameCard(game: FreeGame) {
    Column() {
      Stack({ alignContent: Alignment.TopStart }) {
        // 封面统一走 CoverImage：居中裁剪 + 圆角裁剪 + 深色占位
        CoverImage({
          url: game.imageUrl,
          coverHeight: COVER_CARD_HEIGHT,
          radius: COVER_CARD_RADIUS,
          topOnly: true,
          placeholderTitle: game.title
        })

        Row() {
          Text(this.badgeText(game))
            .fontSize(11)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.badgeTextColor(game))
            .backgroundColor(this.badgeColor(game))
            .padding({ left: 10, right: 10, top: 5, bottom: 5 })
            .borderRadius(14)
        }
        .margin({ left: 12, top: 12 })
      }

      Column() {
        Text(game.title)
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .fontColor(Theme.TEXT)
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')

        Text(this.deadlineText(game))
          .fontSize(13)
          .fontColor(Theme.TEXT_SUB)
          .margin({ top: 8 })

        Text(this.windowText(game))
          .fontSize(12)
          .fontColor(game.isDailyLimited && !game.isUpcoming ? Theme.WARN : Theme.TEXT_MUTED)
          .margin({ top: 3 })

        if (game.isUpcoming) {
          Text('开始前无法领取，到点后会自动移入可领取列表')
            .fontSize(11)
            .fontColor(Theme.TEXT_MUTED)
            .margin({ top: 6 })
        }

        Row() {
          Button('前往官方页面领取')
            .fontSize(13)
            .fontWeight(FontWeight.Bold)
            .backgroundColor(Theme.ACCENT)
            .fontColor('#0B0E13')
            .layoutWeight(1)
            .height(40)
            .borderRadius(20)
            .onClick(() => this.openOfficialPage(game))

          Blank().width(10)

          Button(this.claimedIds.includes(game.id) ? '✓ 已记录' : '我已领取')
            .fontSize(12)
            .fontWeight(FontWeight.Medium)
            .backgroundColor(this.claimedIds.includes(game.id) ? Theme.ACCENT_SOFT : Theme.SURFACE_3)
            .fontColor(this.claimedIds.includes(game.id) ? Theme.ACCENT : Theme.TEXT)
            .height(40)
            .borderRadius(20)
            .enabled(!this.claimedIds.includes(game.id))
            .onClick(() => this.confirmClaimed(game))
        }
        .width('100%')
        .margin({ top: 14 })
      }
      .padding({ left: 14, right: 14, top: 14, bottom: 16 })
      .alignItems(HorizontalAlign.Start)
    }
    .backgroundColor(Theme.SURFACE)
    .borderRadius(16)
    .border({ width: game.isDailyLimited ? 1 : 0.5,
      color: game.isDailyLimited ? '#5C3A23' : Theme.BORDER })
    .width('100%')
    .margin({ bottom: 12 })
  }

  @Builder
  sectionHead(title: string, subtitle: string, color: string) {
    Row() {
      Column() {
        Text(title)
          .fontSize(20)
          .fontWeight(FontWeight.Bold)
          .fontColor(color)
          .width('100%')
        if (subtitle !== '') {
          Text(subtitle)
            .fontSize(11)
            .fontColor(color === Theme.DANGER ? '#D8A0A0' : Theme.TEXT_MUTED)
            .width('100%')
            .margin({ top: 4 })
        }
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
    .margin({ top: 22, bottom: 12 })
  }

  build() {
    Column() {
      // Spotify 式氛围头部：渐变 + 大字重标题 + 状态统计
      Column() {
        Row() {
          Column() {
            Text('●  LIVE · EPIC 免费游戏')
              .fontSize(10)
              .fontWeight(FontWeight.Bold)
              .fontColor(Theme.ACCENT)
            Text('E宝限免助手')
              .fontSize(30)
              .fontWeight(FontWeight.Bold)
              .fontColor(Theme.TEXT)
              .margin({ top: 6 })
            Text('按领取时限分级 · 提醒与领取记录')
              .fontSize(12)
              .fontColor(Theme.TEXT_SUB)
              .margin({ top: 3 })
          }
          .layoutWeight(1)
          .alignItems(HorizontalAlign.Start)

          Button() {
            Text('↻')
              .fontSize(20)
              .fontColor(Theme.TEXT)
          }
          .width(38)
          .height(38)
          .borderRadius(19)
          .backgroundColor('#26FFFFFF')
          .onClick(() => this.loadData(true))
        }
        .width('100%')

        Row() {
          Row() {
            Text(`${this.dailyGames().length}`)
              .fontSize(13)
              .fontWeight(FontWeight.Bold)
              .fontColor(Theme.ACCENT)
            Text(' 今日限免').fontSize(11).fontColor(Theme.TEXT_SUB)
          }
          .padding({ left: 10, right: 10, top: 5, bottom: 5 })
          .backgroundColor('#25FFFFFF').borderRadius(14).margin({ right: 8 })

          Row() {
            Text(`${this.weeklyGames().length}`)
              .fontSize(13)
              .fontWeight(FontWeight.Bold)
              .fontColor(Theme.TEXT)
            Text(' 本周免费').fontSize(11).fontColor(Theme.TEXT_SUB)
          }
          .padding({ left: 10, right: 10, top: 5, bottom: 5 })
          .backgroundColor('#25FFFFFF').borderRadius(14).margin({ right: 8 })

          Row() {
            Text(`${this.upcomingGames().length}`)
              .fontSize(13)
              .fontWeight(FontWeight.Bold)
              .fontColor(Theme.TEXT)
            Text(' 即将免费').fontSize(11).fontColor(Theme.TEXT_SUB)
          }
          .padding({ left: 10, right: 10, top: 5, bottom: 5 })
          .backgroundColor('#25FFFFFF').borderRadius(14)
        }
        .width('100%')
        .margin({ top: 14 })
      }
      .width('100%')
      .padding({ left: 20, right: 20, top: 20, bottom: 18 })
      .linearGradient({
        angle: 180,
        colors: [[0.0, 0xFF184634], [0.6, 0xFF101B20], [1.0, 0xFF0B0E13]]
      })

      if (this.isLoading) {
        LoadingProgress()
          .width(40)
          .height(40)
          .color(Theme.ACCENT)
          .margin({ top: 120 })
      } else if (this.errorText !== '') {
        Column() {
          Text('加载失败')
            .fontSize(18)
            .fontWeight(FontWeight.Bold)
            .fontColor(Theme.TEXT)
          Text(this.errorText)
            .fontSize(13)
            .fontColor(Theme.TEXT_SUB)
            .margin({ top: 8 })
            .textAlign(TextAlign.Center)
          Button('重试')
            .margin({ top: 18 })
            .backgroundColor(Theme.ACCENT)
            .fontColor('#0B0E13')
            .onClick(() => this.loadData(true))
        }
        .margin({ top: 120 })
        .padding(20)
      } else {
        Scroll() {
          Column() {
            if (this.showInAppHint) {
              Row() {
                Text('⚑')
                  .fontSize(17)
                  .fontColor(Theme.WARN)
                  .margin({ right: 9 })
                Column() {
                  Text('应用内提醒')
                    .fontSize(12)
                    .fontWeight(FontWeight.Bold)
                    .fontColor(Theme.WARN)
                  Text(this.inAppHintText)
                    .fontSize(11)
                    .fontColor(Theme.TEXT_SUB)
                    .margin({ top: 2 })
                }
                .layoutWeight(1)
                .alignItems(HorizontalAlign.Start)
                Text('✕')
                  .fontSize(14)
                  .fontColor(Theme.WARN)
                  .padding({ left: 8 })
                  .onClick(() => {
                    this.showInAppHint = false;
                  })
              }
              .width('100%')
              .padding(12)
              .backgroundColor(Theme.WARN_SOFT)
              .borderRadius(12)
              .margin({ bottom: 10 })
            }

            Row() {
              Text('领取需在 Epic 官方页面完成；本 App 不保存账号密码，也不代你下单。')
                .fontSize(11)
                .fontColor(Theme.TEXT_MUTED)
                .layoutWeight(1)
            }
            .width('100%')
            .padding(12)
            .backgroundColor(Theme.SURFACE)
            .border({ width: 0.5, color: Theme.BORDER })
            .borderRadius(10)
            .margin({ bottom: 6 })

            // 当日限免：独立置顶分组
            if (this.dailyGames().length > 0) {
              this.sectionHead(`今日限免 · ${this.dailyGames().length}`,
                '24 小时内截止 · 节日档每日轮换，错过不再补领', Theme.DANGER)
              ForEach(this.dailyGames(), (game: FreeGame) => {
                this.gameCard(game)
              }, (game: FreeGame) => game.id)
            }

            // 常规周免
            this.sectionHead('本周免费', '常规周免窗口约 7 天', Theme.TEXT)
            if (this.weeklyGames().length === 0) {
              Text('当前没有常规周免游戏')
                .fontSize(13)
                .fontColor(Theme.TEXT_MUTED)
                .margin({ bottom: 16 })
            } else {
              ForEach(this.weeklyGames(), (game: FreeGame) => {
                this.gameCard(game)
              }, (game: FreeGame) => game.id)
            }

            Row() {
              Text(`即将免费 (${this.upcomingGames().length})`)
                .fontSize(20)
                .fontWeight(FontWeight.Bold)
                .fontColor(Theme.TEXT)
              Blank()
              Text(this.showUpcoming ? '▴' : '▾')
                .fontSize(16)
                .fontColor(Theme.TEXT_MUTED)
            }
            .width('100%')
            .margin({ top: 22, bottom: 12 })
            .onClick(() => {
              this.showUpcoming = !this.showUpcoming;
            })

            if (this.showUpcoming) {
              ForEach(this.upcomingGames(), (game: FreeGame) => {
                this.gameCard(game)
              }, (game: FreeGame) => game.id)
            }

            Text(`数据来自 Epic 公开促销接口 · 更新于 ${this.formatClock(this.lastUpdated)}`)
              .fontSize(11)
              .fontColor(Theme.TEXT_MUTED)
              .margin({ top: 16, bottom: 24 })
              .width('100%')
              .textAlign(TextAlign.Center)
          }
          .width('100%')
          .padding({ left: 16, right: 16, top: 4 })
        }
        .width('100%')
        .layoutWeight(1)
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Theme.BG)
  }
}
