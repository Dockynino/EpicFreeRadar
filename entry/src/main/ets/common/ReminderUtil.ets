// 提醒：按用户设置创建系统日历事件（带提醒），由系统日历到点弹出提醒。
// 相比后台代理提醒，日历权限属于普通用户授权，不需要 AGC 管控审批，自动签名与侧载均可用。
// 触发后由用户自行打开 App 查看当期免费游戏，不执行任何后台自动领取逻辑。
import { notificationManager } from '@kit.NotificationKit';
import { image } from '@kit.ImageKit';
import { abilityAccessCtrl, common, wantAgent as wa, Want, Permissions, PermissionRequestResult } from '@kit.AbilityKit';
import { calendarManager } from '@kit.CalendarKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { ReminderSettings } from './Model';
import { NotificationIcon } from './NotificationIcon';
import { hilog } from '@kit.PerformanceAnalysisKit';

export interface ReminderPreview {
  title: string;
  content: string;
  note: string;
}

/** 日程提醒失败时携带原始错误码，便于界面准确提示 */
export class ReminderPublishError extends Error {
  public readonly code: number;
  constructor(code: number, message: string) {
    super(message);
    this.code = code;
  }
}

const MARK: string = '[EpicFreeRadar]';
const MAIN_TITLE: string = 'E宝限免提醒';
const EXPIRY_TITLE: string = 'E宝限免即将结束';

export class ReminderUtil {
  private static twoDigits(value: number): string {
    return value < 10 ? `0${value}` : `${value}`;
  }

  private static formatClock(timestamp: number): string {
    const date: Date = new Date(timestamp);
    return `${date.getMonth() + 1}月${date.getDate()}日 ${ReminderUtil.twoDigits(date.getHours())}:${ReminderUtil.twoDigits(date.getMinutes())}`;
  }

  /** 依据设置与当前档期拼装一条提醒文案 */
  static build(settings: ReminderSettings, hasDailyLimited: boolean,
    titles: string[], earliestEnd: number, now: number): ReminderPreview {
    const title: string = hasDailyLimited ? 'Epic 今日限免已更新' : 'Epic 本周免费游戏更新了';
    const parts: string[] = [];
    if (settings.includeTitle) {
      if (titles.length > 0) {
        const shown: string = titles.slice(0, 2).map((t: string) => `《${t}》`).join('');
        parts.push(shown + (titles.length > 2 ? ` 等 ${titles.length} 款` : ''));
      } else {
        parts.push('本期免费游戏');
      }
    }
    if (settings.includeDeadline && earliestEnd > 0) {
      parts.push(`领取截止 ${ReminderUtil.formatClock(earliestEnd)}`);
    }
    if (settings.includeRemaining && earliestEnd > now) {
      const hours: number = Math.max(1, Math.round((earliestEnd - now) / 3600000));
      parts.push(hours < 24 ? `剩约 ${hours} 小时` : `剩约 ${Math.round(hours / 24)} 天`);
    }
    if (settings.includeLinkHint) {
      parts.push('打开 App 前往官方页面领取');
    }
    if (parts.length === 0) {
      parts.push('有免费游戏更新，打开 App 查看');
    }
    const note: string = settings.frequency === 'weekly' || settings.frequency === 'daily' ||
      (settings.frequency === 'auto' && !hasDailyLimited)
      ? '周期提醒使用保存时的当期文案；轮换后以 App 内实时信息为准'
      : '按当前档期生成，每次保存时更新';
    return { title: title, content: parts.join(' · '), note: note };
  }

  /** 申请日历读写权限（普通用户授权，已授权时系统直接通过） */
  private static async ensurePermission(context: common.UIAbilityContext): Promise<void> {
    const atManager: abilityAccessCtrl.AtManager = abilityAccessCtrl.createAtManager();
    const required: Permissions[] = ['ohos.permission.READ_CALENDAR', 'ohos.permission.WRITE_CALENDAR'];
    const result: PermissionRequestResult =
      await atManager.requestPermissionsFromUser(context, required);
    for (const status of result.authResults) {
      if (status !== abilityAccessCtrl.GrantStatus.PERMISSION_GRANTED) {
        throw new ReminderPublishError(201, 'Calendar permission denied');
      }
    }
  }

  /** 取系统默认日历；若不存在则创建一个本机日历 */
  private static async getCalendar(context: common.UIAbilityContext): Promise<calendarManager.Calendar> {
    const manager: calendarManager.CalendarManager = calendarManager.getCalendarManager(context);
    let calendar: calendarManager.Calendar;
    try {
      calendar = await manager.getCalendar();
    } catch (error) {
      calendar = await manager.createCalendar({
        name: 'EpicFreeRadar',
        type: calendarManager.CalendarType.LOCAL
      });
    }
    try {
      await calendar.setConfig({ enableReminder: true });
    } catch (error) {
      // 部分系统日历不允许修改配置，忽略
    }
    return calendar;
  }

  /** 只清理本应用创建的两个固定标题事件，不触碰用户的其他日程 */
  private static async removeOwnEvents(calendar: calendarManager.Calendar): Promise<void> {
    for (const title of [MAIN_TITLE, EXPIRY_TITLE]) {
      const events: calendarManager.Event[] = await calendar.getEvents(
        calendarManager.EventFilter.filterByTitle(title)
      );
      for (const event of events) {
        if ((event.description ?? '').includes(MARK) && event.id !== undefined) {
          try {
            await calendar.deleteEvent(event.id);
          } catch (error) {
            hilog.warn(0x0001, 'EpicFreeRadar', 'delete calendar event failed: %{public}d',
              (error as BusinessError).code);
          }
        }
      }
    }
  }

