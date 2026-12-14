// entry/src/main/ets/pages/SurahDetailsPage.ets

import { common } from '@kit.AbilityKit'
import { router } from '@kit.ArkUI'
import { ThemeColors, ThemeMode } from '../core/ui/themes/Theme'
import { PageTheme } from '../core/ui/PageTheme'
import { L } from '../i18n/LocalizationHelper'
import { QuranService } from '../quran/QuranService'
import { CompleteSurah, Verse } from '../quran/QuranSurahModels'
import { TypographyHelper } from '../core/ui/themes/TypographyHelper'
import {
  STORAGE_KEY_ACTIVE_QURAN_SCRIPT,
  STORAGE_KEY_LANGUAGE,
  STORAGE_KEY_QURAN_TRANSLATION_LANG
} from '../core/common/StorageKeys'
import { AppLogger } from '../core/app/AppLogger'

type ReadingMode = 'translation' | 'reading' | 'mushaf'

@Entry
@Component
struct SurahDetailsPage {
  @StorageLink(STORAGE_KEY_LANGUAGE) @Watch('onLangChanged') appLanguage: string = 'en';
  @StorageLink(STORAGE_KEY_QURAN_TRANSLATION_LANG) @Watch('onLangChanged') quranTransLang: string = 'default';
  @State colors: ThemeColors = PageTheme.compute(ThemeMode.SYSTEM);
  @State allSurahs: CompleteSurah[] = [];
  @State currentIndex: number = 0;
  @State surah: CompleteSurah | null = null;
  // The filtered list of verses currently being displayed
  @State displayVerses: Verse[] = [];
  @State readingMode: ReadingMode = 'translation';
  @State isLoading: boolean = true;
  @State mushafCurrentPage: number = 1;
  @State currentMushafSurahName: string = '';
  // reader and 'indopak' (JameelNoori Nastaliq) in the surah list.
  @StorageLink(STORAGE_KEY_ACTIVE_QURAN_SCRIPT) @Watch('onQuranScriptChanged') activeScript: string = 'indopak';
  private allPages: number[] = [];
  private startVerse: number = 1;
  // Aligned with the canonical default used everywhere else in the
  // app — QuranPage falls back to 'indopak' for the same field, and
  // UserBackupService.seedAppStorageFromPrefs() uses 'indopak' as the
  // default when re-seeding after a restore. Before this change the
  // cold-start experience showed 'uthmani' (QPC Hafs) in the verse
  private endVerse: number | null = null;

  async aboutToAppear() {
    await this.loadInitialData()
  }

  onLangChanged() {
    this.loadInitialData()
  }

  onQuranScriptChanged(): void {
    QuranService.invalidateReaderCache()
    this.loadInitialData().catch((error: Error) => {
      AppLogger.error('SurahDetails', `Quran script reload failed: ${error.message}`)
    })
  }

  build() {
    Column() { // ==========================================
      // 1. TOP BAR
      // ==========================================
      Row({ space: 12 }) {
        Row() {
          Image($r('app.media.ic_chevron_right'))
            .width(20)
            .height(20)
            .fillColor(this.colors.textWhite)
            .rotate({ angle: this.isRtl() ? 0 : 180 })
        }
        .width(40)
        .height(40)
        .justifyContent(FlexAlign.Center)
        .borderRadius(20)
        .backgroundColor(this.colors.tintSubtle) // Note: fixed tintSoft -> tintSubtle
        .onClick(() => router.back())

        Row() {
          Column() {
            Text(this.isLoading ? '...' : this.getSurahTitle())
              .fontSize(18)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.colors.textWhite)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .fontFamily('Outfit')
            Text(this.isLoading ? '' :
              `${this.tr('juz_label')} ${Math.ceil(this.surah!.id / 2)} · ${this.sourceLabelRevelation(
                this.surah!.revelationPlace)} · ${this.surah!.ayahCount} ${this.tr('ayahs')}`)
              .fontSize(10)
              .fontColor(this.colors.textMuted)
              .margin({ top: 2 })
          }.alignItems(HorizontalAlign.Start).layoutWeight(1)

          if (!this.isArabicLanguage()) {
            Text(this.isLoading ? '' : this.getSurahArabicName())
              .fontSize(18)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.colors.accentGold)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .fontFamily(TypographyHelper.getQuranFontByScript(this.activeScript))
              .direction(Direction.Rtl)
          }
        }.alignItems(VerticalAlign.Center).layoutWeight(1)
      }
      .width('100%')
      .height(64)
      .padding({ left: 16, right: 16 })
      .backgroundColor(this.colors.cardDark)
      .direction(this.isRtl() ? Direction.Rtl : Direction.Ltr)

