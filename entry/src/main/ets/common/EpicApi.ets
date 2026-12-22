// 仅使用 Epic 公开的、无需鉴权的促销查询接口。
// 不提交任何订单、不携带任何用户凭据。
import { http } from '@kit.NetworkKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { FreeGame } from './Model';

const FREE_GAMES_URL: string =
  'https://store-site-backend-static-ipv4.ak.epicgames.com/freeGamesPromotions?locale=zh-CN&country=CN&allowCountries=CN';

interface KeyImage {
  type: string;
  url: string;
}

interface DiscountSetting {
  discountType: string;
  discountPercentage: number;
}

interface PromoOffer {
  startDate: string;
  endDate: string;
  discountSetting: DiscountSetting;
}

interface PromoOfferGroup {
  promotionalOffers: PromoOffer[];
}

// 实测接口字段为 upcomingPromotionalOffers；upcomingPromotions 仅作兼容兜底。
interface Promotions {
  promotionalOffers: PromoOfferGroup[];
  upcomingPromotionalOffers?: PromoOfferGroup[];
  upcomingPromotions?: PromoOfferGroup[];
}

interface PromoWindow {
  offer: PromoOffer;
  isUpcoming: boolean;
}

interface OfferMapping {
  pageSlug: string;
  pageType: string;
  offer: OfferBrief;
}

interface OfferBrief {
  id: string;
  namespace: string;
}

interface StoreElement {
  id: string;
  title: string;
  keyImages: KeyImage[];
  productSlug: string;
  urlSlug: string;
  namespace: string;
  promotions: Promotions;
  offerMappings: OfferMapping[];
}

interface SearchStore {
  elements: StoreElement[];
}

interface Catalog {
  searchStore: SearchStore;
}

interface ResponseData {
  Catalog: Catalog;
}

interface ApiResponse {
  data: ResponseData;
}

export class EpicApi {
  /**
   * 拉取当前与即将免费的列表。公开接口，无需登录。
   */
  static async fetchFreeGames(): Promise<FreeGame[]> {
    return new Promise<FreeGame[]>((resolve: (value: FreeGame[]) => void, reject: (reason: Error) => void) => {
      const request = http.createHttp();
      request.request(
        FREE_GAMES_URL,
        {
          method: http.RequestMethod.GET,
          expectDataType: http.HttpDataType.STRING,
          connectTimeout: 15000,
          readTimeout: 15000
        },
        (err: BusinessError, data: http.HttpResponse) => {
          request.destroy();
          if (err) {
            reject(new Error(`网络请求失败: ${err.code} ${err.message}`));
            return;
          }
          if (data.responseCode !== 200) {
            reject(new Error(`接口返回 ${data.responseCode}`));
            return;
          }
          try {
            const parsed: ApiResponse = JSON.parse(data.result as string) as ApiResponse;
            resolve(EpicApi.parse(parsed));
          } catch (parseError) {
            reject(new Error('数据解析失败'));
          }
        }
      );
    });
  }

  /**
   * 解析促销数据：保留每个 100% 折扣窗口（含多窗口与预告），
   * 并记录精确起止时间、窗口时长，供 UI 判断当日限免与倒计时。
   */
  static parse(response: ApiResponse): FreeGame[] {
    const result: FreeGame[] = [];
    const elements: StoreElement[] = response?.data?.Catalog?.searchStore?.elements ?? [];
    const now: number = Date.now();

    for (const element of elements) {
      const promotions: Promotions = element.promotions;
      if (promotions === undefined || promotions === null) {
        continue;
      }

      const windows: PromoWindow[] = [];

      // 当前可领取窗口：全部收集，不再取第一个就 break
      const currentGroups: PromoOfferGroup[] = promotions.promotionalOffers ?? [];
      for (const group of currentGroups) {
        for (const offer of group.promotionalOffers ?? []) {
          if (EpicApi.isFullDiscount(offer) && new Date(offer.endDate).getTime() > now) {
            windows.push({ offer: offer, isUpcoming: false });
          }
        }
      }

      // 预告窗口：实测字段 upcomingPromotionalOffers
      const upcomingGroups: PromoOfferGroup[] =
        promotions.upcomingPromotionalOffers ?? promotions.upcomingPromotions ?? [];
      for (const group of upcomingGroups) {
        for (const offer of group.promotionalOffers ?? []) {
          if (EpicApi.isFullDiscount(offer) && new Date(offer.startDate).getTime() > now) {
            windows.push({ offer: offer, isUpcoming: true });
          }
        }
      }

      if (windows.length === 0) {
        continue;
      }

      let namespace: string = element.namespace;
      let offerId: string = element.id;
      const mappings: OfferMapping[] = element.offerMappings ?? [];
      for (const mapping of mappings) {
        if (mapping.offer !== undefined && mapping.offer.namespace !== undefined) {
          namespace = mapping.offer.namespace;
          offerId = mapping.offer.id;
          break;
        }
      }

      // 封面取 Epic 官方横版主视觉（OfferImageWide / DieselGameBoxWide）：
      // 竖版 1200x1600 大图在弱网下易下载不完整而出现半张残图，且 contain 会在卡片里留大片黑边；
      // 改取横版图并配合 ImageFit.Cover 居中裁剪填满卡片。
      let imageUrl: string = '';
      const images: KeyImage[] = element.keyImages ?? [];
      for (const image of images) {
        if (image.type === 'OfferImageWide' || image.type === 'DieselGameBoxWide' ||
            image.type === 'DieselStoreFrontWide' || image.type === 'DieselGameBox' || image.type === 'Thumbnail') {
          imageUrl = image.url;
          break;
        }
      }
      if (imageUrl === '' && images.length > 0) {
        imageUrl = images[0].url;
      }

      // 神秘游戏的 productSlug 是占位符 "[]"，改用 urlSlug 并在 UI 层跳转到免费游戏页
      const productSlug: string = element.productSlug;
      const slug: string = (productSlug !== '' && productSlug !== '[]') ? productSlug : element.urlSlug;

      for (const item of windows) {
        const start: number = new Date(item.offer.startDate).getTime();
        const end: number = new Date(item.offer.endDate).getTime();
        const windowHours: number = (end - start) / 3600000;
        const game: FreeGame = {
          id: `${namespace}:${offerId}:${start}`,
          title: element.title,
          imageUrl: imageUrl,
          slug: slug,
          namespace: namespace,
          offerId: offerId,
          startDate: start,
          endDate: end,
          windowHours: windowHours,
          isDailyLimited: windowHours <= 24.5,
          isFreeNow: !item.isUpcoming && start <= now,
          isUpcoming: item.isUpcoming
        };
        result.push(game);
      }
    }

    // 当前可领取在前 → 当日限免在前 → 结束时间升序（越紧急越靠前）
    result.sort((a: FreeGame, b: FreeGame) => {
      if (a.isFreeNow !== b.isFreeNow) {
        return a.isFreeNow ? -1 : 1;
      }
      if (a.isFreeNow && (a.isDailyLimited !== b.isDailyLimited)) {
        return a.isDailyLimited ? -1 : 1;
      }
      return a.endDate - b.endDate;
    });
    return result;
  }

  static isFullDiscount(offer: PromoOffer): boolean {
    const setting: DiscountSetting | undefined = offer?.discountSetting;
    if (setting === undefined) {
      return false;
    }
    // 只接受 PERCENTAGE 且 100% 折扣，避免把限时打折误判为免费
    return setting.discountType === 'PERCENTAGE' && setting.discountPercentage === 0;
  }
}
