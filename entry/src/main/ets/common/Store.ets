// 本地记录：用户"手动确认"的领取记录 + 历史限免 + 逐次积累的促销窗口 + 提醒偏好。
// 不保存任何 Epic 账号、Cookie、Token。
import { relationalStore } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { buffer } from '@kit.ArkTS';
import { ArchiveFile, ClaimRecord, FreeGame, PromoHistory, ReminderSettings, defaultSettings } from './Model';

const DB_NAME: string = 'epic_free_radar.db';
const TABLE_NAME: string = 'claim_records';
const HISTORY_TABLE: string = 'promo_history';
const SETTINGS_TABLE: string = 'app_settings';
const ARCHIVE_VERSION: string = '2';
const SQL_CREATE: string =
  `CREATE TABLE IF NOT EXISTS ${TABLE_NAME} (` +
  `id TEXT PRIMARY KEY NOT NULL, ` +
  `title TEXT NOT NULL, ` +
  `image_url TEXT NOT NULL, ` +
  `slug TEXT NOT NULL, ` +
  `claimed_at INTEGER NOT NULL, ` +
  `source TEXT NOT NULL)`;
const SQL_CREATE_HISTORY: string =
  `CREATE TABLE IF NOT EXISTS ${HISTORY_TABLE} (` +
  `id TEXT PRIMARY KEY NOT NULL, ` +
  `title TEXT NOT NULL, ` +
  `image_url TEXT NOT NULL, ` +
  `slug TEXT NOT NULL, ` +
  `start_date INTEGER NOT NULL, ` +
  `end_date INTEGER NOT NULL, ` +
  `window_hours REAL NOT NULL, ` +
  `is_daily_limited INTEGER NOT NULL, ` +
  `first_seen_at INTEGER NOT NULL, ` +
  `origin TEXT NOT NULL DEFAULT 'observed')`;
const SQL_CREATE_SETTINGS: string =
  `CREATE TABLE IF NOT EXISTS ${SETTINGS_TABLE} (` +
  `key TEXT PRIMARY KEY NOT NULL, ` +
  `value TEXT NOT NULL)`;

export class Store {
  private static rdbStore: relationalStore.RdbStore | undefined = undefined;
  private static initPromise: Promise<void> | undefined = undefined;

  /** 页面侧等待数据库（含历史限免导入）就绪，避免首帧读到空数据 */
  static async waitReady(): Promise<void> {
    if (Store.initPromise !== undefined) {
      await Store.initPromise;
    }
  }

  /** 使用 EntryAbility 的 context 初始化数据库 */
  static async init(context: common.Context): Promise<void> {
    if (Store.initPromise !== undefined) {
      return Store.initPromise;
    }
    Store.initPromise = Store.doInit(context);
    return Store.initPromise;
  }

  private static async doInit(context: common.Context): Promise<void> {
    if (Store.rdbStore !== undefined) {
      return;
    }
    const config: relationalStore.StoreConfig = {
      name: DB_NAME,
      securityLevel: relationalStore.SecurityLevel.S1
    };
    const store: relationalStore.RdbStore = await relationalStore.getRdbStore(context, config);
    await store.executeSql(SQL_CREATE);
    await store.executeSql(SQL_CREATE_HISTORY);
    await store.executeSql(SQL_CREATE_SETTINGS);
    // 兼容早期版本的历史表（没有 origin 列），失败说明列已存在，可忽略
    try {
      await store.executeSql(`ALTER TABLE ${HISTORY_TABLE} ADD COLUMN origin TEXT NOT NULL DEFAULT 'observed'`);
    } catch (error) {
      // 列已存在
    }
    Store.rdbStore = store;
    await Store.seedBuiltinArchive(context);
  }

  /** 首次启动导入历史限免，让安装前就有一条完整时间线（幂等，按版本标记） */
  static async seedBuiltinArchive(context: common.Context): Promise<number> {
    const store: relationalStore.RdbStore | undefined = Store.rdbStore;
    if (store === undefined) {
      return 0;
    }
    if ((await Store.getRaw('archive_seeded')) === ARCHIVE_VERSION) {
      return 0;
    }
    let archive: ArchiveFile;
    try {
      const bytes: Uint8Array = context.resourceManager.getRawFileContentSync('promo_archive.json');
      archive = JSON.parse(buffer.from(bytes).toString('utf-8')) as ArchiveFile;
    } catch (error) {
      return 0;
    }
    // 一次性取出已有 id，避免逐条查询
    const existing: Set<string> = new Set<string>();
    const predicates: relationalStore.RdbPredicates = new relationalStore.RdbPredicates(HISTORY_TABLE);
    const resultSet = await store.query(predicates, ['id']);
    while (resultSet.goToNextRow()) {
      existing.add(resultSet.getString(resultSet.getColumnIndex('id')));
    }
    resultSet.close();

    const now: number = Date.now();
    const buckets: relationalStore.ValuesBucket[] = [];
    for (const entry of archive.items) {
      if (existing.has(entry.id)) {
        continue;
      }
      buckets.push({
        'id': entry.id,
        'title': entry.title,
        'image_url': '',
        'slug': entry.slug,
        'start_date': entry.startDate,
        'end_date': entry.endDate,
        'window_hours': entry.windowHours,
        'is_daily_limited': entry.isDailyLimited ? 1 : 0,
        'first_seen_at': now,
        'origin': 'builtin'
      });
    }
    for (let i: number = 0; i < buckets.length; i += 100) {
      await store.batchInsert(HISTORY_TABLE, buckets.slice(i, i + 100));
    }
    await Store.setRaw('archive_seeded', ARCHIVE_VERSION);
    return buckets.length;
  }

