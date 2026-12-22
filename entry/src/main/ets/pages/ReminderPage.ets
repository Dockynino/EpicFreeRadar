// 提醒栏目：用户自定义提醒方式、提醒内容、频率、到期提前量，并实时预览通知文案。
import { EpicApi } from '../common/EpicApi';
import { ReminderUtil, ReminderPreview, ReminderPublishError } from '../common/ReminderUtil';
import { Store } from '../common/Store';
import { FreeGame, ReminderSettings, defaultSettings } from '../common/Model';
import { promptAction } from '@kit.ArkUI';
import { common } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { Theme } from '../common/Theme';

interface Option {
  key: string;
  label: string;
  desc: string;
}

const CHANNEL_OPTIONS: Option[] = [
  { key: 'notification', label: '系统日历提醒', desc: '由系统日历到点弹出提醒，需授权日历权限' },
  { key: 'inapp', label: '应用内提示条', desc: '打开 App 时在发现页顶部提示，不创建日程' },
  { key: 'both', label: '两者都要', desc: '系统日历提醒 + 应用内提示条' }
];

const FREQUENCY_OPTIONS: Option[] = [
  { key: 'auto', label: '跟随档期', desc: '每日限免档期每天提醒，常规周免每周五提醒' },
  { key: 'daily', label: '每天一次', desc: '每天 00:05 提醒' },
  { key: 'weekly', label: '每周五', desc: '每周五 00:05 提醒' },
  { key: 'expiry', label: '仅到期前', desc: '不发周期提醒，只在限免截止前提醒' },
  { key: 'off', label: '关闭提醒', desc: '不注册任何系统提醒' }
];

const LEAD_OPTIONS: Option[] = [
  { key: '1', label: '提前 1 小时', desc: '' },
  { key: '2', label: '提前 2 小时', desc: '' },
  { key: '6', label: '提前 6 小时', desc: '' },
  { key: '12', label: '提前 12 小时', desc: '' }
];

@Component
export struct ReminderPage {
  @State settings: ReminderSettings = defaultSettings();
  @State previewTitle: string = '';
  @State previewContent: string = '';
  @State previewNote: string = '';
  @State titles: string[] = [];
  @State expiringEndTimes: number[] = [];
  @State hasDailyLimited: boolean = false;
  @State lastApplied: string = '';
  @State isSaving: boolean = false;

  aboutToAppear(): void {
    this.initPage();
  }

  private async initPage(): Promise<void> {
    try {
      await Store.waitReady();
      this.settings = await Store.getSettings();
    } catch (error) {
      // 读取偏好失败时使用默认值，不让页面空白
    }
    await this.loadPromo();
  }

  private async loadPromo(): Promise<void> {
    try {
      const list: FreeGame[] = await EpicApi.fetchFreeGames();
      const now: number = Date.now();
      const free: FreeGame[] = list.filter((g: FreeGame) => g.isFreeNow && g.endDate > now);
      this.titles = free.map((g: FreeGame) => g.title);
      this.expiringEndTimes = free.filter((g: FreeGame) => g.isDailyLimited).map((g: FreeGame) => g.endDate);
      this.hasDailyLimited = this.expiringEndTimes.length > 0;
    } catch (error) {
      this.titles = [];
      this.expiringEndTimes = [];
      this.hasDailyLimited = false;
    }
    this.refreshPreview();
  }

  private earliestEnd(): number {
    const now: number = Date.now();
    let earliest: number = 0;
    for (const end of this.expiringEndTimes) {
      if (end > now && (earliest === 0 || end < earliest)) {
        earliest = end;
      }
    }
    return earliest;
  }

  private refreshPreview(): void {
    const preview: ReminderPreview = ReminderUtil.build(
      this.settings, this.hasDailyLimited, this.titles, this.earliestEnd(), Date.now()
    );
    this.previewTitle = preview.title;
    this.previewContent = preview.content;
    this.previewNote = preview.note;
  }

  private copySettings(): ReminderSettings {
    return {
      enabled: this.settings.enabled,
      channel: this.settings.channel,
      frequency: this.settings.frequency,
      leadHours: this.settings.leadHours,
      includeTitle: this.settings.includeTitle,
      includeDeadline: this.settings.includeDeadline,
      includeRemaining: this.settings.includeRemaining,
      includeLinkHint: this.settings.includeLinkHint
    };
  }

  private pick(group: string, value: string): void {
    const next: ReminderSettings = this.copySettings();
    if (group === 'channel') {
      next.channel = value;
    } else if (group === 'frequency') {
      next.frequency = value;
      next.enabled = value !== 'off';
    } else if (group === 'lead') {
      next.leadHours = Number.parseInt(value);
    }
    this.settings = next;
    this.refreshPreview();
  }

  /** 选项选中态直接读组件状态，避免 @Builder 按值传参导致的界面不刷新 */
  private isPicked(group: string, key: string): boolean {
    return group === 'channel' ? this.settings.channel === key : this.settings.frequency === key;
  }

