// 时间线页：历史限免档案 + 本机积累窗口 + 用户已领取记录合并成一条轴，按状态与来源区分。
// 交互与性能：7 个筛选按键（4 个状态统计 + 3 个来源筛选）全部可点击；
// 列表使用 List + LazyForEach 虚拟化，避免一次性构建全部 805+ 卡片导致点按卡顿。
import { ClaimRecord, PromoHistory, TimelineItem } from '../common/Model';
import { Store } from '../common/Store';
import { CoverImage, COVER_THUMB_HEIGHT, COVER_THUMB_RADIUS } from '../common/CoverImage';
import { Theme } from '../common/Theme';

class TimelineDataSource implements IDataSource {
  private items: TimelineItem[] = [];
  private listeners: DataChangeListener[] = [];

  updateList(list: TimelineItem[]): void {
    this.items = list;
    this.notifyDataReload();
  }

  getItems(): TimelineItem[] {
    return this.items;
  }

  totalCount(): number {
    return this.items.length;
  }

  getData(index: number): TimelineItem {
    return this.items[index];
  }

  registerDataChangeListener(listener: DataChangeListener): void {
    if (this.listeners.indexOf(listener) < 0) {
      this.listeners.push(listener);
    }
  }

  unregisterDataChangeListener(listener: DataChangeListener): void {
    const pos: number = this.listeners.indexOf(listener);
    if (pos >= 0) {
      this.listeners.splice(pos, 1);
    }
  }

  notifyDataReload(): void {
    this.listeners.forEach((listener: DataChangeListener) => {
      listener.onDataReloaded();
    });
  }
}

@Component
export struct TimelinePage {
  @State statusFilter: string = 'all';
  @State originFilter: string = 'all';
  @State visibleCount: number = 0;
  @State claimedCount: number = 0;
  @State missedCount: number = 0;
  @State availableCount: number = 0;
  @State upcomingCount: number = 0;
  @State builtinCount: number = 0;
  @State isLoading: boolean = true;
  @State now: number = Date.now();
  private allItems: TimelineItem[] = [];
  private items: TimelineItem[] = [];
  private dataSource: TimelineDataSource = new TimelineDataSource();

  aboutToAppear(): void {
    this.loadRecords();
  }

  private async loadRecords(): Promise<void> {
    this.isLoading = true;
    try {
      await Store.waitReady();
      this.now = Date.now();
      const history: PromoHistory[] = await Store.listHistory();
      const claims: ClaimRecord[] = await Store.listAll();

      const claimMap: Map<string, ClaimRecord> = new Map<string, ClaimRecord>();
      for (const record of claims) {
        claimMap.set(record.id, record);
      }

      const result: TimelineItem[] = [];
      const seen: string[] = [];

      for (const entry of history) {
        const claim: ClaimRecord | undefined = claimMap.get(entry.id);
        let status: string = 'missed';
        let anchor: number = entry.startDate;
        let claimedAt: number = 0;
        if (claim !== undefined) {
          status = 'claimed';
          anchor = claim.claimedAt;
          claimedAt = claim.claimedAt;
        } else if (entry.startDate > this.now) {
          status = 'upcoming';
        } else if (entry.endDate > this.now) {
          status = 'available';
        } else {
          status = 'missed';
        }
        const item: TimelineItem = {
          id: entry.id,
          title: entry.title,
          imageUrl: entry.imageUrl,
          slug: entry.slug,
          anchorTime: anchor,
          claimedAt: claimedAt,
          startDate: entry.startDate,
          endDate: entry.endDate,
          windowHours: entry.windowHours,
          isDailyLimited: entry.isDailyLimited,
          status: status,
          fromHistory: true,
          origin: entry.origin
        };
        result.push(item);
        seen.push(entry.id);
      }

      // 手动确认过、但没有对应窗口档案的记录
      for (const record of claims) {
        if (!seen.includes(record.id)) {
          const item: TimelineItem = {
            id: record.id,
            title: record.title,
            imageUrl: record.imageUrl,
            slug: record.slug,
            anchorTime: record.claimedAt,
            claimedAt: record.claimedAt,
            startDate: 0,
            endDate: 0,
            windowHours: 0,
            isDailyLimited: false,
            status: 'claimed',
            fromHistory: false,
            origin: 'manual'
          };
          result.push(item);
        }
      }

      result.sort((a: TimelineItem, b: TimelineItem) => b.anchorTime - a.anchorTime);
      this.allItems = result;

      let claimed: number = 0;
      let missed: number = 0;
      let available: number = 0;
      let upcoming: number = 0;
      let builtin: number = 0;
      for (const item of result) {
        if (item.status === 'claimed') {
          claimed++;
        } else if (item.status === 'missed') {
          missed++;
        } else if (item.status === 'available') {
          available++;
        } else {
          upcoming++;
        }
        if (item.origin === 'builtin') {
          builtin++;
        }
      }
      this.claimedCount = claimed;
      this.missedCount = missed;
      this.availableCount = available;
      this.upcomingCount = upcoming;
      this.builtinCount = builtin;
      this.applyFilter();
    } finally {
      this.isLoading = false;
    }
  }