  private static async getRaw(key: string): Promise<string> {
    const store: relationalStore.RdbStore | undefined = Store.rdbStore;
    if (store === undefined) {
      return '';
    }
    const predicates: relationalStore.RdbPredicates = new relationalStore.RdbPredicates(SETTINGS_TABLE);
    predicates.equalTo('key', key);
    const resultSet = await store.query(predicates, ['value']);
    let value: string = '';
    if (resultSet.goToNextRow()) {
      value = resultSet.getString(resultSet.getColumnIndex('value'));
    }
    resultSet.close();
    return value;
  }

  private static async setRaw(key: string, value: string): Promise<void> {
    const store: relationalStore.RdbStore | undefined = Store.rdbStore;
    if (store === undefined) {
      return;
    }
    const predicates: relationalStore.RdbPredicates = new relationalStore.RdbPredicates(SETTINGS_TABLE);
    predicates.equalTo('key', key);
    await store.delete(predicates);
    await store.insert(SETTINGS_TABLE, { 'key': key, 'value': value } as relationalStore.ValuesBucket);
  }

  /** 首次启动隐私政策明示同意状态（默认未同意，需用户主动勾选） */
  static async isPrivacyAgreed(): Promise<boolean> {
    return (await Store.getRaw('privacy_agreed')) === 'true';
  }

  static async setPrivacyAgreed(agreed: boolean): Promise<void> {
    await Store.setRaw('privacy_agreed', agreed ? 'true' : 'false');
  }

  /** 读取提醒偏好（分键存储，避免 JSON 解析带来 any 类型） */
  static async getSettings(): Promise<ReminderSettings> {
    const settings: ReminderSettings = defaultSettings();
    settings.enabled = (await Store.getRaw('reminder_enabled')) !== 'false';
    settings.channel = await Store.getRaw('reminder_channel');
    if (settings.channel === '') {
      settings.channel = 'both';
    }
    settings.frequency = await Store.getRaw('reminder_frequency');
    if (settings.frequency === '') {
      settings.frequency = 'auto';
    }
    const lead: string = await Store.getRaw('reminder_lead');
    settings.leadHours = lead === '' ? 2 : Number.parseInt(lead);
    settings.includeTitle = (await Store.getRaw('reminder_c_title')) !== 'false';
    settings.includeDeadline = (await Store.getRaw('reminder_c_deadline')) !== 'false';
    settings.includeRemaining = (await Store.getRaw('reminder_c_remaining')) !== 'false';
    settings.includeLinkHint = (await Store.getRaw('reminder_c_link')) !== 'false';
    return settings;
  }

  static async saveSettings(settings: ReminderSettings): Promise<void> {
    await Store.setRaw('reminder_enabled', settings.enabled ? 'true' : 'false');
    await Store.setRaw('reminder_channel', settings.channel);
    await Store.setRaw('reminder_frequency', settings.frequency);
    await Store.setRaw('reminder_lead', settings.leadHours.toString());
    await Store.setRaw('reminder_c_title', settings.includeTitle ? 'true' : 'false');
    await Store.setRaw('reminder_c_deadline', settings.includeDeadline ? 'true' : 'false');
    await Store.setRaw('reminder_c_remaining', settings.includeRemaining ? 'true' : 'false');
    await Store.setRaw('reminder_c_link', settings.includeLinkHint ? 'true' : 'false');
  }

  /** 记录一条"我已领取"确认（幂等） */
  static async markClaimed(record: ClaimRecord): Promise<void> {
    const store: relationalStore.RdbStore | undefined = Store.rdbStore;
    if (store === undefined) {
      throw new Error('数据库未初始化');
    }
    const bucket: relationalStore.ValuesBucket = {
      'id': record.id,
      'title': record.title,
      'image_url': record.imageUrl,
      'slug': record.slug,
      'claimed_at': record.claimedAt,
      'source': record.source
    };
    const predicates: relationalStore.RdbPredicates = new relationalStore.RdbPredicates(TABLE_NAME);
    predicates.equalTo('id', record.id);
    const existing = await store.query(predicates, ['id']);
    const count: number = existing.rowCount;
    existing.close();
    if (count === 0) {
      await store.insert(TABLE_NAME, bucket);
    }
  }