      // ==========================================
      // 2. MODE TOGGLE
      // ==========================================
      Row() {
        this.ModeTab('translation', this.tr('mode_translation'))
        this.ModeTab('reading', this.tr('mode_reading'))
        this.ModeTab('mushaf', this.tr('mode_mushaf'))
      }
      .width('95%')
      .height(40)
      .backgroundColor(this.colors.tintSubtle)
      .borderRadius(20)
      .margin({ top: 16, bottom: 8 })
      .alignSelf(ItemAlign.Center)
      .direction(this.isRtl() ? Direction.Rtl : Direction.Ltr)

      // ==========================================
      // 3. CONTENT AREA
      // ==========================================
      if (this.isLoading || this.surah === null) {
        LoadingProgress().width(40).height(40).color(this.colors.accentGold).margin({ top: 40 })
      } else {
        if (this.readingMode === 'mushaf') {
          this.MushafView()
        } else {
          this.VerseByVerseView()
        }
      }

      // ==========================================
      // 4. PAGING CONTROLS
      // ==========================================
      if (!this.isLoading && this.surah !== null) {
        Row() {
          Row({ space: 6 }) {
            Image($r('app.media.ic_chevron_right'))
              .width(14)
              .height(14)
              .fillColor(this.colors.accentGold)
              .rotate({ angle: this.isRtl() ? 0 : 180 })
            Text(this.tr('previous_surah')).fontSize(13).fontColor(this.colors.accentGold).fontWeight(FontWeight.Medium)
          }
          .layoutWeight(1)
          .height(44)
          .justifyContent(FlexAlign.Center)
          .opacity(this.currentIndex > 0 ? 1.0 : 0.3)
          .onClick(() => this.goToPrevious())

          Row({ space: 6 }) {
            Text(this.tr('next_surah')).fontSize(13).fontColor(this.colors.accentGold).fontWeight(FontWeight.Medium)
            Image($r('app.media.ic_chevron_right'))
              .width(14)
              .height(14)
              .fillColor(this.colors.accentGold)
              .rotate({ angle: this.isRtl() ? 180 : 0 })
          }
          .layoutWeight(1)
          .height(44)
          .justifyContent(FlexAlign.Center)
          .opacity(this.currentIndex < this.allSurahs.length - 1 ? 1.0 : 0.3)
          .onClick(() => this.goToNext())
        }
        .width('100%')
        .padding({ left: 16, right: 16, bottom: 8 })
        .backgroundColor(this.colors.cardDark)
        .direction(this.isRtl() ? Direction.Rtl : Direction.Ltr)
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(this.colors.primaryGreen)
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
  }

  @Builder
  ModeTab(mode: ReadingMode, label: string) {
    Text(label)
      .fontSize(12)
      .fontWeight(FontWeight.Medium)
      .fontColor(this.readingMode === mode ? this.colors.textWhite : this.colors.textMuted)
      .backgroundColor(this.readingMode === mode ? this.colors.cardDark : Color.Transparent)
      .layoutWeight(1)
      .height(36)
      .textAlign(TextAlign.Center)
      .borderRadius(18)
      .margin(2)
      .onClick(() => (this.readingMode = mode))
  }