  private setContent(key: string, on: boolean): void {
    const next: ReminderSettings = this.copySettings();
    if (key === 'title') {
      next.includeTitle = on;
    } else if (key === 'deadline') {
      next.includeDeadline = on;
    } else if (key === 'remaining') {
      next.includeRemaining = on;
    } else if (key === 'link') {
      next.includeLinkHint = on;
    }
    this.settings = next;
    this.refreshPreview();
  }

  private async saveAndApply(): Promise<void> {
    this.isSaving = true;
    const context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
    try {
      await Store.waitReady();
      await Store.saveSettings(this.settings);
      await this.loadPromo();
      try {
        const count: number = await ReminderUtil.apply(
          context, this.settings, this.hasDailyLimited, this.expiringEndTimes, this.titles
        );
        this.lastApplied = count === 0
          ? '已保存：当前设置不创建日历提醒（应用内提示条仍会在发现页显示）'
          : `已保存并创建 ${count} 条日历提醒`;
        promptAction.showToast({ message: count === 0 ? '设置已保存' : `已创建 ${count} 条日历提醒` });
      } catch (error) {
        const err: ReminderPublishError = error instanceof ReminderPublishError
          ? error as ReminderPublishError
          : new ReminderPublishError((error as BusinessError).code, (error as BusinessError).message);
        hilog.error(0x0001, 'EpicFreeRadar', 'createCalendarReminder failed: %{public}d %{public}s', err.code, err.message);
        this.lastApplied = err.code === 201
          ? '设置已保存，但创建日历提醒需要日历权限；请在弹出的授权框中允许后重试'
          : `设置已保存，但日历提醒创建失败（${err.code}）；请重试`;
        promptAction.showToast({ message: err.code === 201 ? '请允许日历权限' : `提醒创建失败 ${err.code}` });
      }
    } catch (error) {
      const err: BusinessError = error as BusinessError;
      hilog.error(0x0001, 'EpicFreeRadar', 'saveSettings failed: %{public}d %{public}s', err.code, err.message);
      this.lastApplied = `保存失败（${err.code}）：${err.message ?? ''}`;
      promptAction.showToast({ message: `设置保存失败 ${err.code}` });
    } finally {
      this.isSaving = false;
    }
  }

  private async clearReminders(): Promise<void> {
    const context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
    try {
      await ReminderUtil.cancelAll(context);
      const next: ReminderSettings = this.copySettings();
      next.frequency = 'off';
      next.enabled = false;
      this.settings = next;
      await Store.saveSettings(this.settings);
      this.lastApplied = '已清空全部日历提醒';
      promptAction.showToast({ message: '已清空提醒' });
      this.refreshPreview();
    } catch (error) {
      const err: BusinessError = error as BusinessError;
      promptAction.showToast({ message: err.code === 201 ? '请允许日历权限' : '清空失败' });
    }
  }

  @Builder
  groupTitle(text: string, hint: string) {
    Column() {
      Text(text)
        .fontSize(18)
        .fontWeight(FontWeight.Bold)
        .fontColor(Theme.TEXT)
        .width('100%')
      if (hint !== '') {
        Text(hint)
          .fontSize(11)
          .fontColor(Theme.TEXT_MUTED)
          .width('100%')
          .margin({ top: 4 })
      }
    }
    .width('100%')
    .padding({ left: 16, right: 16, top: 16, bottom: 10 })
  }

  @Builder
  optionRow(o: Option, group: string) {
    Row() {
      if (this.isPicked(group, o.key)) {
        Column()
          .width(3)
          .height(34)
          .borderRadius(2)
          .backgroundColor(Theme.ACCENT)
          .margin({ right: 11 })
      }
      Column() {
        Text(o.label)
          .fontSize(14)
          .fontWeight(this.isPicked(group, o.key) ? FontWeight.Bold : FontWeight.Normal)
          .fontColor(this.isPicked(group, o.key) ? Theme.TEXT : Theme.TEXT_SUB)
        if (o.desc !== '') {
          Text(o.desc)
            .fontSize(11)
            .fontColor(Theme.TEXT_MUTED)
            .margin({ top: 3 })
        }
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)

      Text(this.isPicked(group, o.key) ? '●' : '○')
        .fontSize(16)
        .fontColor(this.isPicked(group, o.key) ? Theme.ACCENT : Theme.TEXT_MUTED)
    }
    .width('100%')
    .padding({ left: 14, right: 14, top: 11, bottom: 11 })
    .backgroundColor(this.isPicked(group, o.key) ? Theme.SURFACE_2 : Theme.SURFACE)
    .border({ width: 0.5, color: Theme.BORDER })
    .borderRadius(12)
    .margin({ bottom: 6 })
    .onClick(() => this.pick(group, o.key))
  }

  @Builder
  toggleRow(label: string, desc: string, key: string, on: boolean) {
    Row() {
      Column() {
        Text(label).fontSize(14).fontColor(Theme.TEXT)
        Text(desc).fontSize(11).fontColor(Theme.TEXT_MUTED).margin({ top: 3 })
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)

      Toggle({ type: ToggleType.Switch, isOn: on })
        .onChange((isOn: boolean) => this.setContent(key, isOn))
    }
    .width('100%')
    .padding({ left: 14, right: 14, top: 11, bottom: 11 })
    .backgroundColor(Theme.SURFACE)
    .border({ width: 0.5, color: Theme.BORDER })
    .borderRadius(12)
    .margin({ bottom: 6 })
  }