  /** 判断某游戏是否已被用户标记领取 */
  static async isClaimed(id: string): Promise<boolean> {
    const store: relationalStore.RdbStore | undefined = Store.rdbStore;
    if (store === undefined) {
      return false;
    }
    const predicates: relationalStore.RdbPredicates = new relationalStore.RdbPredicates(TABLE_NAME);
    predicates.equalTo('id', id);
    const resultSet = await store.query(predicates, ['id']);
    const count: number = resultSet.rowCount;
    resultSet.close();
    return count > 0;
  }

  /** 按领取时间倒序返回全部记录 */
  static async listAll(): Promise<ClaimRecord[]> {
    const store: relationalStore.RdbStore | undefined = Store.rdbStore;
    if (store === undefined) {
      return [];
    }
    const predicates: relationalStore.RdbPredicates = new relationalStore.RdbPredicates(TABLE_NAME);
    predicates.orderByDesc('claimed_at');
    const resultSet = await store.query(
      predicates,
      ['id', 'title', 'image_url', 'slug', 'claimed_at', 'source']
    );
    const list: ClaimRecord[] = [];
    while (resultSet.goToNextRow()) {
      const record: ClaimRecord = {
        id: resultSet.getString(resultSet.getColumnIndex('id')),
        title: resultSet.getString(resultSet.getColumnIndex('title')),
        imageUrl: resultSet.getString(resultSet.getColumnIndex('image_url')),
        slug: resultSet.getString(resultSet.getColumnIndex('slug')),
        claimedAt: resultSet.getLong(resultSet.getColumnIndex('claimed_at')),
        source: resultSet.getString(resultSet.getColumnIndex('source'))
      };
      list.push(record);
    }
    resultSet.close();
    return list;
  }

  /** 把本次看到的促销窗口存档（幂等）；公开接口不提供历史清单，只能逐次积累 */
  static async saveHistory(games: FreeGame[]): Promise<void> {
    const store: relationalStore.RdbStore | undefined = Store.rdbStore;
    if (store === undefined) {
      return;
    }
    const now: number = Date.now();
    for (const game of games) {
      const predicates: relationalStore.RdbPredicates = new relationalStore.RdbPredicates(HISTORY_TABLE);
      predicates.equalTo('id', game.id);
      const existing = await store.query(predicates, ['id']);
      const count: number = existing.rowCount;
      existing.close();
      if (count === 0) {
        const bucket: relationalStore.ValuesBucket = {
          'id': game.id,
          'title': game.title,
          'image_url': game.imageUrl,
          'slug': game.slug,
          'start_date': game.startDate,
          'end_date': game.endDate,
          'window_hours': game.windowHours,
          'is_daily_limited': game.isDailyLimited ? 1 : 0,
          'first_seen_at': now,
          'origin': 'observed'
        };
        await store.insert(HISTORY_TABLE, bucket);
      }
    }
  }

  /** 按窗口开始时间倒序返回全部历史档案 */
  static async listHistory(): Promise<PromoHistory[]> {
    const store: relationalStore.RdbStore | undefined = Store.rdbStore;
    if (store === undefined) {
      return [];
    }
    const predicates: relationalStore.RdbPredicates = new relationalStore.RdbPredicates(HISTORY_TABLE);
    predicates.orderByDesc('start_date');
    const resultSet = await store.query(
      predicates,
      ['id', 'title', 'image_url', 'slug', 'start_date', 'end_date', 'window_hours', 'is_daily_limited',
        'first_seen_at', 'origin']
    );
    const list: PromoHistory[] = [];
    while (resultSet.goToNextRow()) {
      const item: PromoHistory = {
        id: resultSet.getString(resultSet.getColumnIndex('id')),
        title: resultSet.getString(resultSet.getColumnIndex('title')),
        imageUrl: resultSet.getString(resultSet.getColumnIndex('image_url')),
        slug: resultSet.getString(resultSet.getColumnIndex('slug')),
        startDate: resultSet.getLong(resultSet.getColumnIndex('start_date')),
        endDate: resultSet.getLong(resultSet.getColumnIndex('end_date')),
        windowHours: resultSet.getDouble(resultSet.getColumnIndex('window_hours')),
        isDailyLimited: resultSet.getLong(resultSet.getColumnIndex('is_daily_limited')) === 1,
        firstSeenAt: resultSet.getLong(resultSet.getColumnIndex('first_seen_at')),
        origin: resultSet.getString(resultSet.getColumnIndex('origin'))
      };
      list.push(item);
    }
    resultSet.close();
    return list;
  }

  /** 删除一条记录 */
  static async remove(id: string): Promise<void> {
    const store: relationalStore.RdbStore | undefined = Store.rdbStore;
    if (store === undefined) {
      return;
    }
    const predicates: relationalStore.RdbPredicates = new relationalStore.RdbPredicates(TABLE_NAME);
    predicates.equalTo('id', id);
    await store.delete(predicates);
  }
}
