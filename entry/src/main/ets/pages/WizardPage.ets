// entry/src/main/ets/pages/WizardPage.ets

import { mediaquery, promptAction, router } from '@kit.ArkUI'
import { Theme, ThemeColors, ThemeMode } from '../core/ui/themes/Theme'
import { PageTheme } from '../core/ui/PageTheme'
import {
  STORAGE_KEY_APP_FOREGROUND_TICK,
  STORAGE_KEY_APP_THEME,
  STORAGE_KEY_BREAKPOINT,
  STORAGE_KEY_LANGUAGE,
  STORAGE_KEY_LANGUAGE_OVERRIDE,
  STORAGE_KEY_THEME_MODE
} from '../core/common/StorageKeys'
import { AsrShadowRule, CalculationMethod } from '../prayer/PrayerTimeCalculator'
import { SettingsHelper } from '../settings/SettingsHelper'
import { LocationData, LocationHelper } from '../location/LocationUtils'
import { CalculationSource, LocationMode, PickerItem } from '../settings/SettingsModels'
import { L } from '../i18n/LocalizationHelper'
import { NavHelper } from '../core/util/NavHelper'
import { PrivacyPolicyProvider } from '../legal/PrivacyPolicy'
import { Breakpoints } from '../core/layout/Breakpoints'
import { FALLBACK_LOCATION, LocationCache } from '../location/LocationCache'
import { common, Want } from '@kit.AbilityKit'
import { CalendarReminderHelper } from '../hijricalendar/CalendarReminderHelper'
import { NotificationHelper } from '../core/notifications/NotificationHelper'
import { ThemeService } from '../core/ui/themes/ThemeService'
import { AppThemeJson } from '../core/ui/themes/ThemeModels'
import { LanguageService } from '../i18n/LanguageService'

const TOTAL_STEPS = 6

interface LanguageOption {
  id: string
  nativeName: string // language's own name — unchanged across UI languages
  localizedName: string // language's name in the current UI language
}

interface ThemeOption {
  id: string
  nameKey: string
  descKey: string
}

@Entry
@Component
struct WizardPage {
  private static readonly MAX_NOTIF_ATTEMPTS = 3;
  @StorageLink(STORAGE_KEY_THEME_MODE) @Watch('onThemeModeChanged') themeMode: string = ThemeMode.SYSTEM;
  @StorageLink(STORAGE_KEY_LANGUAGE) @Watch('onLanguageChanged') appLanguage: string =
    LanguageService.defaultLanguage();
  @StorageLink(STORAGE_KEY_LANGUAGE_OVERRIDE) @Watch('onLanguageOverrideChanged') languageOverride: string = 'system';
  @StorageLink(STORAGE_KEY_APP_THEME) @Watch('onAppThemeChanged') appTheme: string = '';
  @StorageLink(STORAGE_KEY_APP_FOREGROUND_TICK) @Watch('onAppForegrounded') appForegroundTick: number = 0;
  @StorageLink(STORAGE_KEY_BREAKPOINT) breakpoint: string = 'sm';
  @State colors: ThemeColors = PageTheme.compute(ThemeMode.LIGHT);
  @State step: number = 0;
  @State selectedLanguage: string = LanguageService.defaultLanguage();
  @State privacyAccepted: boolean = false;
  @State selectedTheme: string = '';
  @State locationMode: LocationMode = LocationMode.GPS;
  @State manualLat: string = '';
  @State manualLng: string = '';
  @State manualCity: string = '';
  @State isGettingLocation: boolean = false;
  @State locationStatus: string = 'idle';
  @State detectedCity: string = '';
  @State calcMethod: CalculationMethod = CalculationMethod.KARACHI;
  @State asrRule: AsrShadowRule = AsrShadowRule.STANDARD;
  @State calcSource: CalculationSource = CalculationSource.LOCAL;
  @State showMethodPicker: boolean = false;
  @State showAsrPicker: boolean = false;
  @State showSourcePicker: boolean = false;
  @State notifMasterEnabled: boolean = false;
  @State notifRequesting: boolean = false;
  @State private usedDefaultLocation: boolean = false;
  @State private currentLanguage: string = LanguageService.defaultLanguage();
  private systemDarkListener: mediaquery.MediaQueryListener | null = null;
  @State private notificationPermissionAttempts: number = 0;
  @State private privacyPolicyText: string = '';
  @State private showOfflinePrivacyPolicy: boolean = false;

  async aboutToAppear(): Promise<void> {
    this.currentLanguage = this.appLanguage
    this.selectedLanguage = this.languageOverride
    this.selectedTheme = this.appTheme
    this.colors = PageTheme.compute(this.themeMode)
    this.systemDarkListener = PageTheme.installSystemListener(this.themeMode, (c) => {
      this.colors = c
    })
    await this.reloadDefaults()
    const notificationSettings = await SettingsHelper.getNotificationSettings()
    this.notifMasterEnabled = notificationSettings.masterEnabled
    await this.loadPrivacyPolicy()
  }

  aboutToDisappear(): void {
    PageTheme.uninstallSystemListener(this.systemDarkListener)
    this.systemDarkListener = null
  }

  onPageShow(): void {
    this.currentLanguage = this.appLanguage
    this.colors = PageTheme.compute(this.themeMode)
  }

  pageTransition() {
    PageTransitionEnter({ type: RouteType.Push, duration: 300, curve: Curve.Friction }).opacity(0)
    PageTransitionExit({ type: RouteType.Push, duration: 300, curve: Curve.Friction }).opacity(0)

    PageTransitionEnter({ type: RouteType.Pop, duration: 300, curve: Curve.Friction }).opacity(0)
    PageTransitionExit({ type: RouteType.Pop, duration: 300, curve: Curve.Friction }).opacity(0)
  }

  build() {
    Stack() {
      Column().width('100%').height('100%').backgroundColor(this.colors.primaryGreen)

      Column() {
        this.ProgressHeader()

        Row() {
          Column() {
            this.StepIntro()

            if (this.step === 0) {
              this.LanguageStep()
            } else if (this.step === 1) {
              this.PrivacyStep()
            } else if (this.step === 2) {
              this.ThemeStep()
            } else if (this.step === 3) {
              this.LocationStep()
            } else if (this.step === 4) {
              this.ConventionStep()
            } else if (this.step === 5) {
              this.NotificationsStep()
            }
          }.width('100%').constraintSize({ maxWidth: Breakpoints.maxContentWidth(this.breakpoint) }).layoutWeight(1)
        }.width('100%').justifyContent(FlexAlign.Center).layoutWeight(1)

        Row() {
          Column() {
            this.Footer()
          }.width('100%').constraintSize({ maxWidth: Breakpoints.maxContentWidth(this.breakpoint) })
        }.width('100%').justifyContent(FlexAlign.Center)
      }.width('100%').height('100%')

      if (this.showMethodPicker) {
        this.PickerOverlay(this.tr('convention'), $r('app.media.ic_nav_mosque'),
          SettingsHelper.buildMethodPickerItems(this.calcMethod), (id: string) => {
            this.pickMethod(id)
          }, () => {
            this.showMethodPicker = false
          })
      }
      if (this.showAsrPicker) {
        this.PickerOverlay(this.tr('madhab'), $r('app.media.ic_asr_rule'),
          SettingsHelper.buildAsrPickerItems(this.asrRule), (id: string) => {
            this.pickAsrRule(id)
          }, () => {
            this.showAsrPicker = false
          })
      }
      if (this.showSourcePicker) {
        this.PickerOverlay(this.tr('source'), $r('app.media.ic_language'),
          SettingsHelper.buildSourcePickerItems(this.calcSource), (id: string) => {
            this.pickSource(id)
          }, () => {
            this.showSourcePicker = false
          })
      }

      if (this.showOfflinePrivacyPolicy) {
        this.OfflinePrivacyPolicyOverlay()
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(this.colors.primaryGreen)
    .direction(this.isRtl() ? Direction.Rtl : Direction.Ltr)
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
  }

  @Builder
  StepIntro() {
    Column() {
      Row({ space: 10 }) {
        Text(`${this.step + 1}`)
          .fontSize(12)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.colors.textOnAccent)
          .width(28)
          .height(28)
          .textAlign(TextAlign.Center)
          .backgroundColor(this.colors.accentGold)
          .borderRadius(14)
          .direction(Direction.Ltr)

        Text(this.stepTitle())
          .fontSize(this.isTablet() ? 30 : 26)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.colors.textWhite)
          .layoutWeight(1)
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
      }.width('100%').alignItems(VerticalAlign.Center)

      Text(this.stepDescription())
        .fontSize(14)
        .fontColor(this.colors.textMuted)
        .width('100%')
        .margin({ top: 8 })
        .lineHeight(21)
        .maxLines(3)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
    }.width('100%').padding({
      left: this.isTablet() ? 32 : 24,
      right: this.isTablet() ? 32 : 24,
      top: 4,
      bottom: 18
    }).alignItems(HorizontalAlign.Start)
  }