  @Builder
  VerseByVerseView() {
    Scroll() {
      Column() { // 1. Bismillah Header (Show for ALL surahs except Surah 9)
        if (this.surah!.id !== 9) {
          Text('بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ')
            .fontSize(TypographyHelper.getArabicFontSize(26))
            .fontFamily(TypographyHelper.getQuranFontByScript(this.activeScript))
            .fontColor(this.colors.accentGold)
            .textAlign(TextAlign.Center)
            .width('100%')
            .padding({ top: 20, bottom: 20 })
        }

        // 2. Verses
        ForEach(this.displayVerses, (verse: Verse, index: number) => {
          Column() { // Arabic Text
            Text(this.withAyahMarker(verse))
              .fontSize(TypographyHelper.getArabicFontSize(26))
              .fontFamily(TypographyHelper.getQuranFontByScript(this.activeScript))
              .fontColor(this.colors.textWhite)
              .lineHeight(TypographyHelper.getArabicLineHeight(60))
              .textAlign(TextAlign.Start)
              // Aligns to Right in RTL
              .direction(Direction.Rtl)
              // Forces RTL layout
              .width('100%')
              .padding({ top: 12, bottom: 12 })

            // Translation (Only in 'translation' mode)
            if (this.readingMode === 'translation' && this.getTranslationForVerse(verse).trim().length > 0) {
              Text(this.getTranslationForVerse(verse))
                .fontSize(15)
                .fontFamily(TypographyHelper.getTranslationFont(this.appLanguage))
                .fontColor(this.colors.textMuted)
                .lineHeight(22)
                .textAlign(TextAlign.Center)
                .width('100%')
                .padding({ top: 4, bottom: 20 })
            }
          }.width('100%')
        }, (verse: Verse) => `v-${this.surah?.id}-${verse.ayah}-${this.activeScript}`)

        Column().height(40)
      }.width('100%').padding({ left: 20, right: 20 })
    }.layoutWeight(1).scrollBar(BarState.Auto)
  }

  @Builder
  VerseItem(verse: Verse, index: number) {
    Column() {
      if (index > 0) {
        Divider().color(this.colors.borderSoft).margin({ top: 16, bottom: 16 })
      }

      // Use Stack to overlay the number circle, while giving the Text 100% width.
      // This is the EXACT same layout logic used in the Mushaf view.
      Stack({ alignContent: Alignment.TopStart }) {
        // 1. Arabic Text (Exact properties as MushafView)
        Text(this.withAyahMarker(verse))
          .fontSize(TypographyHelper.getArabicFontSize(TypographyHelper.QURAN_FONT_SIZE_VERSE))
          .fontFamily(TypographyHelper.getQuranFontByScript(this.activeScript))
          .fontColor(this.colors.textWhite)
          .lineHeight(TypographyHelper.getArabicLineHeight(TypographyHelper.QURAN_LINE_HEIGHT_VERSE))
          .textAlign(TextAlign.Start)
          // Aligns to Right in RTL
          .direction(Direction.Rtl)
          // Forces RTL layout
          .width('100%')
          // Add padding on the left so the text doesn't overlap the circle
          .padding({ left: 48, right: 0 })

        // 2. Verse Number Circle (Floating on the left)
        Stack({ alignContent: Alignment.Center }) {
          Circle()
            .width(28)
            .height(28)
            .fill(Color.Transparent)
            .stroke(this.colors.textMuted)
            .strokeWidth(1)

          Text(`${verse.ayah}`)
            .fontSize(12)
            .fontColor(this.colors.textMuted)
            .fontWeight(FontWeight.Medium)
            .textAlign(TextAlign.Center)
            .translate({ y: -1.5 })
        }.width(28).height(28).margin({ top: 8, left: 8 }) // Position on the left
      }.width('100%')

      // 3. Translation (Only in 'translation' mode)
      if (this.readingMode === 'translation' && this.getTranslationForVerse(verse).trim().length > 0) {
        Text(this.getTranslationForVerse(verse))
          .fontSize(15)
          .fontFamily(TypographyHelper.getTranslationFont(this.appLanguage))
          .fontColor(this.colors.textMuted)
          .lineHeight(22)
          .textAlign(TextAlign.Center)
          .width('100%')
          .padding({ top: 20, bottom: 16 })
      }
    }.width('100%').padding({ left: 20, right: 20 })
  }