  private applyFilter(): void {
    const list: TimelineItem[] = [];
    for (const item of this.allItems) {
      if (this.statusFilter !== 'all' && item.status !== this.statusFilter) {
        continue;
      }
      if (this.originFilter === 'builtin' && item.origin !== 'builtin') {
        continue;
      }
      if (this.originFilter === 'observed' && item.origin === 'builtin') {
        continue;
      }
      list.push(item);
    }
    this.items = list;
    this.visibleCount = list.length;
    this.dataSource.updateList(list);
  }

  private onStatusChip(key: string): void {
    this.statusFilter = this.statusFilter === key ? 'all' : key;
    this.applyFilter();
  }

  private isFilterActive(key: string): boolean {
    if (key === 'all') {
      return this.statusFilter === 'all' && this.originFilter === 'all';
    }
    return this.originFilter === key;
  }

  private onFilterChip(key: string): void {
    if (key === 'all') {
      this.statusFilter = 'all';
      this.originFilter = 'all';
    } else {
      this.originFilter = this.originFilter === key ? 'all' : key;
    }
    this.applyFilter();
  }

  private async markAsClaimed(item: TimelineItem): Promise<void> {
    try {
      await Store.markClaimed({
        id: item.id,
        title: item.title,
        imageUrl: item.imageUrl,
        slug: item.slug,
        claimedAt: Date.now(),
        source: 'manual-confirm'
      });
      await this.loadRecords();
    } catch (error) {
      // 记录失败保持原状态
    }
  }

  private async removeRecord(item: TimelineItem): Promise<void> {
    await Store.remove(item.id);
    await this.loadRecords();
  }

  private twoDigits(value: number): string {
    return value < 10 ? `0${value}` : `${value}`;
  }

  private formatClock(timestamp: number): string {
    const date: Date = new Date(timestamp);
    return `${date.getMonth() + 1}月${date.getDate()}日 ${this.twoDigits(date.getHours())}:${this.twoDigits(date.getMinutes())}`;
  }

  private groupTitle(item: TimelineItem, index: number): string {
    if (index === 0) {
      const first: Date = new Date(item.anchorTime);
      return `${first.getFullYear()}年${first.getMonth() + 1}月${first.getDate()}日`;
    }
    const prev: Date = new Date(this.items[index - 1].anchorTime);
    const cur: Date = new Date(item.anchorTime);
    if (cur.getFullYear() !== prev.getFullYear()
      || cur.getMonth() !== prev.getMonth()
      || cur.getDate() !== prev.getDate()) {
      return `${cur.getFullYear()}年${cur.getMonth() + 1}月${cur.getDate()}日`;
    }
    return '';
  }

  private statusLabel(item: TimelineItem): string {
    if (item.status === 'claimed') {
      return '已领取';
    }
    if (item.status === 'missed') {
      return '已过期 · 未记录';
    }
    if (item.status === 'available') {
      return '可领取 · 未记录';
    }
    return '即将开始';
  }

  private originLabel(item: TimelineItem): string {
    if (item.origin === 'builtin') {
      return '历史限免';
    }
    if (item.origin === 'observed') {
      return '本机记录';
    }
    return '手动记录';
  }

  private originColor(item: TimelineItem): string {
    if (item.origin === 'builtin') {
      return Theme.PURPLE;
    }
    if (item.origin === 'observed') {
      return Theme.ACCENT;
    }
    return Theme.TEXT_SUB;
  }

  private originBg(item: TimelineItem): string {
    if (item.origin === 'builtin') {
      return Theme.PURPLE_SOFT;
    }
    if (item.origin === 'observed') {
      return Theme.ACCENT_SOFT;
    }
    return Theme.SURFACE_3;
  }

  private statusColor(item: TimelineItem): string {
    if (item.status === 'claimed') {
      return Theme.ACCENT;
    }
    if (item.status === 'missed') {
      return Theme.TEXT_MUTED;
    }
    if (item.status === 'available') {
      return Theme.WARN;
    }
    return Theme.INFO;
  }

  private statusBg(item: TimelineItem): string {
    if (item.status === 'claimed') {
      return Theme.ACCENT_SOFT;
    }
    if (item.status === 'missed') {
      return Theme.SURFACE_3;
    }
    if (item.status === 'available') {
      return Theme.WARN_SOFT;
    }
    return Theme.INFO_SOFT;
  }

  private cardBg(item: TimelineItem): string {
    return item.status === 'missed' ? '#11161D' : Theme.SURFACE;
  }

