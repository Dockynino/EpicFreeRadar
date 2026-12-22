// 封面统一组件：把「居中裁剪（center crop）」作为 App 内的显式实现，而不是依赖默认行为。
// ArkUI 的 Image 没有 object-position 属性；ImageFit.Cover 即「保持宽高比缩放 + 居中裁剪」，
// 与预览页 object-fit:cover + object-position:50% 50% 行为一致：溢出部分从上下/左右中心等量裁掉，主体留在画面中央。
// 底层深色占位保证网络图加载失败时不会露出破图或白块；无官方封面的卡片也走这里显示标题占位。
// App 内所有卡片封面（发现页各档期卡片、时间线各状态卡片）统一由此组件渲染，尺寸规范集中在此。

/** 统一的封面尺寸规范，各页面引用而不各自写魔法数字 */
export const COVER_CARD_HEIGHT: number = 168;
export const COVER_THUMB_HEIGHT: number = 96;
export const COVER_CARD_RADIUS: number = 14;
export const COVER_THUMB_RADIUS: number = 10;

@Component
export struct CoverImage {
  @Prop url: string = '';
  @Prop coverHeight: number = COVER_CARD_HEIGHT;
  @Prop radius: number = COVER_CARD_RADIUS;
  @Prop topOnly: boolean = false;
  @Prop dim: boolean = false;
  @Prop placeholderTitle: string = '';

  build() {
    Stack({ alignContent: Alignment.Center }) {
      // 占位层：图片未加载 / 加载失败 / 无官方封面时可见，显示游戏名而非空白或破图
      Column() {
        if (this.placeholderTitle !== '') {
          Text(this.placeholderTitle)
            .fontSize(14)
            .fontWeight(FontWeight.Bold)
            .fontColor('#D9FFFFFF')
            .maxLines(2)
            .textAlign(TextAlign.Center)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .padding({ left: 16, right: 16 })
        }
      }
      .width('100%')
      .height(this.coverHeight)
      .backgroundColor('#202C3C')
      .border({ width: 0.5, color: '#3B4B60' })
      .justifyContent(FlexAlign.Center)

      if (this.url !== '') {
        Image(this.url)
          .width('100%')
          .height(this.coverHeight)
          // 居中裁剪：等比缩放填满容器，中心对齐裁掉溢出部分
          .objectFit(ImageFit.Cover)
          .opacity(this.dim ? 0.55 : 1)
      }
    }
    .width('100%')
    .height(this.coverHeight)
    .borderRadius({
      topLeft: this.radius,
      topRight: this.radius,
      bottomLeft: this.topOnly ? 0 : this.radius,
      bottomRight: this.topOnly ? 0 : this.radius
    })
    // 裁剪到圆角范围内，避免图片溢出卡片
    .clip(true)
  }
}