  @Builder
  MushafView() {
    Scroll() {
      Column() { // Ornate Header
        Stack() {
          Column()
            .width('100%')
            .height(50)
            .border({ width: 1, color: this.colors.accentGold })
            .borderRadius(8)
            .backgroundColor(this.colors.tintSubtle)
          Text(this.surah?.nameArabic || '')
            .fontSize(TypographyHelper.getArabicFontSize(TypographyHelper.SURAH_HEADER_FONT_SIZE))
            .fontFamily(TypographyHelper.getQuranFontByScript(this.activeScript))
            .fontColor(this.colors.accentGold)
        }.width('95%').margin({ top: 16, bottom: 24 })

        // Bismillah (Show for ALL surahs except Surah 9)
        if (this.surah && this.surah.id !== 9) {
          Text('بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ')
            .fontSize(TypographyHelper.getArabicFontSize(TypographyHelper.BISMILLAH_FONT_SIZE))
            .fontFamily(TypographyHelper.getQuranFontByScript(this.activeScript))
            .lineHeight(TypographyHelper.getArabicLineHeight(TypographyHelper.BISMILLAH_LINE_HEIGHT))
            .fontColor(this.colors.textWhite)
            .textAlign(TextAlign.Center)
            .width('100%')
            .margin({ bottom: 24 })
        }

        // Continuous Text
        Text(this.buildMushafText())
          .fontSize(TypographyHelper.getArabicFontSize(TypographyHelper.QURAN_FONT_SIZE_MUSHAF))
          .fontFamily(TypographyHelper.getQuranFontByScript(this.activeScript))
          .fontColor(this.colors.textWhite)
          .lineHeight(TypographyHelper.getArabicLineHeight(TypographyHelper.QURAN_LINE_HEIGHT_MUSHAF))
          .textAlign(TextAlign.Start)
          // Aligns to the Right in RTL
          .direction(Direction.Rtl)
          // Forces RTL layout
          .width('100%')
          .padding({ left: 20, right: 20 })

        Column().height(40)
      }.width('100%')
    }.layoutWeight(1).scrollBar(BarState.Auto)
  }

  private async loadInitialData(): Promise<void> {
    this.isLoading = true
    const params = router.getParams() as Record<string, Object>
    const targetId = params ? (params['surahId'] as number) || 1 : 1
    const paramStart = params ? params['startVerse'] : null
    const paramEnd = params ? params['endVerse'] : null

    this.startVerse = typeof paramStart === 'number' ? paramStart : 1
    this.endVerse = typeof paramEnd === 'number' ? paramEnd : null

    const ctx = getContext(this) as common.UIAbilityContext
    this.allSurahs = await QuranService.loadSurahs(ctx, this.appLanguage)

    const idx = this.allSurahs.findIndex((s: CompleteSurah): boolean => s.id === targetId)
    this.currentIndex = idx >= 0 ? idx : 0

    await this.loadCurrentSurah(true)
    this.isLoading = false
  }

  private async loadCurrentSurah(isInitial: boolean): Promise<void> {
    if (this.currentIndex < 0 || this.currentIndex >= this.allSurahs.length) {
      return
    }

    const ctx = getContext(this) as common.UIAbilityContext
    const meta = this.allSurahs[this.currentIndex]

    // Load into a local — ArkTS narrows locals across `if` guards,
    // unlike class properties. All subsequent access goes through
    // `loaded`, which is guaranteed non-null after the guard.
    const transLang = this.getQuranTranslationLang()
    const loaded = await QuranService.loadSurah(ctx, meta.id, transLang, this.activeScript)

    this.surah = loaded

    if (loaded === null) { // quran.db failed to load (extraction error, missing row, etc.).
      // Keep the loading spinner in build() visible so the user sees
      // something rather than a blank page. A proper error state can
      // be added in a follow-up — for now, degrade gracefully.
      console.error('[SurahDetails] loadSurah returned null for surah ' + meta.id)
      return
    }

    this.currentMushafSurahName = this.isArabicLanguage() ? `سورة ${loaded.nameArabic}` : loaded.nameTransliteration

    if (!isInitial) {
      this.startVerse = 1
      this.endVerse = null
    }

    if (this.startVerse > 1 || this.endVerse !== null) {
      const end = this.endVerse !== null ? this.endVerse : loaded.ayahCount
      this.displayVerses = loaded.verses.filter((v: Verse): boolean => v.ayah >= this.startVerse && v.ayah <= end)
    } else {
      if (loaded.id === 1) {
        this.displayVerses = loaded.verses.filter((v: Verse): boolean => v.ayah !== 1)
      } else {
        this.displayVerses = loaded.verses
      }
    }
  }