  @Builder
  NotificationsStep() {
    Scroll() {
      Column() {
        Column() {
          Row() {
            Row() {
              Image($r('app.media.ic_check')).width(28).height(28).fillColor(this.colors.accentGold)
            }
            .width(56)
            .height(56)
            .justifyContent(FlexAlign.Center)
            .alignItems(VerticalAlign.Center)
            .backgroundColor(this.colors.tintSoft)
            .borderRadius(18)
            .border({ width: 1, color: this.colors.borderSoft })
          }.width('100%').justifyContent(FlexAlign.Center)

          Text(this.tr('notif_step_title'))
            .fontSize(20)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.colors.textWhite)
            .textAlign(TextAlign.Center)
            .width('100%')
            .margin({ top: 16 })

          Text(this.tr('notif_step_desc'))
            .fontSize(13)
            .fontColor(this.colors.textMuted)
            .textAlign(TextAlign.Center)
            .lineHeight(20)
            .width('100%')
            .margin({ top: 8 })

          if (this.notifMasterEnabled) {
            Row({ space: 10 }) {
              Image($r('app.media.ic_check')).width(20).height(20).fillColor(this.colors.accentGold)
              Text(this.tr('notifications_master'))
                .fontSize(15)
                .fontWeight(FontWeight.Bold)
                .fontColor(this.colors.accentGold)
            }
            .width('100%')
            .height(54)
            .margin({ top: 22 })
            .backgroundColor(this.colors.tintSoft)
            .borderRadius(16)
            .border({ width: 1, color: this.colors.borderMedium })
            .justifyContent(FlexAlign.Center)
          } else {
            Button() {
              if (this.notifRequesting) {
                LoadingProgress().width(24).height(24).color(this.colors.textOnAccent)
              } else {
                Text(this.tr('notifications_master'))
                  .fontSize(15)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(this.colors.textOnAccent)
              }
            }
            .width('100%')
            .height(54)
            .margin({ top: 22 })
            .backgroundColor(this.colors.accentGold)
            .borderRadius(16)
            .enabled(!this.notifRequesting)
            .onClick(() => {
              this.toggleNotifications(true)
            })
          }
        }
        .width('100%')
        .padding(this.isTablet() ? 28 : 22)
        .backgroundColor(this.colors.cardDark)
        .borderRadius(24)
        .border({ width: 1, color: this.colors.borderSoft })
        .shadow({
          radius: 18,
          color: this.colors.shadowCard,
          offsetX: 0,
          offsetY: 6
        })
      }.width('100%').padding({
        left: this.isTablet() ? 32 : 24, right: this.isTablet() ? 32 : 24, bottom: 24
      })
    }.layoutWeight(1).width('100%').scrollBar(BarState.Auto).edgeEffect(EdgeEffect.Spring)
  }

  @Builder
  ProgressHeader() {
    Column() {
      Row() {
        Row() {
          Image($r('app.media.ic_chevron_right'))
            .width(18)
            .height(18)
            .fillColor(this.step === 0 ? this.colors.textMuted : this.colors.textWhite)
            .rotate({ angle: 180 })
        }
        .width(42)
        .height(42)
        .justifyContent(FlexAlign.Center)
        .alignItems(VerticalAlign.Center)
        .borderRadius(21)
        .backgroundColor(this.step === 0 ? 'transparent' : this.colors.tintSoft)
        .border({ width: 1, color: this.step === 0 ? 'transparent' : this.colors.borderSoft })
        .enabled(this.step > 0)
        .opacity(this.step === 0 ? 0.35 : 1)
        .onClick(() => {
          this.goBack()
        })

        Blank()

        Row({ space: 6 }) {
          Text(this.tr('wizard_step')).fontSize(11).fontColor(this.colors.textMuted).letterSpacing(0.8)
          Text(`${this.step + 1} / ${TOTAL_STEPS}`)
            .fontSize(12)
            .fontColor(this.colors.accentGold)
            .fontWeight(FontWeight.Bold)
            .direction(Direction.Ltr)
        }
        .padding({
          left: 12,
          right: 12,
          top: 8,
          bottom: 8
        })
        .backgroundColor(this.colors.tintSubtle)
        .borderRadius(16)
        .border({ width: 1, color: this.colors.borderSoft })
      }.width('100%').alignItems(VerticalAlign.Center).direction(Direction.Ltr)

      Row() {
        ForEach([0, 1, 2, 3, 4, 5], (index: number) => {
          Row()
            .height(4)
            .layoutWeight(1)
            .borderRadius(2)
            .backgroundColor(index <= this.step ? this.colors.accentGold : this.colors.tintMedium)
            .margin({ right: index < TOTAL_STEPS - 1 ? 5 : 0 })
        }, (index: number): string => `wizard-progress-${index}`)
      }.width('100%').margin({ top: 12 }).direction(Direction.Ltr)
    }
    .width('100%')
    .padding({
      left: 18,
      right: 18,
      top: 14,
      bottom: 14
    })
  }

  @Builder
  LanguageStep() {
    Scroll() {
      Column() { // Welcome Banner
        Column() {
          Text(this.tr('wizard_welcome_title'))
            .fontSize(15)
            .fontColor(this.colors.accentGold)
            .fontWeight(FontWeight.Medium)
            .width('100%')
          Text(this.tr('wizard_welcome_desc'))
            .fontSize(12)
            .fontColor(this.colors.textMuted)
            .width('100%')
            .margin({ top: 4 })
            .lineHeight(18)
        }
        .width('100%')
        .padding(14)
        .backgroundColor(this.colors.tintSubtle)
        .borderRadius(12)
        .border({ width: 1, color: this.colors.borderSoft })
        .margin({ bottom: 16 })
        .alignItems(HorizontalAlign.Start)

        // Language Options
        ForEach(this.getLanguageOptions(), (opt: LanguageOption) => {
          Row({ space: 14 }) {
            Column() {
              Text(opt.nativeName)
                .fontSize(18)
                .fontWeight(FontWeight.Bold)
                .fontColor(this.colors.textWhite)
                .width('100%')

              Text(opt.localizedName).fontSize(11).fontColor(this.colors.textMuted).margin({ top: 2 }).width('100%')
            }.alignItems(HorizontalAlign.Start).layoutWeight(1)

            Stack() {
              if (opt.id === this.selectedLanguage) {
                Row().width(12).height(12).borderRadius(6).backgroundColor(this.colors.accentGold)
              }
            }
            .width(24)
            .height(24)
            .borderRadius(12)
            .border({
              width: opt.id === this.selectedLanguage ? 2 : 1.5,
              color: opt.id === this.selectedLanguage ? this.colors.accentGold : this.colors.borderStrong
            })
            .alignContent(Alignment.Center)
            .flexShrink(0)
          }
          .width('100%')
          .padding({
            top: 16,
            bottom: 16,
            left: 16,
            right: 16
          })
          .backgroundColor(this.colors.cardDark)
          .borderRadius(18)
          .border({
            width: 1,
            color: opt.id === this.selectedLanguage ? this.colors.accentGold : this.colors.borderSoft
          })
          .shadow({
            radius: opt.id === this.selectedLanguage ? 14 : 8,
            color: this.colors.shadowCard,
            offsetX: 0,
            offsetY: 4
          })
          .margin({ bottom: 10 })
          .onClick(() => {
            this.pickLanguage(opt.id)
          })
        }, (opt: LanguageOption): string => `wizard-language-${opt.id}`)

        // Supported Languages Hint
        Text(this.tr('lang_supported_hint'))
          .fontSize(11)
          .fontColor(this.colors.textMuted)
          .textAlign(TextAlign.Center)
          .fontStyle(FontStyle.Italic)
          .width('100%')
          .margin({ top: 12, bottom: 24 })
      }.width('100%').padding({
        left: this.isTablet() ? 32 : 24, right: this.isTablet() ? 32 : 24, bottom: 24
      })
    }.layoutWeight(1).width('100%').scrollBar(BarState.Auto).edgeEffect(EdgeEffect.Spring)
  }

  @Builder
  PrivacyStep() {
    Scroll() {
      Column() { // Clear, lightweight summary. The full legal document remains available
        // through the existing localized browser link below.
        Column() {
          Row() {
            Row() {
              Image($r('app.media.ic_check')).width(26).height(26).fillColor(this.colors.accentGold)
            }
            .width(58)
            .height(58)
            .justifyContent(FlexAlign.Center)
            .alignItems(VerticalAlign.Center)
            .backgroundColor(this.colors.tintSoft)
            .borderRadius(19)
            .border({ width: 1, color: this.colors.borderSoft })
          }.width('100%').justifyContent(FlexAlign.Center)

          Text(this.tr('wizard_privacy_title'))
            .fontSize(20)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.colors.textWhite)
            .textAlign(TextAlign.Center)
            .width('100%')
            .margin({ top: 16 })

          Text(this.tr('wizard_privacy_desc'))
            .fontSize(13)
            .fontColor(this.colors.textMuted)
            .textAlign(TextAlign.Center)
            .lineHeight(20)
            .width('100%')
            .margin({ top: 7 })
        }
        .width('100%')
        .padding({
          left: 20,
          right: 20,
          top: 22,
          bottom: 20
        })
        .backgroundColor(this.colors.cardDark)
        .borderRadius(24)
        .border({ width: 1, color: this.colors.borderSoft })
        .shadow({
          radius: 16,
          color: this.colors.shadowCard,
          offsetX: 0,
          offsetY: 5
        })

        // The policy is opened as a dedicated document instead of being squeezed
        // into a nested scroll area inside onboarding.
        Row({ space: 14 }) {
          Row() {
            Image($r('app.media.ic_chevron_right'))
              .width(18)
              .height(18)
              .fillColor(this.colors.accentGold)
              .rotate({ angle: this.isRtl() ? 180 : 0 })
          }
          .width(42)
          .height(42)
          .justifyContent(FlexAlign.Center)
          .alignItems(VerticalAlign.Center)
          .backgroundColor(this.colors.tintSoft)
          .borderRadius(13)
          .flexShrink(0)

          Column() {
            Text(this.tr('privacy_view_full'))
              .fontSize(15)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.colors.textWhite)
              .width('100%')
            Text(this.tr('wizard_privacy_desc'))
              .fontSize(11)
              .fontColor(this.colors.textMuted)
              .width('100%')
              .maxLines(2)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .margin({ top: 3 })
          }.layoutWeight(1).alignItems(HorizontalAlign.Start)

          Image($r('app.media.ic_chevron_right'))
            .width(16)
            .height(16)
            .fillColor(this.colors.textMuted)
            .rotate({ angle: this.isRtl() ? 180 : 0 })
            .flexShrink(0)
        }
        .width('100%')
        .padding(16)
        .margin({ top: 12 })
        .backgroundColor(this.colors.cardDark)
        .borderRadius(18)
        .border({ width: 1, color: this.colors.borderSoft })
        .alignItems(VerticalAlign.Center)
        .onClick(() => {
          this.showOfflinePrivacyPolicy = true
        })

        // Consent is the primary decision on this step. Keep the whole surface
        // tappable and make its selected state unmistakable.
        Row({ space: 14 }) {
          Stack() {
            if (this.privacyAccepted) {
              Image($r('app.media.ic_check')).width(16).height(16).fillColor(this.colors.textOnAccent)
            }
          }
          .width(30)
          .height(30)
          .borderRadius(10)
          .backgroundColor(this.privacyAccepted ? this.colors.accentGold : this.colors.tintSoft)
          .border({
            width: 1.5, color: this.privacyAccepted ? this.colors.accentGold : this.colors.borderStrong
          })
          .alignContent(Alignment.Center)
          .flexShrink(0)

          Text(this.tr('privacy_agree_label'))
            .fontSize(14)
            .fontWeight(this.privacyAccepted ? FontWeight.Medium : FontWeight.Normal)
            .fontColor(this.colors.textWhite)
            .layoutWeight(1)
            .lineHeight(20)

          if (this.privacyAccepted) {
            Text(this.tr('wizard_next'))
              .fontSize(11)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.colors.accentGold)
              .padding({
                left: 9,
                right: 9,
                top: 5,
                bottom: 5
              })
              .backgroundColor(this.colors.tintSoft)
              .borderRadius(10)
          }
        }
        .width('100%')
        .padding({
          left: 16,
          right: 16,
          top: 17,
          bottom: 17
        })
        .margin({ top: 12 })
        .backgroundColor(this.privacyAccepted ? this.colors.tintSoft : this.colors.cardDark)
        .borderRadius(18)
        .border({
          width: 1, color: this.privacyAccepted ? this.colors.accentGold : this.colors.borderSoft
        })
        .shadow({
          radius: this.privacyAccepted ? 12 : 6,
          color: this.colors.shadowCard,
          offsetX: 0,
          offsetY: 4
        })
        .alignItems(VerticalAlign.Center)
        .onClick(() => {
          this.privacyAccepted = !this.privacyAccepted
        })
      }.width('100%').padding({
        left: this.isTablet() ? 32 : 24, right: this.isTablet() ? 32 : 24, bottom: 24
      })
    }.layoutWeight(1).width('100%').scrollBar(BarState.Auto).edgeEffect(EdgeEffect.Spring)
  }

  @Builder
  OfflinePrivacyPolicyOverlay() {
    Column() {
      Row() {
        Row() {
          Image($r('app.media.ic_check')).width(22).height(22).fillColor(this.colors.accentGold)
        }
        .width(44)
        .height(44)
        .justifyContent(FlexAlign.Center)
        .alignItems(VerticalAlign.Center)
        .backgroundColor(this.colors.tintSoft)
        .borderRadius(14)

        Text(this.tr('wizard_privacy_title'))
          .fontSize(20)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.colors.textWhite)
          .layoutWeight(1)
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .margin({ left: this.isRtl() ? 0 : 12, right: this.isRtl() ? 12 : 0 })

        Button(this.tr('cancel'))
          .height(40)
          .fontSize(13)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.colors.accentGold)
          .backgroundColor(this.colors.tintSoft)
          .borderRadius(12)
          .onClick(() => {
            this.showOfflinePrivacyPolicy = false
          })
      }
      .width('100%')
      .padding({
        left: 18,
        right: 18,
        top: 16,
        bottom: 14
      })
      .alignItems(VerticalAlign.Center)

      Divider().color(this.colors.borderSoft).width('100%')

      if (this.privacyPolicyText.length > 0) {
        Scroll() {
          Text(this.privacyPolicyText)
            .fontSize(13)
            .fontColor(this.colors.textWhite)
            .lineHeight(21)
            .width('100%')
            .textAlign(TextAlign.Start)
            .padding({
              left: this.isTablet() ? 32 : 20,
              right: this.isTablet() ? 32 : 20,
              top: 18,
              bottom: 28
            })
        }.layoutWeight(1).width('100%').scrollBar(BarState.Auto).edgeEffect(EdgeEffect.Spring)
      } else {
        Column() {
          LoadingProgress().width(36).height(36).color(this.colors.accentGold)
          Text(this.tr('wizard_privacy_desc'))
            .fontSize(13)
            .fontColor(this.colors.textMuted)
            .textAlign(TextAlign.Center)
            .margin({ top: 14 })
        }
        .layoutWeight(1)
        .width('100%')
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)
        .padding(24)
      }

      // The hosted copy remains optional. Offline reading never depends on it.
      Button(this.tr('privacy_view_full'))
        .width('100%')
        .height(48)
        .fontSize(14)
        .fontWeight(FontWeight.Medium)
        .fontColor(this.colors.accentGold)
        .backgroundColor(this.colors.tintSoft)
        .borderRadius(14)
        .margin({
          left: 20,
          right: 20,
          top: 10,
          bottom: 18
        })
        .onClick(() => {
          this.openPrivacyPolicyInBrowser()
        })
    }
    .width('100%')
    .height('100%')
    .backgroundColor(this.colors.cardDark)
    .direction(this.isRtl() ? Direction.Rtl : Direction.Ltr)
  }

  @Builder
  ThemeStep() {
    Scroll() {
      Column() {
        ForEach(this.getThemeOptions(), (opt: AppThemeJson) => {
          Row({ space: 14 }) {
            Stack() {
              Column()
                .width('100%')
                .height('100%')
                .backgroundColor(this.themePreviewBackground(opt.id))
                .borderRadius(10)

              Row().width(18).height(18).borderRadius(9).backgroundColor(this.themePreviewSwatch(opt.id))
            }
            .width(56)
            .height(56)
            .borderRadius(10)
            .border({
              width: opt.id === this.selectedTheme ? 2 : 1,
              color: opt.id === this.selectedTheme ? this.colors.accentGold : this.colors.borderSoft
            })
            .flexShrink(0)

            Column() {
              Text(this.tr(opt.nameKey))
                .fontSize(16)
                .fontWeight(FontWeight.Bold)
                .fontColor(opt.id === this.selectedTheme ? this.colors.accentGold : this.colors.textWhite)
                .width('100%')
              Text(opt.descKey ? this.tr(opt.descKey) : '')
                .fontSize(11)
                .fontColor(this.colors.textMuted)
                .margin({ top: 4 })
                .width('100%')
                .maxLines(2)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
            }.alignItems(HorizontalAlign.Start).layoutWeight(1)

            Stack() {
              if (opt.id === this.selectedTheme) {
                Image($r('app.media.ic_check')).width(14).height(14).fillColor(this.colors.textOnAccent)
              }
            }
            .width(24)
            .height(24)
            .borderRadius(12)
            .backgroundColor(opt.id === this.selectedTheme ? this.colors.accentGold : 'transparent')
            .border({
              width: opt.id === this.selectedTheme ? 0 : 1.5, color: this.colors.borderStrong
            })
            .alignContent(Alignment.Center)
            .flexShrink(0)
          }
          .width('100%')
          .padding({
            top: 14,
            bottom: 14,
            left: 14,
            right: 14
          })
          .backgroundColor(this.colors.cardDark)
          .borderRadius(18)
          .border({
            width: 1,
            color: opt.id === this.selectedTheme ? this.colors.accentGold : this.colors.borderSoft
          })
          .shadow({
            radius: opt.id === this.selectedTheme ? 14 : 8,
            color: this.colors.shadowCard,
            offsetX: 0,
            offsetY: 4
          })
          .margin({ bottom: 10 })
          .alignItems(VerticalAlign.Center)
          .onClick(() => {
            this.pickAppTheme(opt.id)
          })
        }, (opt: AppThemeJson): string => `wizard-theme-${opt.id}`)
      }.width('100%').padding({
        left: this.isTablet() ? 32 : 24, right: this.isTablet() ? 32 : 24, bottom: 24
      })
    }.layoutWeight(1).width('100%').scrollBar(BarState.Auto).edgeEffect(EdgeEffect.Spring)
  }

  @Builder
  LocationStep() {
    Scroll() {
      Column() {
        Row({ space: 12 }) {
          this.LocationModeButton(this.tr('gps'), LocationMode.GPS)
          this.LocationModeButton(this.tr('manual_location'), LocationMode.MANUAL)
        }.width('100%').padding({ bottom: 16 })

        if (this.locationMode === LocationMode.GPS) {
          Column() {
            if (this.locationStatus === 'ready' && this.detectedCity.length > 0) {
              Row() {
                Image($r('app.media.ic_check')).width(20).height(20).fillColor(this.colors.accentGold)
                Column() {
                  Text(this.tr('wizard_location_ready'))
                    .fontSize(12)
                    .fontColor(this.colors.accentGold)
                    .fontWeight(FontWeight.Medium)
                    .width('100%')
                  Text(this.detectedCity)
                    .fontSize(15)
                    .fontColor(this.colors.textWhite)
                    .fontWeight(FontWeight.Bold)
                    .margin({ top: 2 })
                    .width('100%')
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                }.alignItems(HorizontalAlign.Start).layoutWeight(1).margin({ left: 12 })
              }
              .width('100%')
              .padding(16)
              .backgroundColor(this.colors.cardDark)
              .borderRadius(14)
              .border({ width: 1, color: this.colors.borderSoft })

              Button(this.tr('wizard_retry'))
                .width('100%')
                .height(44)
                .fontSize(14)
                .fontColor(this.colors.accentGold)
                .backgroundColor(this.colors.tintSoft)
                .borderRadius(10)
                .margin({ top: 12 })
                .onClick(() => {
                  this.requestGpsLocation()
                })
            } else if (this.locationStatus === 'failed') {
              Column() {
                Image($r('app.media.ic_warning'))
                  .width(40)
                  .height(40)
                  .fillColor(this.colors.statusExpress)
                  .margin({ bottom: 10 })
                Text(this.tr('wizard_location_failed'))
                  .fontSize(14)
                  .fontColor(this.colors.textWhite)
                  .textAlign(TextAlign.Center)
                Button(this.tr('wizard_retry'))
                  .width('100%')
                  .height(44)
                  .fontSize(14)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.colors.textOnAccent)
                  .backgroundColor(this.colors.accentGold)
                  .borderRadius(10)
                  .margin({ top: 16 })
                  .onClick(() => {
                    this.requestGpsLocation()
                  })
                Text(this.tr('wizard_use_default_location'))
                  .fontSize(12)
                  .fontColor(this.colors.textMuted)
                  .decoration({ type: TextDecorationType.Underline })
                  .margin({ top: 12 })
                  .onClick(() => {
                    this.useDefaultLocation()
                  })
              }
              .width('100%')
              .padding(20)
              .backgroundColor(this.colors.cardDark)
              .borderRadius(14)
              .border({ width: 1, color: this.colors.borderSoft })
              .alignItems(HorizontalAlign.Center)
            } else {
              Column() {
                Image($r('app.media.ic_pin'))
                  .width(48)
                  .height(48)
                  .fillColor(this.colors.accentGold)
                  .margin({ bottom: 12 })
                Text(this.isGettingLocation ? this.tr('wizard_getting_location') : this.tr('wizard_location_desc'))
                  .fontSize(12)
                  .fontColor(this.colors.textMuted)
                  .textAlign(TextAlign.Center)
                  .lineHeight(18)

                Button() {
                  if (this.isGettingLocation) {
                    Row() {
                      LoadingProgress().width(18).height(18).color(this.colors.textOnAccent)
                      Text(this.tr('wizard_getting_location'))
                        .fontSize(14)
                        .fontColor(this.colors.textOnAccent)
                        .margin({ left: 8 })
                    }
                  } else {
                    Text(this.tr('wizard_grant_permission'))
                      .fontSize(14)
                      .fontWeight(FontWeight.Medium)
                      .fontColor(this.colors.textOnAccent)
                  }
                }
                .width('100%')
                .height(46)
                .backgroundColor(this.colors.accentGold)
                .borderRadius(10)
                .margin({ top: 20 })
                .enabled(!this.isGettingLocation)
                .onClick(() => {
                  this.requestGpsLocation()
                })

                Text(this.tr('wizard_use_default_location'))
                  .fontSize(12)
                  .fontColor(this.colors.textMuted)
                  .decoration({ type: TextDecorationType.Underline })
                  .margin({ top: 12 })
                  .onClick(() => {
                    this.useDefaultLocation()
                  })
              }
              .width('100%')
              .padding(20)
              .backgroundColor(this.colors.cardDark)
              .borderRadius(14)
              .border({ width: 1, color: this.colors.borderSoft })
              .alignItems(HorizontalAlign.Center)
            }
          }.width('100%')
        } else {
          Column() {
            Column() {
              Text(this.tr('latitude_hint'))
                .fontSize(11)
                .fontColor(this.colors.textMuted)
                .width('100%')
                .margin({ bottom: 4 })
              TextInput({ text: this.manualLat, placeholder: 'e.g. 33.6844' })
                .type(InputType.Normal)
                .inputFilter('[\\-0-9\\.]')
                .direction(Direction.Ltr)
                .onChange((value: string) => {
                  this.manualLat = value
                })
                .fontSize(14)
                .fontColor(this.colors.textWhite)
                .placeholderColor(this.colors.placeholder)
                .caretColor(this.colors.accentGold)
                .backgroundColor(this.colors.tintSoft)
                .borderRadius(8)
                .padding({
                  left: 12,
                  right: 12,
                  top: 8,
                  bottom: 8
                })
            }.width('100%').margin({ bottom: 10 })

            Column() {
              Text(this.tr('longitude_hint'))
                .fontSize(11)
                .fontColor(this.colors.textMuted)
                .width('100%')
                .margin({ bottom: 4 })
              TextInput({ text: this.manualLng, placeholder: 'e.g. 73.0479' })
                .type(InputType.Normal)
                .inputFilter('[\\-0-9\\.]')
                .direction(Direction.Ltr)
                .onChange((value: string) => {
                  this.manualLng = value
                })
                .fontSize(14)
                .fontColor(this.colors.textWhite)
                .placeholderColor(this.colors.placeholder)
                .caretColor(this.colors.accentGold)
                .backgroundColor(this.colors.tintSoft)
                .borderRadius(8)
                .padding({
                  left: 12,
                  right: 12,
                  top: 8,
                  bottom: 8
                })
            }.width('100%').margin({ bottom: 10 })

            Column() {
              Text(this.tr('city_name_optional'))
                .fontSize(11)
                .fontColor(this.colors.textMuted)
                .width('100%')
                .margin({ bottom: 4 })
              TextInput({ text: this.manualCity, placeholder: this.tr('city_name_placeholder') })
                .type(InputType.Normal)
                .onChange((value: string) => {
                  this.manualCity = value
                })
                .fontSize(14)
                .fontColor(this.colors.textWhite)
                .placeholderColor(this.colors.placeholder)
                .caretColor(this.colors.accentGold)
                .backgroundColor(this.colors.tintSoft)
                .borderRadius(8)
                .padding({
                  left: 12,
                  right: 12,
                  top: 8,
                  bottom: 8
                })
            }.width('100%').margin({ bottom: 14 })

            Button() {
              if (this.isGettingLocation) {
                LoadingProgress().width(18).height(18).color(this.colors.textOnAccent)
              } else {
                Text(this.tr('save_coordinates'))
                  .fontSize(14)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.colors.textOnAccent)
              }
            }
            .width('100%')
            .height(46)
            .backgroundColor(this.colors.accentGold)
            .borderRadius(10)
            .enabled(!this.isGettingLocation)
            .onClick(() => {
              this.saveManualCoords()
            })

            if (this.locationStatus === 'ready' && this.detectedCity.length > 0) {
              Row() {
                Image($r('app.media.ic_check')).width(16).height(16).fillColor(this.colors.accentGold)
                Text(this.detectedCity)
                  .fontSize(13)
                  .fontColor(this.colors.accentGold)
                  .fontWeight(FontWeight.Medium)
                  .margin({ left: 8 })
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
              }.width('100%').margin({ top: 12 })
            }
          }
          .width('100%')
          .padding(16)
          .backgroundColor(this.colors.cardDark)
          .borderRadius(14)
          .border({ width: 1, color: this.colors.borderSoft })
        }
      }.width('100%').padding({
        left: this.isTablet() ? 32 : 24, right: this.isTablet() ? 32 : 24, bottom: 24
      })
    }.layoutWeight(1).width('100%').scrollBar(BarState.Auto).edgeEffect(EdgeEffect.Spring)
  }

  @Builder
  LocationModeButton(label: string, mode: LocationMode) {
    Text(label)
      .fontSize(13)
      .fontWeight(this.locationMode === mode ? FontWeight.Bold : FontWeight.Normal)
      .fontColor(this.locationMode === mode ? this.colors.textOnAccent : this.colors.textWhite)
      .backgroundColor(this.locationMode === mode ? this.colors.accentGold : this.colors.tintSoft)
      .textAlign(TextAlign.Center)
      .maxLines(1)
      .textOverflow({ overflow: TextOverflow.Ellipsis })
      .height(42)
      .layoutWeight(1)
      .borderRadius(10)
      .border(this.locationMode === mode ? { width: 0 } : { width: 1, color: this.colors.borderSoft })
      .onClick(() => {
        this.selectLocationMode(mode)
      })
  }

  @Builder
  ConventionStep() {
    Scroll() {
      Column() { // ---- Convention ----
        Row() {
          Column() {
            Text(this.tr('convention')).fontSize(15).fontColor(this.colors.textWhite).fontWeight(FontWeight.Medium)
            Text(this.tr('convention_desc')).fontSize(11).fontColor(this.colors.textMuted).margin({ top: 2 })
            Text(SettingsHelper.getCalcMethodLabel(this.calcMethod))
              .fontSize(12)
              .fontColor(this.colors.accentGold)
              .maxLines(2)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .margin({ top: 6 })
          }.alignItems(HorizontalAlign.Start).layoutWeight(1)

          Image($r('app.media.ic_chevron_right'))
            .width(16)
            .height(16)
            .fillColor(this.colors.accentGold)
            .opacity(0.7)
            .rotate({ angle: this.isRtl() ? 180 : 0 })
            .flexShrink(0)
        }
        .width('100%')
        .padding(16)
        .backgroundColor(this.colors.cardDark)
        .borderRadius(14)
        .border({ width: 1, color: this.colors.borderSoft })
        .margin({ bottom: 10 })
        .onClick(() => {
          this.showMethodPicker = true
        })

        // ---- Madhab ----
        Row() {
          Column() {
            Text(this.tr('madhab')).fontSize(15).fontColor(this.colors.textWhite).fontWeight(FontWeight.Medium)
            Text(this.tr('madhab_desc')).fontSize(11).fontColor(this.colors.textMuted).margin({ top: 2 })
            Text(SettingsHelper.getAsrRuleLabel(this.asrRule))
              .fontSize(12)
              .fontColor(this.colors.accentGold)
              .maxLines(2)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .margin({ top: 6 })
          }.alignItems(HorizontalAlign.Start).layoutWeight(1)

          Image($r('app.media.ic_chevron_right'))
            .width(16)
            .height(16)
            .fillColor(this.colors.accentGold)
            .opacity(0.7)
            .rotate({ angle: this.isRtl() ? 180 : 0 })
            .flexShrink(0)
        }
        .width('100%')
        .padding(16)
        .backgroundColor(this.colors.cardDark)
        .borderRadius(14)
        .border({ width: 1, color: this.colors.borderSoft })
        .margin({ bottom: 10 })
        .onClick(() => {
          this.showAsrPicker = true
        })

        // ---- Source ----
        Row() {
          Column() {
            Text(this.tr('source')).fontSize(15).fontColor(this.colors.textWhite).fontWeight(FontWeight.Medium)
            Text(this.tr('source_desc')).fontSize(11).fontColor(this.colors.textMuted).margin({ top: 2 })
            Text(SettingsHelper.getCalcSourceLabel(this.calcSource))
              .fontSize(12)
              .fontColor(this.colors.accentGold)
              .maxLines(2)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .margin({ top: 6 })
          }.alignItems(HorizontalAlign.Start).layoutWeight(1)

          Image($r('app.media.ic_chevron_right'))
            .width(16)
            .height(16)
            .fillColor(this.colors.accentGold)
            .opacity(0.7)
            .rotate({ angle: this.isRtl() ? 180 : 0 })
            .flexShrink(0)
        }
        .width('100%')
        .padding(16)
        .backgroundColor(this.colors.cardDark)
        .borderRadius(14)
        .border({ width: 1, color: this.colors.borderSoft })
        .margin({ bottom: 10 })
        .onClick(() => {
          this.showSourcePicker = true
        })
      }.width('100%').padding({
        left: this.isTablet() ? 32 : 24, right: this.isTablet() ? 32 : 24, bottom: 24
      })
    }.layoutWeight(1).width('100%').scrollBar(BarState.Auto).edgeEffect(EdgeEffect.Spring)
  }

  @Builder
  Footer() {
    Column() {
      if (this.step === 3 && this.locationStatus !== 'ready') {
        Text(this.tr('wizard_location_required_hint'))
          .fontSize(11)
          .fontColor(this.colors.textMuted)
          .textAlign(TextAlign.Center)
          .width('100%')
          .margin({ bottom: 8 })
      }

      Row({ space: 10 }) {
        if (this.step > 0) {
          Button() {
            Image($r('app.media.ic_chevron_right'))
              .width(18)
              .height(18)
              .fillColor(this.colors.textWhite)
              .rotate({ angle: 180 })
          }
          .width(52)
          .height(52)
          .backgroundColor(this.colors.tintSoft)
          .borderRadius(16)
          .border({ width: 1, color: this.colors.borderSoft })
          .onClick(() => {
            this.goBack()
          })
        }

        Button() {
          Row({ space: 8 }) {
            Text(this.step < TOTAL_STEPS - 1 ? this.tr('wizard_next') : this.tr('wizard_finish'))
              .fontSize(15)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.canProceed() ? this.colors.textOnAccent : this.colors.textMuted)
            if (this.step < TOTAL_STEPS - 1) {
              Image($r('app.media.ic_chevron_right'))
                .width(17)
                .height(17)
                .fillColor(this.canProceed() ? this.colors.textOnAccent : this.colors.textMuted)
                .rotate({ angle: this.isRtl() ? 180 : 0 })
            }
          }.justifyContent(FlexAlign.Center).alignItems(VerticalAlign.Center)
        }
        .height(52)
        .layoutWeight(1)
        .backgroundColor(this.canProceed() ? this.colors.accentGold : this.colors.tintMedium)
        .borderRadius(16)
        .enabled(this.canProceed())
        .onClick(() => {
          this.goNext()
        })
      }.width('100%')
    }
    .width('100%')
    .padding({
      left: this.isTablet() ? 32 : 24,
      right: this.isTablet() ? 32 : 24,
      top: 12,
      bottom: 18
    })
    .backgroundColor(this.colors.cardDark)
    .border({ width: { top: 1 }, color: this.colors.borderSoft })
    .shadow({
      radius: 18,
      color: this.colors.shadowFloating,
      offsetX: 0,
      offsetY: -4
    })
  }

  @Builder
  PickerOverlay(title: string, icon: Resource, items: PickerItem[], onSelect: (id: string) => void,
    onCancel: () => void) { // ---- Dim backdrop ----
    Column().width('100%').height('100%').backgroundColor(this.colors.overlayDim).onClick(() => {
      onCancel()
    })

    // ---- Bottom sheet ----
    Column() {
      Row()
        .width(44)
        .height(4)
        .backgroundColor(this.colors.overlayDimSoft)
        .borderRadius(2)
        .margin({ top: 10 })

      // Header
      Row({ space: 14 }) {
        Row() {
          Image(icon).width(22).height(22).fillColor(this.colors.accentGold)
        }
        .width(44)
        .height(44)
        .justifyContent(FlexAlign.Center) // ← horizontal
        .alignItems(VerticalAlign.Center) // ← vertical (was missing)
        .backgroundColor(this.colors.tintSoft)
        .borderRadius(12)
        .border({ width: 1, color: this.colors.borderSoft })
        .flexShrink(0)

        Text(title)
          .fontSize(20)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.colors.textWhite)
          .layoutWeight(1)
          .textAlign(TextAlign.Start)
      }.width('100%').padding({
        top: 20,
        bottom: 20,
        left: this.isRtl() ? 20 : 16,
        right: this.isRtl() ? 16 : 20
      })

      Divider().color(this.colors.borderSoft).width('90%')

      // List
      Scroll() {
        Column() {
          ForEach(items, (item: PickerItem, index: number) => {
            Row({ space: 14 }) {
              Row() {
                if (item.selected) {
                  Row().width(10).height(10).borderRadius(5).backgroundColor(this.colors.accentGold)
                }
              }
              .width(22)
              .height(22)
              .borderRadius(11)
              .border({
                width: item.selected ? 2 : 1.5, color: item.selected ? this.colors.accentGold : this.colors.borderStrong
              })
              .justifyContent(FlexAlign.Center)
              .alignItems(VerticalAlign.Center)
              .flexShrink(0)

              Text(item.label)
                .fontSize(15)
                .fontColor(item.selected ? this.colors.accentGold : this.colors.textWhite)
                .fontWeight(item.selected ? FontWeight.Bold : FontWeight.Normal)
                .layoutWeight(1)
                .maxLines(2)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
            }
            .width('100%')
            .padding({
              top: 16,
              bottom: 16,
              left: 20,
              right: 20
            })
            .backgroundColor(item.selected ? this.colors.tintSoft : 'transparent')
            .borderRadius(12)
            .margin({ bottom: 4 })
            .onClick(() => {
              onSelect(item.id)
            })
          }, (item: PickerItem, index: number): string => `wizard-picker-${title}-${item.id}-${index}`)
        }.width('100%').padding({
          left: 8,
          right: 8,
          top: 12,
          bottom: 12
        })
      }.layoutWeight(1).width('100%').scrollBar(BarState.Auto).edgeEffect(EdgeEffect.Spring)

      Button(this.tr('cancel'))
        .width('90%')
        .height(48)
        .fontSize(15)
        .fontWeight(FontWeight.Medium)
        .fontColor(this.colors.textWhite)
        .backgroundColor(this.colors.tintSoft)
        .borderRadius(12)
        .margin({ top: 8, bottom: 24 })
        .onClick(() => {
          onCancel()
        })
    }
    .width('100%')
    .constraintSize({ maxHeight: '85%' })
    .backgroundColor(this.colors.cardDark)
    .borderRadius({ topLeft: 28, topRight: 28 })
    .shadow({
      radius: 24,
      color: this.colors.shadowFloating,
      offsetX: 0,
      offsetY: -6
    })
    .border({ width: { top: 1 }, color: this.colors.borderSoft })
    .position({ bottom: 0 })
  }

  private onLanguageOverrideChanged(): void { // No-op — the picker reads languageOverride directly.
  }

  private tr(key: string): string {
    return L.get(key, this.currentLanguage)
  }

  private isRtl(): boolean {
    return L.isRtlLang(this.currentLanguage)
  }

  private isTablet(): boolean {
    return Breakpoints.isTablet(this.breakpoint)
  }

  private onThemeModeChanged(): void {
    this.colors = PageTheme.compute(this.themeMode)
  }

  private onLanguageChanged(): void {
    this.currentLanguage = this.appLanguage
    this.loadPrivacyPolicy()
    if (this.usedDefaultLocation && this.locationStatus === 'ready') {
      this.detectedCity = this.tr('default_location')
    }
  }

  private onAppThemeChanged(): void {
    this.colors = PageTheme.compute(this.themeMode)
    this.selectedTheme = this.appTheme
  }

  private async onAppForegrounded(): Promise<void> {
    this.currentLanguage = this.appLanguage
    this.colors = PageTheme.compute(this.themeMode)
    this.selectedTheme = await SettingsHelper.getAppTheme()
  }

  private async reloadDefaults(): Promise<void> {
    const data = await SettingsHelper.loadAll()
    this.calcMethod = data.method
    this.asrRule = data.asr
    this.calcSource = data.source
    this.locationMode = await SettingsHelper.getLocationMode()
    this.selectedTheme = await SettingsHelper.getAppTheme()
  }

  private canProceed(): boolean {
    if (this.step === 1 && !this.privacyAccepted) {
      return false
    }
    if (this.step === 3 && this.locationStatus !== 'ready') {
      return false
    }
    return true
  }

  private goNext(): void {
    if (!this.canProceed()) {
      return
    }

    if (this.step < TOTAL_STEPS - 1) {
      this.step = this.step + 1
      return
    }
    this.finish()
  }

  private goBack(): void {
    if (this.step <= 0) {
      return
    }
    this.step = this.step - 1
  }

  private finish(): void {
    SettingsHelper.markWizardCompleted()
    NavHelper.prepareForward()
    router.replaceUrl({ url: 'pages/MainTabs' })
      .catch((err: Error) => console.error('Wizard finish failed:', JSON.stringify(err)))
  }

  private getLanguageOptions(): LanguageOption[] {
    const options: LanguageOption[] = []

    const system: LanguageOption = {
      id: 'system', nativeName: this.tr('lang_system'), localizedName: this.tr('lang_system_desc')
    }

    options.push(system)

    const languages = LanguageService.getAllLanguages()

    for (let i = 0; i < languages.length; i++) {
      const lang = languages[i]

      // `system` is already inserted explicitly above.
      if (lang.id === 'system') {
        continue
      }

      // Defensive deduplication in case LanguageService contains
      // another duplicated language ID.
      let alreadyAdded = false

      for (let j = 0; j < options.length; j++) {
        if (options[j].id === lang.id) {
          alreadyAdded = true
          break
        }
      }

      if (alreadyAdded) {
        continue
      }

      const option: LanguageOption = {
        id: lang.id, nativeName: lang.nativeName, localizedName: this.tr(lang.nameKey)
      }

      options.push(option)
    }

    return options
  }

  private pickLanguage(id: string): void {
    this.selectedLanguage = id // Persist both the override and resolved language.
    SettingsHelper.saveLanguage(id) // Update local display language for wizard translations.
    this.currentLanguage = L.resolveOverride(id) // appLanguage auto-syncs via @StorageLink(STORAGE_KEY_LANGUAGE).
    NotificationHelper.scheduleRescheduleNow()
  }

  private async toggleNotifications(isOn: boolean): Promise<void> {
    if (!isOn) {
      this.notifMasterEnabled = false
      this.notificationPermissionAttempts = 0
      await SettingsHelper.saveNotifMaster(false)
      await NotificationHelper.cancelAll()
      return
    }

    // Guard against an infinite retry loop: if the user keeps
    // tapping Grant in the follow-up dialog without actually
    // granting the permission at the system level, stop after
    // a small number of attempts.
    if (this.notificationPermissionAttempts >= WizardPage.MAX_NOTIF_ATTEMPTS) {
      this.getUIContext()
        .getPromptAction()
        .showToast({
          message: this.tr('calendar_permission_denied'), duration: 3000
        })
      return
    }
    this.notificationPermissionAttempts++

    this.notifRequesting = true
    const context = getContext(this) as common.UIAbilityContext
    const granted = await CalendarReminderHelper.requestPermission(context)
    this.notifRequesting = false

    if (granted) {
      await CalendarReminderHelper.init(context, false)
      this.notifMasterEnabled = true
      this.notificationPermissionAttempts = 0 // success — reset budget
      await SettingsHelper.saveNotifMaster(true)
      await NotificationHelper.rescheduleAll()
    } else {
      this.notifMasterEnabled = false
      await SettingsHelper.saveNotifMaster(false)

      promptAction.showDialog({
        title: this.tr('permission_required'),
        message: this.tr('calendar_permission_required_msg'),
        buttons: [{ text: this.tr('cancel'), color: this.colors.dialogCancel },
          { text: this.tr('grant'), color: this.colors.accentGold }]
      }).then((res: promptAction.ShowDialogSuccessResponse) => {
        if (res.index === 1) {
          this.toggleNotifications(true)
        } else { // User cancelled — budget resets so a deliberate retry
          // later in the session still works.
          this.notificationPermissionAttempts = 0
        }
      }).catch((err: Error) => {
        console.error('Dialog error', err)
      })
    }
  }

  /**
   * Load the privacy policy for the current language into
   * `@State`. `PrivacyPolicyProvider.preload` in EntryAbility
   * usually warms this before the wizard appears, but a direct
   * `load` here defends against the race where the user opens
   * the wizard immediately after a cold start.
   */
  private async loadPrivacyPolicy(): Promise<void> {
    const doc = await PrivacyPolicyProvider.load(this.currentLanguage)
    this.privacyPolicyText = doc.body
  }

  /**
   * Open the hosted privacy policy in the device's default browser.
   *
   * Uses the standard OHOS "view data" intent — the same mechanism
   * the system uses for any app that wants to launch a URL. No
   * permission is required; the browser handles the navigation.
   *
   * If no browser is installed (or the intent fails for any other
   * reason), fall back to a longer-duration toast so the user can
   * at least read and copy the URL manually.
   */
  private async openPrivacyPolicyInBrowser(): Promise<void> {
    const context = getContext(this) as common.UIAbilityContext

    // Dynamically resolve the URL based on the currently selected language
    const targetUrl = PrivacyPolicyProvider.getFullUrl(this.currentLanguage)

    const want: Want = {
      action: 'ohos.want.action.viewData', entities: ['entity.system.browsable'], uri: targetUrl
    }

    try {
      await context.startAbility(want)
    } catch (err) {
      const e = err as Error
      console.warn('[WizardPage] openPrivacyPolicyInBrowser failed: ' + e.message)
      this.getUIContext().getPromptAction().showToast({
        message: targetUrl, // Show the correct localized URL in the fallback
        duration: 4000
      })
    }
  }

  private getThemeOptions(): ThemeOption[] {
    return ThemeService.getAllThemes().map((theme: AppThemeJson): ThemeOption => {
      return {
        id: theme.id, nameKey: theme.nameKey, descKey: theme.descKey
      }
    })
  }

  private pickAppTheme(id: string): void {
    this.selectedTheme = id
    this.appTheme = id
    SettingsHelper.saveAppTheme(id)
    this.colors = PageTheme.compute(this.themeMode)
  }

  private themePreviewSwatch(preset: string): string {
    const preview = Theme.getColors(this.themeMode, PageTheme.isDarkFor(this.themeMode), preset)
    return preview.accentGold
  }

  private themePreviewBackground(preset: string): string {
    const preview = Theme.getColors(this.themeMode, PageTheme.isDarkFor(this.themeMode), preset)
    return preview.primaryGreen
  }

  private async requestGpsLocation(): Promise<void> {
    if (this.isGettingLocation) {
      return
    }
    this.isGettingLocation = true
    this.locationStatus = 'idle'
    this.detectedCity = ''
    this.usedDefaultLocation = false

    try {
      const data: LocationData = await LocationHelper.fetchLocationData(getContext(this))
      await LocationCache.save(data.latitude, data.longitude, data.cityName)
      SettingsHelper.saveLocationMode(LocationMode.GPS)

      this.detectedCity = data.cityName
      this.locationStatus = 'ready'
    } catch (err) {
      const error = err as Error
      this.locationStatus = 'failed'
      if (error.message === 'GPS_OFF') {
        await LocationHelper.showLocationDisabledDialog(this.colors.accentGold)
      } else if (error.message === 'PERMISSION_DENIED') {
        await LocationHelper.showPermissionDeniedDialog(this.colors.accentGold)
      }
    } finally {
      this.isGettingLocation = false
    }
  }

  /**
   * Escape hatch — save the fallback location so a user who cannot or
   * will not grant location permission is not stuck on the wizard's
   * location step. Without this, `canProceed()` would block them from
   * advancing forever, and MainTabs would open with no location.
   */
  private async useDefaultLocation(): Promise<void> {
    if (this.isGettingLocation) {
      return
    }
    this.isGettingLocation = true

    try {
      const fallbackName = this.tr('default_location')

      await LocationCache.save(FALLBACK_LOCATION.latitude, FALLBACK_LOCATION.longitude, fallbackName)
      SettingsHelper.saveLocationMode(LocationMode.GPS)

      this.locationMode = LocationMode.GPS
      this.detectedCity = fallbackName
      this.locationStatus = 'ready'
      this.usedDefaultLocation = true
    } catch (err) {
      const e = err as Error
      console.warn('[WizardPage] useDefaultLocation failed:', e.message)
      this.locationStatus = 'failed'
      this.usedDefaultLocation = false
    } finally {
      this.isGettingLocation = false
    }
  }

  private async saveManualCoords(): Promise<void> {
    const lat = parseFloat(this.manualLat.trim())
    const lng = parseFloat(this.manualLng.trim())

    if (isNaN(lat) || lat < -90 || lat > 90) {
      this.getUIContext()
        .getPromptAction()
        .showToast({
          message: this.tr('latitude_hint'), duration: 2500
        })
      return
    }
    if (isNaN(lng) || lng < -180 || lng > 180) {
      this.getUIContext()
        .getPromptAction()
        .showToast({
          message: this.tr('longitude_hint'), duration: 2500
        })
      return
    }

    this.isGettingLocation = true
    this.usedDefaultLocation = false

    try {
      let cityName = this.manualCity.trim()
      if (cityName.length === 0) {
        try {
          cityName = await LocationHelper.reverseGeocode(lat, lng)
        } catch (e) { /* fall through */
        }

        const unknownLabel = L.get('unknown_location', this.currentLanguage)
        if (cityName === unknownLabel || cityName.length === 0) {
          cityName = `${lat.toFixed(2)}, ${lng.toFixed(2)}`
        }
      }

      await SettingsHelper.saveManualCoords(lat, lng, cityName)
      SettingsHelper.saveLocationMode(LocationMode.MANUAL)
      this.detectedCity = cityName
      this.locationStatus = 'ready'

      this.getUIContext()
        .getPromptAction()
        .showToast({
          message: `${this.tr('save')}: ${cityName}`, duration: 2000
        })
    } catch (err) {
      const e = err as Error
      console.warn('[WizardPage] saveManualCoords failed:', e.message)
      this.locationStatus = 'failed'
    } finally {
      this.isGettingLocation = false
    }
  }

  private async selectLocationMode(mode: LocationMode): Promise<void> {
    this.locationMode = mode
    this.locationStatus = 'idle'
    this.detectedCity = ''

    if (mode === LocationMode.GPS) {
      return
    }
    SettingsHelper.saveLocationMode(mode)
  }

  private pickMethod(id: string): void {
    const method = id as CalculationMethod
    this.calcMethod = method
    SettingsHelper.saveMethod(method)
    this.showMethodPicker = false
  }

  private pickAsrRule(id: string): void {
    const rule = Number(id) as AsrShadowRule
    this.asrRule = rule
    SettingsHelper.saveAsrRule(rule)
    this.showAsrPicker = false
  }

  private pickSource(id: string): void {
    const source = id as CalculationSource
    if (source === CalculationSource.API) {
      this.getUIContext()
        .getPromptAction()
        .showToast({
          message: this.tr('coming_soon'), duration: 1500
        })
      this.showSourcePicker = false
      return
    }
    this.calcSource = source
    SettingsHelper.saveSource(source)
    this.showSourcePicker = false
  }

  private stepTitle(): string {
    if (this.step === 0) {
      return this.tr('wizard_language_title')
    }
    if (this.step === 1) {
      return this.tr('wizard_privacy_title')
    }
    if (this.step === 2) {
      return this.tr('wizard_theme_title')
    }
    if (this.step === 3) {
      return this.tr('wizard_location_title')
    }
    if (this.step === 4) {
      return this.tr('wizard_convention_title')
    }
    return this.tr('notif_step_title')
  }

  private stepDescription(): string {
    if (this.step === 0) {
      return this.tr('wizard_language_desc')
    }
    if (this.step === 1) {
      return this.tr('wizard_privacy_desc')
    }
    if (this.step === 2) {
      return this.tr('wizard_theme_desc')
    }
    if (this.step === 3) {
      return this.tr('wizard_location_desc')
    }
    if (this.step === 4) {
      return this.tr('wizard_convention_desc')
    }
    return this.tr('notif_step_desc')
  }
}