  private windowText(item: TimelineItem): string {
    if (!item.fromHistory) {
      return '手动记录 · 无窗口信息';
    }
    const duration: string = item.windowHours <= 24.5
      ? `${Math.round(item.windowHours)} 小时限时`
      : `${Math.round(item.windowHours / 24)} 天窗口`;
    const prefix: string = item.origin === 'builtin' ? '档案日期' : '领取窗口';
    return `${prefix} ${this.formatClock(item.startDate)} → ${this.formatClock(item.endDate)} · ${duration}${item.origin === 'builtin' ? '（按档期推算）' : ''}`;
  }

  private detailText(item: TimelineItem): string {
    if (item.status === 'claimed') {
      return `记录于 ${this.formatClock(item.claimedAt)} · 本地手动确认`;
    }
    if (item.status === 'missed') {
      return '当时免费已结束，未记录领取；若当时领过可补记';
    }
    if (item.status === 'available') {
      return '仍在领取窗口内，去发现页领取后可记录';
    }
    return '尚未开始，到点后可在发现页查看';
  }

  @Builder
  statChip(label: string, count: number, color: string, bg: string, key: string) {
    Button() {
      Row() {
        Text(`${count}`)
          .fontSize(14)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.statusFilter === key ? '#0B0E13' : color)
        Text(` ${label}`)
          .fontSize(10)
          .fontColor(this.statusFilter === key ? '#0B0E13' : Theme.TEXT_SUB)
      }
    }
    .padding({ left: 10, right: 10, top: 6, bottom: 6 })
    .backgroundColor(this.statusFilter === key ? Theme.ACCENT : bg)
    .borderRadius(12)
    .margin({ right: 8, bottom: 6 })
    .onClick(() => {
      this.onStatusChip(key);
    })
  }

  @Builder
  filterChip(label: string, key: string) {
    Button(label)
      .fontSize(12)
      .fontWeight(this.isFilterActive(key) ? FontWeight.Bold : FontWeight.Normal)
      .fontColor(this.isFilterActive(key) ? '#0B0E13' : Theme.TEXT_SUB)
      .backgroundColor(this.isFilterActive(key) ? Theme.ACCENT : Theme.SURFACE_3)
      .padding({ left: 14, right: 14, top: 7, bottom: 7 })
      .borderRadius(16)
      .margin({ right: 8, bottom: 8 })
      .onClick(() => {
        this.onFilterChip(key);
      })
  }

  @Builder
  itemRow(item: TimelineItem, index: number) {
    Column() {
      if (this.groupTitle(item, index) !== '') {
        Text(this.groupTitle(item, index))
          .fontSize(13)
          .fontWeight(FontWeight.Bold)
          .fontColor(Theme.TEXT_SUB)
          .width('100%')
          .margin({ top: 16, bottom: 10 })
      }

      Row() {
        // 时间轴节点：已领取为实心，其余为空心
        Column()
          .width(10)
          .height(10)
          .borderRadius(5)
          .backgroundColor(item.status === 'claimed' ? this.statusColor(item) : Theme.BG)
          .border({ width: 2, color: this.statusColor(item) })
          .margin({ right: 10, top: 12 })

        Column() {
          Row() {
            Text(item.title)
              .fontSize(15)
              .fontWeight(FontWeight.Bold)
              .fontColor(item.status === 'missed' ? Theme.TEXT_SUB : Theme.TEXT)
              .maxLines(2)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .layoutWeight(1)
            Text(this.statusLabel(item))
              .fontSize(10)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.statusColor(item))
              .backgroundColor(this.statusBg(item))
              .padding({ left: 8, right: 8, top: 3, bottom: 3 })
              .borderRadius(10)
              .margin({ left: 8 })
          }
          .width('100%')

          Row() {
            Text(this.originLabel(item))
              .fontSize(10)
              .fontColor(this.originColor(item))
              .backgroundColor(this.originBg(item))
              .padding({ left: 7, right: 7, top: 2, bottom: 2 })
              .borderRadius(4)
            if (item.isDailyLimited) {
              Text('24h 限时')
                .fontSize(10)
                .fontColor(Theme.DANGER)
                .margin({ left: 6 })
            }
          }
          .width('100%')
          .margin({ top: 7 })

          // 时间线所有卡片（含无官方封面的历史限免）统一走同一居中裁剪组件：
          // 有图则居中裁剪显示，无图则显示标题渐变/深色占位，未领取条目淡化
          CoverImage({
            url: item.imageUrl,
            coverHeight: COVER_THUMB_HEIGHT,
            radius: COVER_THUMB_RADIUS,
            dim: item.status !== 'claimed',
            placeholderTitle: item.title
          })
            .margin({ top: 8 })

          Text(this.windowText(item))
            .fontSize(11)
            .fontColor(Theme.TEXT_SUB)
            .margin({ top: 8 })
            .width('100%')

          Text(this.detailText(item))
            .fontSize(11)
            .fontColor(Theme.TEXT_MUTED)
            .margin({ top: 3 })
            .width('100%')

          Row() {
            if (item.status !== 'claimed') {
              Button('补记为已领取')
                .fontSize(11)
                .fontWeight(FontWeight.Bold)
                .height(30)
                .backgroundColor(Theme.ACCENT)
                .fontColor('#0B0E13')
                .borderRadius(15)
                .onClick(() => this.markAsClaimed(item))
            }
            Blank()
            if (item.status === 'claimed') {
              Text('✕')
                .fontSize(14)
                .fontColor(Theme.TEXT_MUTED)
                .padding({ left: 8, right: 4 })
                .onClick(() => this.removeRecord(item))
            }
          }
          .width('100%')
          .margin({ top: 8 })
        }
        .layoutWeight(1)
        .padding(12)
        .backgroundColor(this.cardBg(item))
        .borderRadius(14)
        .border({ width: 0.5, color: Theme.BORDER })
      }
      .width('100%')
      .alignItems(VerticalAlign.Top)
    }
    .width('100%')
    .margin({ bottom: 10 })
  }

  build() {
    Column() {
      Column() {
        Text('YOUR LIBRARY · 历史与领取')
          .fontSize(10)
          .fontWeight(FontWeight.Bold)
          .fontColor(Theme.ACCENT)
        Text('限免游戏时间线')
          .fontSize(28)
          .fontWeight(FontWeight.Bold)
          .fontColor(Theme.TEXT)
          .margin({ top: 6 })
        Text(`共 ${this.allItems.length} 条 · 历史限免 ${this.builtinCount} 条（安装前即有）`)
          .fontSize(12)
          .fontColor(Theme.TEXT_SUB)
          .margin({ top: 3 })
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
      .padding({ left: 20, right: 20, top: 20, bottom: 16 })
      .linearGradient({
        angle: 180,
        colors: [[0.0, 0xFF17362E], [0.65, 0xFF101A1F], [1.0, 0xFF0B0E13]]
      })

      if (this.isLoading) {
        LoadingProgress().width(40).height(40).color(Theme.ACCENT).margin({ top: 120 })
      } else {
        // 筛选栏固定在列表外：不会被滚动手势吞掉点击，状态变化立即可见
        Column() {
          Row() {
            this.statChip('已领取', this.claimedCount, Theme.ACCENT, Theme.ACCENT_SOFT, 'claimed')
            this.statChip('已过期', this.missedCount, Theme.TEXT_SUB, Theme.SURFACE_3, 'missed')
            this.statChip('可领取', this.availableCount, Theme.WARN, Theme.WARN_SOFT, 'available')
            this.statChip('即将开始', this.upcomingCount, Theme.INFO, Theme.INFO_SOFT, 'upcoming')
          }
          .width('100%')
          .margin({ bottom: 10 })

          Row() {
            this.filterChip('全部', 'all')
            this.filterChip('历史限免', 'builtin')
            this.filterChip('本机记录', 'observed')
          }
          .width('100%')
          .margin({ bottom: 8 })

          Text('第一排按状态筛选，第二排按来源筛选（再点一次取消）；实心圆点＝已领取，空心＝未记录；绿＝已领取　灰＝已过期　橙＝可领取　蓝＝即将开始。')
            .fontSize(11)
            .fontColor(Theme.TEXT_MUTED)
            .lineHeight(17)
            .width('100%')
            .margin({ bottom: 6 })

          Text(`当前显示 ${this.visibleCount} 条`)
            .fontSize(11)
            .fontWeight(FontWeight.Bold)
            .fontColor(Theme.ACCENT)
            .width('100%')
            .margin({ bottom: 8 })
        }
        .width('100%')
        .padding({ left: 16, right: 16 })

        List() {
          LazyForEach(this.dataSource, (item: TimelineItem, index: number) => {
            ListItem() {
              this.itemRow(item, index)
            }
          }, (item: TimelineItem) => item.id + item.status + item.anchorTime)

          ListItem() {
            Text('历史限免来自公开社区赠送日期清单（josephmate/EpicFreeGamesList，与 NerdZap 交叉核对），窗口时长按档期推算；Epic 官方不提供历史清单，因此该部分为参考信息，不代表官方精确窗口，也不代表你已领取。')
              .fontSize(11)
              .fontColor(Theme.TEXT_MUTED)
              .margin({ top: 16, bottom: 24 })
              .width('100%')
              .textAlign(TextAlign.Center)
          }
        }
        .width('100%')
        .layoutWeight(1)
        .padding({ left: 16, right: 16 })
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Theme.BG)
  }
}