  private goToNext(): void {
    if (this.currentIndex < this.allSurahs.length - 1) {
      this.currentIndex++
      this.loadCurrentSurah(false).catch((e: Error) => console.error('[SurahDetails] load next failed', e))
    }
  }

  // ==========================================
  // UI BUILDERS
  // ==========================================

  private goToPrevious(): void {
    if (this.currentIndex > 0) {
      this.currentIndex--
      this.loadCurrentSurah(false).catch((e: Error) => console.error('[SurahDetails] load prev failed', e))
    }
  }

  private stripTrailingArabicNumber(text: string): string {
    return text.replace(/[\u0660-\u0669]+$/g, '').replace(/[\r\n]+/g, ' ').replace(/\s+/g, ' ').trim()
  }


  private isArabicLanguage(): boolean {
    const normalized = this.appLanguage.trim().toLowerCase().replace('_', '-')
    return normalized === 'ar' || normalized.startsWith('ar-')
  }
  private isRtl(): boolean {
    return L.isRtlLang(this.appLanguage)
  }


  private getTranslationForVerse(verse: Verse): string {
    const transLang = this.getQuranTranslationLang()
    if (transLang === 'ar') {
      return ''
    }
    if (!verse.translations) {
      return ''
    }
    return verse.translations[transLang] || verse.translations['en'] || ''
  }

  private tr(key: string): string {
    return L.get(key, this.appLanguage)
  }

  private toArabicNumerals(num: number): string {
    const arabicDigits: string[] = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩']
    return num.toString().split('').map((digit: string): string => arabicDigits[parseInt(digit, 10)]).join('')
  }

  private withAyahMarker(verse: Verse): string {
    const text = verse.arabic.trim()

    if (this.activeScript === 'indopak' || this.activeScript === 'indopak_nastaleeq') {
      return text
    }

    const number = this.toArabicNumerals(verse.ayah)

    return `${text}\u00A0\u06DD${number}`
  }

  private buildMushafText(): string {
    return this.displayVerses
      .map((verse: Verse): string => this.withAyahMarker(verse))
      .join(' ')
  }

  private getSurahTransliteration(): string {
    return this.surah?.nameTransliteration || ''
  }

  private getSurahArabicName(): string {
    return this.surah?.nameArabic || ''
  }

  private getSurahTitle(): string {
    const s = this.surah
    if (s === null) {
      return ''
    }
    if (this.isArabicLanguage()) {
      return `سورة ${s.nameTransliteration}`
    }
    if (this.appLanguage === 'ur') {
      return `سورۃ ${s.nameTransliteration}`
    }
    if (this.appLanguage === 'bn') {
      return `সূরা ${s.nameTransliteration}`
    }
    if (this.appLanguage === 'id') {
      return `Surah ${s.nameTransliteration}`
    }
    if (this.appLanguage === 'tr') {
      return `${s.nameTransliteration} Suresi`
    }
    if (this.appLanguage === 'zh') {
      return `${s.nameTransliteration}章`
    }
    return s.nameTransliteration
  }

  private getQuranTranslationLang(): string {
    if (this.quranTransLang === 'default' || this.quranTransLang === '') {
      return this.appLanguage
    }
    return this.quranTransLang
  }

  private sourceLabelRevelation(label_rev: string): string {
    if (label_rev === 'Meccan') {
      return L.get('revelation_place_makkah', this.appLanguage)
    } else if (label_rev === 'Medinan') {
      return L.get('revelation_place_madinah', this.appLanguage)
    } else {
      return label_rev
    }
  }
}
