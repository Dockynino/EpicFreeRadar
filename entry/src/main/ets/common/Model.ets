// 数据模型：仅保存"用户确认已领取"的本地记录，不含任何账号凭据。

export interface FreeGame {
  id: string;              // namespace:offerId:窗口起始毫秒，作为唯一键
  title: string;
  imageUrl: string;
  slug: string;
  namespace: string;
  offerId: string;
  startDate: number;       // 领取窗口开始，毫秒时间戳
  endDate: number;         // 领取窗口结束，毫秒时间戳
  windowHours: number;     // 领取窗口总时长（小时）
  isDailyLimited: boolean; // 窗口不超过 24 小时（节日档每日限免）
  isFreeNow: boolean;      // 当前可领取
  isUpcoming: boolean;     // 即将免费
}

export interface ClaimRecord {
  id: string;
  title: string;
  imageUrl: string;
  slug: string;
  claimedAt: number;       // 用户点击"我已领取"的时间
  source: string;          // 固定为 'manual-confirm'
}

/** 本地积累的促销窗口档案（Epic 公开接口不提供历史清单） */
export interface PromoHistory {
  id: string;
  title: string;
  imageUrl: string;
  slug: string;
  startDate: number;
  endDate: number;
  windowHours: number;
  isDailyLimited: boolean;
  firstSeenAt: number;     // 本 App 首次看到该窗口的时间
  origin: string;          // 'builtin'（历史限免） / 'observed'（本 App 运行时积累）
}

/** 时间线统一条目：历史窗口与已领取记录合并后的形态 */
export interface TimelineItem {
  id: string;
  title: string;
  imageUrl: string;
  slug: string;
  anchorTime: number;      // 排序锚点：已领取用 claimedAt，其余用 startDate
  claimedAt: number;       // 0 表示未记录领取
  startDate: number;
  endDate: number;
  windowHours: number;
  isDailyLimited: boolean;
  status: string;          // claimed / missed / available / upcoming
  fromHistory: boolean;
  origin: string;          // builtin / observed / manual
}

/** 用户可配置的提醒偏好 */
export interface ReminderSettings {
  enabled: boolean;
  channel: string;         // notification / inapp / both
  frequency: string;       // auto / daily / weekly / expiry / off
  leadHours: number;       // 到期前提前量：1 / 2 / 6 / 12
  includeTitle: boolean;   // 提醒内容：游戏名称
  includeDeadline: boolean;// 提醒内容：领取截止时间
  includeRemaining: boolean;// 提醒内容：剩余时长
  includeLinkHint: boolean;// 提醒内容：领取入口提示
}

export function defaultSettings(): ReminderSettings {
  return {
    enabled: true,
    channel: 'both',
    frequency: 'auto',
    leadHours: 2,
    includeTitle: true,
    includeDeadline: true,
    includeRemaining: true,
    includeLinkHint: true
  };
}

/** 历史限免档案文件（rawfile）解析后的结构 */
export interface ArchiveFile {
  source: string;
  count: number;
  items: ArchiveEntry[];
}

export interface ArchiveEntry {
  id: string;
  title: string;
  slug: string;
  startDate: number;
  endDate: number;
  windowHours: number;
  isDailyLimited: boolean;
}

export interface LoadState {
  isLoading: boolean;
  isRefreshing: boolean;
  error: string;
  lastUpdated: number;
}