  /** 下一次 00:05 的时间戳（毫秒） */
  private static nextDailyClock(now: number): number {
    const date: Date = new Date(now);
    date.setHours(0, 5, 0, 0);
    if (date.getTime() <= now) {
      date.setDate(date.getDate() + 1);
    }
    return date.getTime();
  }

  /**
   * 按用户设置重建日历提醒，返回创建的日历事件条数。
   * 每次重建先清理本应用旧事件，避免叠加。
   */
  static async apply(context: common.UIAbilityContext, settings: ReminderSettings,
    hasDailyLimited: boolean, expiringEndTimes: number[], titles: string[]): Promise<number> {
    await ReminderUtil.ensurePermission(context);
    const calendar: calendarManager.Calendar = await ReminderUtil.getCalendar(context);
    await ReminderUtil.removeOwnEvents(calendar);
    if (!settings.enabled || settings.frequency === 'off' || settings.channel === 'inapp') {
      return 0;
    }
    const now: number = Date.now();
    let earliest: number = 0;
    for (const end of expiringEndTimes) {
      if (end > now && (earliest === 0 || end < earliest)) {
        earliest = end;
      }
    }
    const preview: ReminderPreview = ReminderUtil.build(settings, hasDailyLimited, titles, earliest, now);
    const description: string = `${preview.title}\n${preview.content}\n${MARK}`;
    let count: number = 0;

    // 周期提醒：每天 00:05 或每周五 00:05，通过日历重复事件实现
    const daily: boolean = settings.frequency === 'daily' ||
      (settings.frequency === 'auto' && hasDailyLimited);
    const weekly: boolean = settings.frequency === 'weekly' ||
      (settings.frequency === 'auto' && !hasDailyLimited);
    if (daily || weekly) {
      let start: number = ReminderUtil.nextDailyClock(now);
      if (weekly) {
        const date: Date = new Date(start);
        while (date.getDay() !== 5) {
          date.setDate(date.getDate() + 1);
        }
        start = date.getTime();
      }
      const rule: calendarManager.RecurrenceRule = {
        recurrenceFrequency: daily
          ? calendarManager.RecurrenceFrequency.DAILY
          : calendarManager.RecurrenceFrequency.WEEKLY,
        interval: 1,
        count: 104
      };
      const event: calendarManager.Event = {
        type: calendarManager.EventType.NORMAL,
        title: MAIN_TITLE,
        description: description,
        startTime: start,
        endTime: start + 10 * 60 * 1000,
        isAllDay: false,
        reminderTime: [0],
        recurrenceRule: rule
      };
      await calendar.addEvent(event);
      count++;
    }

    // 到期前提醒：针对最早结束的限免窗口创建一条一次性日程
    if (settings.leadHours > 0 && earliest > 0) {
      const start: number = earliest - settings.leadHours * 3600 * 1000;
      if (start > now + 60 * 1000) {
        const event: calendarManager.Event = {
          type: calendarManager.EventType.NORMAL,
          title: EXPIRY_TITLE,
          description: `${preview.content}\n${MARK}`,
          startTime: start,
          endTime: start + 10 * 60 * 1000,
          isAllDay: false,
          reminderTime: [0]
        };
        await calendar.addEvent(event);
        count++;
      }
    }
    hilog.info(0x0001, 'EpicFreeRadar',
      'calendar reminders created: %{public}d, leadHours=%{public}d, ends=%{public}d, earliest=%{public}d, daily=%{public}d, weekly=%{public}d',
      count, settings.leadHours, expiringEndTimes.length, earliest, daily ? 1 : 0, weekly ? 1 : 0);
    return count;
  }

  /** 发送一条带单色小图标的通知，用于核验通知栏图标着色与点击跳转 */
  static async publishTest(context: common.UIAbilityContext, icon: Resource,
    title: string, content: string): Promise<boolean> {
    if (!notificationManager.isNotificationEnabledSync()) {
      try {
        await notificationManager.requestEnableNotification(context);
      } catch (error) {
        const err: BusinessError = error as BusinessError;
        hilog.info(0x0001, 'EpicFreeRadar', 'requestEnableNotification failed: %{public}d', err.code);
        const want: Want = {
          bundleName: 'com.huawei.hmos.settings',
          abilityName: 'com.huawei.hmos.settings.MainAbility',
          uri: 'systemui_notification_settings',
          parameters: { pushParams: { bundleName: 'com.epicfreeradar.app' } }
        };
        await context.startAbility(want);
        return false;
      }
    }
    const pixelMap: image.PixelMap = await NotificationIcon.load(context, icon);
    const clickAgent: object = await wa.getWantAgent({
      wants: [{ bundleName: 'com.epicfreeradar.app', abilityName: 'EntryAbility' }],
      requestCode: 9001,
      actionType: wa.OperationType.START_ABILITY
    });
    const request: notificationManager.NotificationRequest = {
      id: 9001,
      notificationSlotType: notificationManager.SlotType.SOCIAL_COMMUNICATION,
      wantAgent: clickAgent,
      content: {
        notificationContentType: notificationManager.ContentType.NOTIFICATION_CONTENT_BASIC_TEXT,
        normal: { title: title, text: content }
      },
      smallIcon: pixelMap
    };
    await notificationManager.publish(request);
    return true;
  }

  static async cancelAll(context: common.UIAbilityContext): Promise<void> {
    await ReminderUtil.ensurePermission(context);
    const calendar: calendarManager.Calendar = await ReminderUtil.getCalendar(context);
    await ReminderUtil.removeOwnEvents(calendar);
  }
}