  @Builder
  leadChip(o: Option) {
    Text(o.label)
      .fontSize(12)
      .fontWeight(this.settings.leadHours.toString() === o.key ? FontWeight.Bold : FontWeight.Normal)
      .fontColor(this.settings.leadHours.toString() === o.key ? '#0B0E13' : Theme.TEXT_SUB)
      .backgroundColor(this.settings.leadHours.toString() === o.key ? Theme.ACCENT : Theme.SURFACE_3)
      .padding({ left: 14, right: 14, top: 8, bottom: 8 })
      .borderRadius(16)
      .margin({ right: 8, bottom: 8 })
      .onClick(() => this.pick('lead', o.key))
  }

  build() {
    Column() {
      Column() {
        Text('NOTIFICATIONS · 个性化提醒')
          .fontSize(10)
          .fontWeight(FontWeight.Bold)
          .fontColor(Theme.ACCENT)
        Text('提醒设置')
          .fontSize(28)
          .fontWeight(FontWeight.Bold)
          .fontColor(Theme.TEXT)
          .margin({ top: 6 })
        Text('选择提醒方式、内容、频率，保存后立即生效')
          .fontSize(12)
          .fontColor(Theme.TEXT_SUB)
          .margin({ top: 3 })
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
          this.groupTitle('提醒方式', '决定提醒出现在哪里')
          ForEach(CHANNEL_OPTIONS, (o: Option) => {
            this.optionRow(o, 'channel')
          }, (o: Option) => o.key + '_' + this.settings.channel)

          this.groupTitle('提醒频率', this.hasDailyLimited
            ? '当前检测到每日限免档期（每款仅 24 小时）'
            : '当前为常规周免档期（约 7 天窗口）')
          ForEach(FREQUENCY_OPTIONS, (o: Option) => {
            this.optionRow(o, 'frequency')
          }, (o: Option) => o.key + '_' + this.settings.frequency)

          this.groupTitle('提醒内容', '多选，决定通知文案里显示什么')
          this.toggleRow('游戏名称', '带入当期免费游戏名', 'title', this.settings.includeTitle)
          this.toggleRow('领取截止时间', '显示精确到时分的截止时刻', 'deadline', this.settings.includeDeadline)
          this.toggleRow('剩余时长', '显示还剩多少小时/天', 'remaining', this.settings.includeRemaining)
          this.toggleRow('领取入口提示', '提示前往官方页面领取', 'link', this.settings.includeLinkHint)

          this.groupTitle('到期提前量', '限免截止前多久追加一次提醒')
          Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.Start }) {
            ForEach(LEAD_OPTIONS, (o: Option) => {
              this.leadChip(o)
            }, (o: Option) => o.key + '_' + this.settings.leadHours)
          }
          .width('100%')
          .padding({ left: 14, right: 14 })

          this.groupTitle('文案预览', '按当前设置与当前档期生成')
          Column() {
            Text(this.previewTitle)
              .fontSize(14)
              .fontWeight(FontWeight.Bold)
              .fontColor(Theme.ACCENT)
              .width('100%')
            Text(this.previewContent)
              .fontSize(12)
              .fontColor(Theme.TEXT_SUB)
              .lineHeight(19)
              .width('100%')
              .margin({ top: 8 })
            Text(this.previewNote)
              .fontSize(11)
              .fontColor(Theme.TEXT_MUTED)
              .width('100%')
              .margin({ top: 8 })
          }
          .width('100%')
          .padding(14)
          .backgroundColor(Theme.SURFACE)
          .borderRadius(12)
          .border({ width: 0.5, color: Theme.BORDER })

          Button('保存并应用')
            .fontSize(15)
            .fontWeight(FontWeight.Bold)
            .fontColor('#0B0E13')
            .backgroundColor(Theme.ACCENT)
            .width('100%')
            .height(44)
            .borderRadius(22)
            .margin({ top: 18 })
            .onClick(() => this.saveAndApply())

          if (this.lastApplied !== '') {
            Text(this.lastApplied)
              .fontSize(12)
              .fontColor(Theme.ACCENT)
              .width('100%')
              .textAlign(TextAlign.Center)
              .margin({ top: 10 })
          }

          Text('清空全部日历提醒')
            .fontSize(12)
            .fontColor(Theme.TEXT_MUTED)
            .margin({ top: 16 })
            .onClick(() => this.clearReminders())

          Text('系统提醒通过系统日历事件触发：保存时需允许日历权限，关闭 App 后仍会按设定时间提醒，可在系统日历中查看或删除本应用事件。周期提醒使用保存时的当期文案，轮换后请以 App 内实时信息为准；应用内提示条只在打开 App 时显示。')
            .fontSize(11)
            .fontColor(Theme.TEXT_MUTED)
            .lineHeight(18)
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
