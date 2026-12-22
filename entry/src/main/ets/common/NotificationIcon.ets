// 通知栏单色小图标：把 media 中的白色镂空 PNG 解码成 image.PixelMap。
// SDK（api/notification/notificationRequest.d.ts）规定 NotificationRequest.smallIcon?: image.PixelMap，
// 推荐 128×128、像素字节不超过 192KB；通知栏会按系统主题给该蒙版着色。
// 因此 notification_small_icon.png 只含纯白 + alpha 镂空，不含彩色或底色。
import { image } from '@kit.ImageKit';
import { common } from '@kit.AbilityKit';

export class NotificationIcon {
  /** 由调用方传入 $r('app.media.notification_small_icon')，避免在非 UI 文件里直接引用资源。 */
  static async load(context: common.Context, icon: Resource): Promise<image.PixelMap> {
    const bytes: Uint8Array = await context.resourceManager.getMediaContent(icon);
    const buffer: ArrayBuffer = new ArrayBuffer(bytes.byteLength);
    new Uint8Array(buffer).set(bytes);
    const source: image.ImageSource = image.createImageSource(buffer);
    return await source.createPixelMap({ desiredPixelFormat: image.PixelMapFormat.RGBA_8888 });
  }
}
