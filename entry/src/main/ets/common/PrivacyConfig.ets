// 上架合规信息集中配置：修改后只需重新编译，无需改动各页面。
export class PrivacyConfig {
  static readonly APP_NAME: string = 'E宝限免助手';
  /** 公开署名：不展示个人真实姓名，可按需自行填写 */
  static readonly DEVELOPER_NAME: string = '个人开发者';
  static readonly BUNDLE_NAME: string = 'com.epicfreeradar.app';

  /** 隐私政策托管链接（HTTPS）。部署后填入；为空时应用内直接展示 rawfile 副本。 */
  static readonly PRIVACY_POLICY_URL: string = '';

  /** 工信部 APP 备案号。备案通过后填入；为空时关于页不显示备案行。 */
  static readonly BEIAN_NO: string = '';
  static readonly BEIAN_URL: string = 'https://beian.miit.gov.cn/';

  /** 联系邮箱。默认为空，公开版本不展示个人邮箱，反馈走项目 GitHub Issues。 */
  static readonly CONTACT_EMAIL: string = '';

  static readonly POLICY_EFFECTIVE_DATE: string = '2026 年 12 月 22 日';
}
