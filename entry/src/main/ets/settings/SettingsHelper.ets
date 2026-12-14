// entry/src/main/ets/helper/SettingsHelper.ets

import { AsrShadowRule, CalculationMethod, HighLatitudeRule } from '../prayer/PrayerTimeCalculator'
import { CalculationSource, LocationMode, ManualCoords, PickerItem } from './SettingsModels'
import {
  AdvancedCalcSettings,
  MidnightMethod,
  PolarResolution,
  RoundingMethod,
  Shafaq
} from '../prayer/AdvancedCalcModels'
import {
  STORAGE_KEY_ACTIVE_QURAN_SCRIPT,
  STORAGE_KEY_APP_THEME,
  STORAGE_KEY_ARABIC_FONT,
  STORAGE_KEY_AUTO_SHOW_RAMADAN_VIEW,
  STORAGE_KEY_CALC_SETTINGS_VERSION,
  STORAGE_KEY_DUA_TRANSLATION_LANG,
  STORAGE_KEY_EVENT_PERSPECTIVE,
  STORAGE_KEY_EVENT_SETTINGS_VERSION,
  STORAGE_KEY_HADITH_TRANSLATION_LANG,
  STORAGE_KEY_HIGH_LAT_RULE,
  STORAGE_KEY_HIJRI_CALENDAR_TYPE,
  STORAGE_KEY_HIJRI_CALENDAR_VERSION,
  STORAGE_KEY_HIJRI_OFFSET,
  STORAGE_KEY_LANGUAGE,
  STORAGE_KEY_LANGUAGE_OVERRIDE,
  STORAGE_KEY_MIDNIGHT_METHOD,
  STORAGE_KEY_NOTIF_ASR,
  STORAGE_KEY_NOTIF_BEFORE_MINUTES,
  STORAGE_KEY_NOTIF_DHUHR,
  STORAGE_KEY_NOTIF_FAJR,
  STORAGE_KEY_NOTIF_ISHA,
  STORAGE_KEY_NOTIF_MAGHRIB,
  STORAGE_KEY_NOTIF_MASTER,
  STORAGE_KEY_POLAR_RESOLUTION,
  STORAGE_KEY_QURAN_TRANSLATION_LANG,
  STORAGE_KEY_ROUNDING_METHOD,
  STORAGE_KEY_SHAFAQ,
  STORAGE_KEY_SHOW_EXTRA_TIMINGS_LIST,
  STORAGE_KEY_SHOW_EXTRA_TIMINGS_SUNPATH,
  STORAGE_KEY_SHOW_FIRST_THIRD_LIST,
  STORAGE_KEY_SHOW_FIRST_THIRD_SUNPATH,
  STORAGE_KEY_SHOW_IMSAK_LIST,
  STORAGE_KEY_SHOW_IMSAK_SUNPATH,
  STORAGE_KEY_SHOW_ISLAMIC_EVENTS,
  STORAGE_KEY_SHOW_LAST_THIRD_LIST,
  STORAGE_KEY_SHOW_LAST_THIRD_SUNPATH,
  STORAGE_KEY_SHOW_MIDNIGHT_LIST,
  STORAGE_KEY_SHOW_MIDNIGHT_SUNPATH,
  STORAGE_KEY_SOUND_ENABLED,
  STORAGE_KEY_TASBIH_RENDER_STYLE,
  STORAGE_KEY_TASBIH_SOUND,
  STORAGE_KEY_TASBIH_THEME_PRESET,
  STORAGE_KEY_THEME_MODE,
  STORAGE_KEY_THEME_OVERRIDE,
  STORAGE_KEY_TIME_FORMAT,
  STORAGE_KEY_TRANSLATION_FONT,
  STORAGE_KEY_VIBRATION_ENABLED,
  STORAGE_KEY_WIZARD_COMPLETED
} from '../core/common/StorageKeys'
import { PreferencesHelper } from '../core/util/PreferencesHelper'
import { L } from '../i18n/LocalizationHelper'
import { EventPerspectiveNotifier } from '../hijricalendar/EventPerspectiveNotifier'
import { HijriCalendarType } from '../hijricalendar/HijriCalendarType'
import { TasbihThemes } from '../tasbih/TasbihThemes'
import { SoundOptions } from '../tasbih/SoundOptions'
import { ThemeMode } from '../core/ui/themes/Theme'
import { AppThemeJson } from '../core/ui/themes/ThemeModels'
import { ThemeService } from '../core/ui/themes/ThemeService'
import { ClockFormat } from '../core/util/ClockFormat'
import { QuranService } from '../quran/QuranService'

const KEY_METHOD = 'calc_method'
const KEY_ASR = 'asr_rule'
const KEY_SOURCE = 'calc_source'

const KEY_LOCATION_MODE = 'location_mode'
const KEY_MANUAL_LAT = 'manual_lat'
const KEY_MANUAL_LNG = 'manual_lng'
const KEY_MANUAL_REFRESH = 'manual_refresh'
const KEY_MANUAL_CITY = 'manual_city'

const KEY_SHOW_ISLAMIC_EVENTS = 'show_islamic_events'

const KEY_OFFSET_FAJR = 'offset_fajr'
const KEY_OFFSET_DHUHR = 'offset_dhuhr'
const KEY_OFFSET_ASR = 'offset_asr'
const KEY_OFFSET_MAGHRIB = 'offset_maghrib'
const KEY_OFFSET_ISHA = 'offset_isha'

export interface PrayerOffsets {
  fajr: number
  dhuhr: number
  asr: number
  maghrib: number
  isha: number
}

export interface NotificationsSettings {
  masterEnabled: boolean
  beforeMinutes: number
  fajrEnabled: boolean
  dhuhrEnabled: boolean
  asrEnabled: boolean
  maghribEnabled: boolean
  ishaEnabled: boolean
}

export interface OffsetKeys {
  fajr: string
  dhuhr: string
  asr: string
  maghrib: string
  isha: string
}

export interface LoadedSettings {
  method: CalculationMethod
  asr: AsrShadowRule
  source: CalculationSource
  showImsakList: boolean
  showFirstThirdList: boolean
  showMidnightList: boolean
  showLastThirdList: boolean
  showImsakSunpath: boolean
  showFirstThirdSunpath: boolean
  showMidnightSunpath: boolean
  showLastThirdSunpath: boolean
  showIslamicEvents: boolean
  autoShowRamadanView: boolean
}

export class SettingsHelper {
  static readonly OFFSET_KEYS: OffsetKeys = {
    fajr: KEY_OFFSET_FAJR,
    dhuhr: KEY_OFFSET_DHUHR,
    asr: KEY_OFFSET_ASR,
    maghrib: KEY_OFFSET_MAGHRIB,
    isha: KEY_OFFSET_ISHA
  }
  static readonly EVENT_PERSPECTIVE_UNIVERSAL = 'universal'
  static readonly EVENT_PERSPECTIVE_SUNNI = 'sunni'
  static readonly EVENT_PERSPECTIVE_SHIA = 'shia'
  static readonly EVENT_PERSPECTIVE_ALL = 'all'

  static async getQuranScript(): Promise<string> {
    const cached = AppStorage.get<string>(STORAGE_KEY_ACTIVE_QURAN_SCRIPT)
    if (cached === 'uthmani' || cached === 'indopak') {
      return cached
    }
    const stored = await PreferencesHelper.getString(STORAGE_KEY_ACTIVE_QURAN_SCRIPT, 'indopak')
    const normalized = stored === 'uthmani' ? 'uthmani' : 'indopak'
    AppStorage.setOrCreate(STORAGE_KEY_ACTIVE_QURAN_SCRIPT, normalized)
    return normalized
  }

  static saveQuranScript(script: string): void {
    const normalized = script === 'uthmani' ? 'uthmani' : 'indopak'
    AppStorage.setOrCreate(STORAGE_KEY_ACTIVE_QURAN_SCRIPT, normalized)
    PreferencesHelper.setString(STORAGE_KEY_ACTIVE_QURAN_SCRIPT, normalized)
    QuranService.invalidateReaderCache()
  }

  static getQuranScriptLabel(script: string): string {
    return script === 'uthmani' ? L.get('quran_script_uthmani') : L.get('quran_script_indopak')
  }

  static buildQuranScriptPickerItems(current: string): PickerItem[] {
    return ['indopak', 'uthmani'].map((id: string): PickerItem => ({
      id: id, label: SettingsHelper.getQuranScriptLabel(id), selected: id === current
    }))
  }

  // ============================================================
  // HIGH-LATITUDE RULE
  // ============================================================

  static async loadAll(): Promise<LoadedSettings> {
    await SettingsHelper.loadFontPreferences()
    const methodStr = await PreferencesHelper.getString(KEY_METHOD, CalculationMethod.KARACHI)
    const asrNum = await PreferencesHelper.getNumber(KEY_ASR, AsrShadowRule.STANDARD as number)
    const sourceStr = await PreferencesHelper.getString(KEY_SOURCE, CalculationSource.LOCAL)

    const showImsakList = await PreferencesHelper.getBoolean(STORAGE_KEY_SHOW_IMSAK_LIST, true)
    const showFirstThirdList = await PreferencesHelper.getBoolean(STORAGE_KEY_SHOW_FIRST_THIRD_LIST, true)
    const showMidnightList = await PreferencesHelper.getBoolean(STORAGE_KEY_SHOW_MIDNIGHT_LIST, true)
    const showLastThirdList = await PreferencesHelper.getBoolean(STORAGE_KEY_SHOW_LAST_THIRD_LIST, true)
    const showImsakSunpath = await PreferencesHelper.getBoolean(STORAGE_KEY_SHOW_IMSAK_SUNPATH, true)
    const showFirstThirdSunpath = await PreferencesHelper.getBoolean(STORAGE_KEY_SHOW_FIRST_THIRD_SUNPATH, true)
    const showMidnightSunpath = await PreferencesHelper.getBoolean(STORAGE_KEY_SHOW_MIDNIGHT_SUNPATH, true)
    const showLastThirdSunpath = await PreferencesHelper.getBoolean(STORAGE_KEY_SHOW_LAST_THIRD_SUNPATH, true)
    const showIslamicEvents = await PreferencesHelper.getBoolean(KEY_SHOW_ISLAMIC_EVENTS, true)
    const autoShowRamadanView = await PreferencesHelper.getBoolean(STORAGE_KEY_AUTO_SHOW_RAMADAN_VIEW, true)

    AppStorage.setOrCreate(STORAGE_KEY_SHOW_IMSAK_LIST, showImsakList)
    AppStorage.setOrCreate(STORAGE_KEY_SHOW_FIRST_THIRD_LIST, showFirstThirdList)
    AppStorage.setOrCreate(STORAGE_KEY_SHOW_MIDNIGHT_LIST, showMidnightList)
    AppStorage.setOrCreate(STORAGE_KEY_SHOW_LAST_THIRD_LIST, showLastThirdList)
    AppStorage.setOrCreate(STORAGE_KEY_SHOW_IMSAK_SUNPATH, showImsakSunpath)
    AppStorage.setOrCreate(STORAGE_KEY_SHOW_FIRST_THIRD_SUNPATH, showFirstThirdSunpath)
    AppStorage.setOrCreate(STORAGE_KEY_SHOW_MIDNIGHT_SUNPATH, showMidnightSunpath)
    AppStorage.setOrCreate(STORAGE_KEY_SHOW_LAST_THIRD_SUNPATH, showLastThirdSunpath)
    AppStorage.setOrCreate(STORAGE_KEY_SHOW_ISLAMIC_EVENTS, showIslamicEvents)
    AppStorage.setOrCreate(STORAGE_KEY_AUTO_SHOW_RAMADAN_VIEW, autoShowRamadanView)

    return {
      method: methodStr as CalculationMethod,
      asr: asrNum as AsrShadowRule,
      source: sourceStr as CalculationSource,
      showImsakList,
      showFirstThirdList,
      showMidnightList,
      showLastThirdList,
      showImsakSunpath,
      showFirstThirdSunpath,
      showMidnightSunpath,
      showLastThirdSunpath,
      showIslamicEvents,
      autoShowRamadanView
    }
  }

  static saveAutoShowRamadanView(value: boolean): void {
    AppStorage.setOrCreate(STORAGE_KEY_AUTO_SHOW_RAMADAN_VIEW, value)
    PreferencesHelper.setBoolean(STORAGE_KEY_AUTO_SHOW_RAMADAN_VIEW, value)
  }

  static async getHighLatRule(): Promise<HighLatitudeRule> {
    const stored = await PreferencesHelper.getString(STORAGE_KEY_HIGH_LAT_RULE, HighLatitudeRule.NONE)
    switch (stored) {
      case HighLatitudeRule.MIDDLE_OF_NIGHT:
        return HighLatitudeRule.MIDDLE_OF_NIGHT
      case HighLatitudeRule.ONE_SEVENTH:
        return HighLatitudeRule.ONE_SEVENTH
      case HighLatitudeRule.ANGLE_BASED:
        return HighLatitudeRule.ANGLE_BASED
      default:
        return HighLatitudeRule.NONE
    }
  }

  static saveHighLatRule(rule: HighLatitudeRule): void {
    PreferencesHelper.setString(STORAGE_KEY_HIGH_LAT_RULE, rule)
    SettingsHelper.bumpCalcSettingsVersion()
  }

  static getClockFormat(): string {
    const cached = AppStorage.get<string>(STORAGE_KEY_TIME_FORMAT)
    if (cached !== undefined && cached.length > 0) {
      return cached
    }
    return ClockFormat.SYSTEM
  }

  // ============================================================
  // TIME FORMAT
  // ============================================================

  static saveClockFormat(format: string): void {
    AppStorage.setOrCreate(STORAGE_KEY_TIME_FORMAT, format)
    PreferencesHelper.setString(STORAGE_KEY_TIME_FORMAT, format)
  }

  static buildClockFormatPickerItems(current: string): PickerItem[] {
    const out: PickerItem[] = []

    const system: PickerItem = {
      id: ClockFormat.SYSTEM, label: L.get('time_format_system'), selected: current === ClockFormat.SYSTEM
    }
    out.push(system)

    const twelve: PickerItem = {
      id: ClockFormat.TWELVE_HOUR, label: L.get('time_format_12h'), selected: current === ClockFormat.TWELVE_HOUR
    }
    out.push(twelve)

    const twentyFour: PickerItem = {
      id: ClockFormat.TWENTY_FOUR_HOUR,
      label: L.get('time_format_24h'),
      selected: current === ClockFormat.TWENTY_FOUR_HOUR
    }
    out.push(twentyFour)

    return out
  }

  static getHighLatRuleLabel(rule: HighLatitudeRule, lang?: string): string {
    switch (rule) {
      case HighLatitudeRule.NONE:
        return L.get('highlat_none', lang)
      case HighLatitudeRule.MIDDLE_OF_NIGHT:
        return L.get('highlat_middle', lang)
      case HighLatitudeRule.ONE_SEVENTH:
        return L.get('highlat_one_seventh', lang)
      case HighLatitudeRule.ANGLE_BASED:
        return L.get('highlat_angle', lang)
      case HighLatitudeRule.PROPORTIONAL_DEPRESSION:
        return L.get('highlat_proportional', lang)
      default:
        return L.get('highlat_none', lang)
    }
  }

  // ============================================================
  // APP THEME PRESET
  // ============================================================

  static async getAppTheme(): Promise<string> {
    const cached = AppStorage.get<string>(STORAGE_KEY_APP_THEME)

    if (cached !== undefined && cached.length > 0) {
      return ThemeService.ensureValidThemeId(cached)
    }

    const stored = await PreferencesHelper.getString(STORAGE_KEY_APP_THEME, ThemeService.getDefaultThemeId())

    const themeId = ThemeService.ensureValidThemeId(stored)

    AppStorage.setOrCreate(STORAGE_KEY_APP_THEME, themeId)

    return themeId
  }

  static saveAppTheme(preset: string): void {
    AppStorage.setOrCreate(STORAGE_KEY_APP_THEME, preset)
    PreferencesHelper.setString(STORAGE_KEY_APP_THEME, preset)
  }

  static getAppThemeLabel(preset: string): string {
    const theme = ThemeService.getAllThemes().find((t: AppThemeJson) => t.id === preset)

    if (theme) {
      return L.get(theme.nameKey)
    }

    return L.get(ThemeService.getDefaultTheme().nameKey)
  }

  static buildAppThemePickerItems(current: string): PickerItem[] {
    return ThemeService.getAllThemes().map((theme: AppThemeJson): PickerItem => {
      return {
        id: theme.id, label: L.get(theme.nameKey), selected: theme.id === current
      }
    })
  }

  static buildHighLatPickerItems(current: HighLatitudeRule): PickerItem[] {
    const rules = [HighLatitudeRule.NONE, HighLatitudeRule.MIDDLE_OF_NIGHT, HighLatitudeRule.ONE_SEVENTH,
      HighLatitudeRule.ANGLE_BASED]
    return rules.map((r): PickerItem => {
      const item: PickerItem = {
        id: r, label: SettingsHelper.getHighLatRuleLabel(r), selected: r === current
      }
      return item
    })
  }

  // ============================================================
  // NOTIFICATIONS
  // ============================================================

  static async getNotificationSettings(): Promise<NotificationsSettings> {
    const master = await PreferencesHelper.getBoolean(STORAGE_KEY_NOTIF_MASTER, false)
    const before = await PreferencesHelper.getNumber(STORAGE_KEY_NOTIF_BEFORE_MINUTES, 10)
    const fajr = await PreferencesHelper.getBoolean(STORAGE_KEY_NOTIF_FAJR, true)
    const dhuhr = await PreferencesHelper.getBoolean(STORAGE_KEY_NOTIF_DHUHR, true)
    const asr = await PreferencesHelper.getBoolean(STORAGE_KEY_NOTIF_ASR, true)
    const maghrib = await PreferencesHelper.getBoolean(STORAGE_KEY_NOTIF_MAGHRIB, true)
    const isha = await PreferencesHelper.getBoolean(STORAGE_KEY_NOTIF_ISHA, true)

    const out: NotificationsSettings = {
      masterEnabled: master,
      beforeMinutes: before,
      fajrEnabled: fajr,
      dhuhrEnabled: dhuhr,
      asrEnabled: asr,
      maghribEnabled: maghrib,
      ishaEnabled: isha
    }
    return out
  }

  static async saveNotifMaster(value: boolean): Promise<void> {
    await PreferencesHelper.setBoolean(STORAGE_KEY_NOTIF_MASTER, value)
  }

  static async saveNotifBeforeMinutes(minutes: number): Promise<void> {
    await PreferencesHelper.setNumber(STORAGE_KEY_NOTIF_BEFORE_MINUTES, minutes)
  }

  static async saveNotifPrayer(prayerId: string, value: boolean): Promise<void> {
    switch (prayerId) {
      case 'fajr':
        await PreferencesHelper.setBoolean(STORAGE_KEY_NOTIF_FAJR, value)
        break
      case 'dhuhr':
        await PreferencesHelper.setBoolean(STORAGE_KEY_NOTIF_DHUHR, value)
        break
      case 'asr':
        await PreferencesHelper.setBoolean(STORAGE_KEY_NOTIF_ASR, value)
        break
      case 'maghrib':
        await PreferencesHelper.setBoolean(STORAGE_KEY_NOTIF_MAGHRIB, value)
        break
      case 'isha':
        await PreferencesHelper.setBoolean(STORAGE_KEY_NOTIF_ISHA, value)
        break
    }
  }

  static saveMethod(method: CalculationMethod): void {
    PreferencesHelper.setString(KEY_METHOD, method)
    SettingsHelper.bumpCalcSettingsVersion()
  }

  static saveAsrRule(rule: AsrShadowRule): void {
    PreferencesHelper.setNumber(KEY_ASR, rule as number)
    SettingsHelper.bumpCalcSettingsVersion()
  }

  static saveSource(source: CalculationSource): void {
    PreferencesHelper.setString(KEY_SOURCE, source)
    SettingsHelper.bumpCalcSettingsVersion()
  }

  static saveShowExtraTimingsList(value: boolean): void {
    AppStorage.setOrCreate(STORAGE_KEY_SHOW_EXTRA_TIMINGS_LIST, value)
    PreferencesHelper.setBoolean(STORAGE_KEY_SHOW_EXTRA_TIMINGS_LIST, value)
  }

  static saveShowExtraTimingsSunpath(value: boolean): void {
    AppStorage.setOrCreate(STORAGE_KEY_SHOW_EXTRA_TIMINGS_SUNPATH, value)
    PreferencesHelper.setBoolean(STORAGE_KEY_SHOW_EXTRA_TIMINGS_SUNPATH, value)
  }

  static saveShowIslamicEvents(value: boolean): void {
    AppStorage.setOrCreate(STORAGE_KEY_SHOW_ISLAMIC_EVENTS, value)
    PreferencesHelper.setBoolean(KEY_SHOW_ISLAMIC_EVENTS, value)
  }

  static saveShowImsakList(value: boolean): void {
    AppStorage.setOrCreate(STORAGE_KEY_SHOW_IMSAK_LIST, value)
    PreferencesHelper.setBoolean(STORAGE_KEY_SHOW_IMSAK_LIST, value)
  }

  static saveShowFirstThirdList(value: boolean): void {
    AppStorage.setOrCreate(STORAGE_KEY_SHOW_FIRST_THIRD_LIST, value)
    PreferencesHelper.setBoolean(STORAGE_KEY_SHOW_FIRST_THIRD_LIST, value)
  }

  static saveShowMidnightList(value: boolean): void {
    AppStorage.setOrCreate(STORAGE_KEY_SHOW_MIDNIGHT_LIST, value)
    PreferencesHelper.setBoolean(STORAGE_KEY_SHOW_MIDNIGHT_LIST, value)
  }

  static saveShowLastThirdList(value: boolean): void {
    AppStorage.setOrCreate(STORAGE_KEY_SHOW_LAST_THIRD_LIST, value)
    PreferencesHelper.setBoolean(STORAGE_KEY_SHOW_LAST_THIRD_LIST, value)
  }

  static saveShowImsakSunpath(value: boolean): void {
    AppStorage.setOrCreate(STORAGE_KEY_SHOW_IMSAK_SUNPATH, value)
    PreferencesHelper.setBoolean(STORAGE_KEY_SHOW_IMSAK_SUNPATH, value)
  }

  static saveShowFirstThirdSunpath(value: boolean): void {
    AppStorage.setOrCreate(STORAGE_KEY_SHOW_FIRST_THIRD_SUNPATH, value)
    PreferencesHelper.setBoolean(STORAGE_KEY_SHOW_FIRST_THIRD_SUNPATH, value)
  }

  static saveShowMidnightSunpath(value: boolean): void {
    AppStorage.setOrCreate(STORAGE_KEY_SHOW_MIDNIGHT_SUNPATH, value)
    PreferencesHelper.setBoolean(STORAGE_KEY_SHOW_MIDNIGHT_SUNPATH, value)
  }

  static saveShowLastThirdSunpath(value: boolean): void {
    AppStorage.setOrCreate(STORAGE_KEY_SHOW_LAST_THIRD_SUNPATH, value)
    PreferencesHelper.setBoolean(STORAGE_KEY_SHOW_LAST_THIRD_SUNPATH, value)
  }

  static async getPrayerOffsets(): Promise<PrayerOffsets> {
    const fajr = await PreferencesHelper.getNumber(KEY_OFFSET_FAJR, 0)
    const dhuhr = await PreferencesHelper.getNumber(KEY_OFFSET_DHUHR, 0)
    const asr = await PreferencesHelper.getNumber(KEY_OFFSET_ASR, 0)
    const maghrib = await PreferencesHelper.getNumber(KEY_OFFSET_MAGHRIB, 0)
    const isha = await PreferencesHelper.getNumber(KEY_OFFSET_ISHA, 0)

    return {
      fajr,
      dhuhr,
      asr,
      maghrib,
      isha
    }
  }

  // ============================================================
  // PRAYER OFFSETS
  // ============================================================

  static saveOffset(key: string, minutes: number): void {
    PreferencesHelper.setNumber(key, minutes)
    SettingsHelper.bumpCalcSettingsVersion()
  }

  static async saveAllOffsets(offsets: PrayerOffsets): Promise<void> {
    await PreferencesHelper.setNumber(KEY_OFFSET_FAJR, offsets.fajr)
    await PreferencesHelper.setNumber(KEY_OFFSET_DHUHR, offsets.dhuhr)
    await PreferencesHelper.setNumber(KEY_OFFSET_ASR, offsets.asr)
    await PreferencesHelper.setNumber(KEY_OFFSET_MAGHRIB, offsets.maghrib)
    await PreferencesHelper.setNumber(KEY_OFFSET_ISHA, offsets.isha)
    SettingsHelper.bumpCalcSettingsVersion()
  }

  static async getLocationMode(): Promise<LocationMode> {
    const stored = await PreferencesHelper.getString(KEY_LOCATION_MODE, LocationMode.GPS)
    if (stored === LocationMode.MANUAL) {
      return LocationMode.MANUAL
    }
    return LocationMode.GPS
  }

  // ============================================================
  // LOCATION SETTINGS
  // ============================================================

  static saveLocationMode(mode: LocationMode): void {
    PreferencesHelper.setString(KEY_LOCATION_MODE, mode)
    SettingsHelper.bumpLocationVersion()
  }

  static async getManualCoords(): Promise<ManualCoords> {
    const lat = await PreferencesHelper.getNumber(KEY_MANUAL_LAT, 0)
    const lng = await PreferencesHelper.getNumber(KEY_MANUAL_LNG, 0)
    const refresh = await PreferencesHelper.getNumber(KEY_MANUAL_REFRESH, 0)
    const cityName = await PreferencesHelper.getString(KEY_MANUAL_CITY, '')
    return {
      lat,
      lng,
      refresh,
      cityName
    }
  }

  static async saveManualCoords(lat: number, lng: number, cityName: string): Promise<ManualCoords> {
    const refresh = Date.now()

    await PreferencesHelper.setNumber(KEY_MANUAL_LAT, lat)
    await PreferencesHelper.setNumber(KEY_MANUAL_LNG, lng)
    await PreferencesHelper.setNumber(KEY_MANUAL_REFRESH, refresh)
    await PreferencesHelper.setString(KEY_MANUAL_CITY, cityName)

    SettingsHelper.bumpLocationVersion()
    return {
      lat,
      lng,
      refresh,
      cityName
    }
  }

  static getCalcMethodLabel(method: CalculationMethod): string {
    switch (method) {
      case CalculationMethod.KARACHI:
        return L.get('method_karachi')
      case CalculationMethod.JAFARI:
        return L.get('method_jafari')
      case CalculationMethod.ISNA:
        return L.get('method_isna')
      case CalculationMethod.MWL:
        return L.get('method_mwl')
      case CalculationMethod.UMM_AL_QURA:
        return L.get('method_umm_al_qura')
      case CalculationMethod.EGYPTIAN:
        return L.get('method_egyptian')
      case CalculationMethod.SUNNI_IRAQ:
        return L.get('method_sunni_iraq')
      case CalculationMethod.QATAR:
        return L.get('method_qatar')
      case CalculationMethod.SINGAPORE:
        return L.get('method_singapore')
      case CalculationMethod.FRANCE:
        return L.get('method_france')
      case CalculationMethod.TURKEY:
        return L.get('method_turkey')
      case CalculationMethod.RUSSIA:
        return L.get('method_russia')
      case CalculationMethod.UAE:
        return L.get('method_uae')
      case CalculationMethod.MOONSIGHTING_COMMITTEE:
        return L.get('method_moonsighting')
      case CalculationMethod.DUBAI:
        return L.get('method_dubai')
      case CalculationMethod.KUWAIT:
        return L.get('method_kuwait')
      case CalculationMethod.FRANCE_15:
        return L.get('method_france_15')
      case CalculationMethod.FRANCE_18:
        return L.get('method_france_18')
      case CalculationMethod.TURKEY_EUROPE:
        return L.get('method_turkey_europe')
      case CalculationMethod.TEHRAN:
        return L.get('method_tehran')
      case CalculationMethod.INDONESIA:
        return L.get('method_indonesia')
      case CalculationMethod.ALGERIA:
        return L.get('method_algeria')
      case CalculationMethod.BRUNEI:
        return L.get('method_brunei')
      default:
        return L.get('method_karachi')
    }
  }

  static getAsrRuleLabel(rule: AsrShadowRule): string {
    switch (rule) {
      case AsrShadowRule.STANDARD:
        return L.get('asr_standard')
      case AsrShadowRule.HANAFI:
        return L.get('asr_hanafi')
      default:
        return L.get('asr_standard')
    }
  }

  // ============================================================
  // LABELS
  // ============================================================

  static getCalcSourceLabel(source: CalculationSource): string {
    switch (source) {
      case CalculationSource.LOCAL:
        return L.get('source_local')
      case CalculationSource.API:
        return L.get('source_api')
      default:
        return L.get('source_local')
    }
  }

  static getThemeModeLabel(mode: string): string {
    switch (mode) {
      case ThemeMode.LIGHT:
        return L.get('theme_light')
      case ThemeMode.DARK:
        return L.get('theme_dark')
      case ThemeMode.SYSTEM:
        return L.get('theme_system')
      default:
        return L.get('theme_system')
    }
  }

  static getLocationModeLabel(mode: LocationMode): string {
    switch (mode) {
      case LocationMode.GPS:
        return L.get('gps')
      case LocationMode.MANUAL:
        return L.get('manual_location')
      default:
        return L.get('gps')
    }
  }

  static getCalcMethodShortLabel(method: CalculationMethod): string {
    switch (method) {
      case CalculationMethod.KARACHI:
        return L.get('method_short_karachi')
      case CalculationMethod.JAFARI:
        return L.get('method_short_jafari')
      case CalculationMethod.ISNA:
        return L.get('method_short_isna')
      case CalculationMethod.MWL:
        return L.get('method_short_mwl')
      case CalculationMethod.UMM_AL_QURA:
        return L.get('method_short_umm_al_qura')
      case CalculationMethod.EGYPTIAN:
        return L.get('method_short_egyptian')
      case CalculationMethod.SUNNI_IRAQ:
        return L.get('method_short_sunni_iraq')
      case CalculationMethod.QATAR:
        return L.get('method_short_qatar')
      case CalculationMethod.SINGAPORE:
        return L.get('method_short_singapore')
      case CalculationMethod.FRANCE:
        return L.get('method_short_france')
      case CalculationMethod.TURKEY:
        return L.get('method_short_turkey')
      case CalculationMethod.RUSSIA:
        return L.get('method_short_russia')
      case CalculationMethod.UAE:
        return L.get('method_short_uae')
      case CalculationMethod.MOONSIGHTING_COMMITTEE:
        return L.get('method_short_moonsighting')
      case CalculationMethod.DUBAI:
        return L.get('method_short_dubai')
      case CalculationMethod.KUWAIT:
        return L.get('method_short_kuwait')
      case CalculationMethod.FRANCE_15:
        return L.get('method_short_france_15')
      case CalculationMethod.FRANCE_18:
        return L.get('method_short_france_18')
      case CalculationMethod.TURKEY_EUROPE:
        return L.get('method_short_turkey_europe')
      case CalculationMethod.TEHRAN:
        return L.get('method_short_tehran')
      case CalculationMethod.INDONESIA:
        return L.get('method_short_indonesia')
      case CalculationMethod.ALGERIA:
        return L.get('method_short_algeria')
      case CalculationMethod.BRUNEI:
        return L.get('method_short_brunei')
      default:
        return L.get('method_short_karachi')
    }
  }

  static getAsrRuleShortLabel(rule: AsrShadowRule): string {
    return rule === AsrShadowRule.HANAFI ? L.get('asr_short_hanafi') : L.get('asr_short_standard')
  }

  static getCalcSourceShortLabel(source: CalculationSource): string {
    return source === CalculationSource.API ? L.get('source_short_online') : L.get('source_short_local')
  }

  static buildMethodPickerItems(current: CalculationMethod): PickerItem[] {
    return [CalculationMethod.KARACHI, CalculationMethod.JAFARI, CalculationMethod.ISNA, CalculationMethod.MWL,
      CalculationMethod.UMM_AL_QURA, CalculationMethod.EGYPTIAN, CalculationMethod.SUNNI_IRAQ, CalculationMethod.QATAR,
      CalculationMethod.SINGAPORE, CalculationMethod.FRANCE, CalculationMethod.TURKEY, CalculationMethod.RUSSIA,
      CalculationMethod.UAE, CalculationMethod.MOONSIGHTING_COMMITTEE, CalculationMethod.DUBAI,
      CalculationMethod.KUWAIT, CalculationMethod.FRANCE_15, CalculationMethod.FRANCE_18,
      CalculationMethod.TURKEY_EUROPE, CalculationMethod.TEHRAN, CalculationMethod.INDONESIA, CalculationMethod.ALGERIA,
      CalculationMethod.BRUNEI].map((m): PickerItem => ({
      id: m, label: SettingsHelper.getCalcMethodLabel(m), selected: m === current
    }))
  }

  static buildAsrPickerItems(current: AsrShadowRule): PickerItem[] {
    return [AsrShadowRule.STANDARD, AsrShadowRule.HANAFI].map((r): PickerItem => ({
      id: r.toString(), label: SettingsHelper.getAsrRuleLabel(r), selected: r === current
    }))
  }

  // ============================================================
  // PICKER ITEM BUILDERS
  // ============================================================

  static buildSourcePickerItems(current: CalculationSource): PickerItem[] {
    return [CalculationSource.LOCAL, CalculationSource.API].map((s): PickerItem => ({
      id: s, label: SettingsHelper.getCalcSourceLabel(s), selected: s === current
    }))
  }

  static saveThemeMode(mode: string): void {
    AppStorage.setOrCreate(STORAGE_KEY_THEME_OVERRIDE, mode)
    PreferencesHelper.setString(STORAGE_KEY_THEME_OVERRIDE, mode)

    AppStorage.setOrCreate(STORAGE_KEY_THEME_MODE, mode)
    PreferencesHelper.setString(STORAGE_KEY_THEME_MODE, mode)
  }

  static buildThemePickerItems(current: string): PickerItem[] {
    return [ThemeMode.SYSTEM, ThemeMode.LIGHT, ThemeMode.DARK].map((m): PickerItem => ({
      id: m, label: SettingsHelper.getThemeModeLabel(m), selected: m === current
    }))
  }

  static async getHijriOffset(): Promise<number> {
    const cached = AppStorage.get<number>(STORAGE_KEY_HIJRI_OFFSET)
    if (cached !== undefined) {
      return cached
    }

    const loaded = await PreferencesHelper.getNumber(STORAGE_KEY_HIJRI_OFFSET, 0)
    AppStorage.setOrCreate(STORAGE_KEY_HIJRI_OFFSET, loaded)
    return loaded
  }

  static saveHijriOffset(days: number): void {
    AppStorage.setOrCreate(STORAGE_KEY_HIJRI_OFFSET, days)
    PreferencesHelper.setNumber(STORAGE_KEY_HIJRI_OFFSET, days)
  }

  // ============================================================
  // HIJRI OFFSET
  // ============================================================

  static async getLanguage(): Promise<string> {
    const cached = AppStorage.get<string>(STORAGE_KEY_LANGUAGE)
    if (cached !== undefined) {
      return cached
    }

    const loaded = await PreferencesHelper.getString(STORAGE_KEY_LANGUAGE, 'en')
    AppStorage.setOrCreate(STORAGE_KEY_LANGUAGE, loaded)
    return loaded
  }

  /**
   * Return the user's raw language pick ('system' | 'en' | 'zh' | 'ar').
   * Distinct from getLanguage(), which returns the resolved concrete
   * language. Used by the picker UI to show what the user selected
   * — 'system' displays as "Use System Settings".
   */
  static async getLanguageOverride(): Promise<string> {
    const cached = AppStorage.get<string>(STORAGE_KEY_LANGUAGE_OVERRIDE)
    if (cached !== undefined && cached.length > 0) {
      return cached
    }
    const loaded = await PreferencesHelper.getString(STORAGE_KEY_LANGUAGE_OVERRIDE, 'system')
    AppStorage.setOrCreate(STORAGE_KEY_LANGUAGE_OVERRIDE, loaded)
    return loaded
  }

  /**
   * Persist the user's language pick. Callers pass the raw override
   * value ('system' | 'en' | 'zh' | 'ar') — this method stores it
   * under STORAGE_KEY_LANGUAGE_OVERRIDE and writes the resolved
   * concrete language to STORAGE_KEY_LANGUAGE for all pages that
   * bind to it via @StorageLink.
   */
  static saveLanguage(lang: string): void { // Raw pick
    AppStorage.setOrCreate(STORAGE_KEY_LANGUAGE_OVERRIDE, lang)
    PreferencesHelper.setString(STORAGE_KEY_LANGUAGE_OVERRIDE, lang)

    // Resolved value used by every translation lookup
    const resolved = L.resolveOverride(lang)
    AppStorage.setOrCreate(STORAGE_KEY_LANGUAGE, resolved)
    PreferencesHelper.setString(STORAGE_KEY_LANGUAGE, resolved)

    PreferencesHelper.flushNow().catch(() => {
    })

    // Tell the system context to adopt this language (fixes native overlays)
    L.applySystemLanguage(lang)
  }

  // ============================================================
  // LANGUAGE
  // ============================================================

  static async isWizardCompleted(): Promise<boolean> {
    return PreferencesHelper.getBoolean(STORAGE_KEY_WIZARD_COMPLETED, false)
  }

  static markWizardCompleted(): void {
    PreferencesHelper.setBoolean(STORAGE_KEY_WIZARD_COMPLETED, true)
  }

  // ============================================================
  // WIZARD
  // ============================================================

  static resetWizard(): void {
    PreferencesHelper.setBoolean(STORAGE_KEY_WIZARD_COMPLETED, false)
  }

  static getSoundEnabled(): boolean {
    const cached = AppStorage.get<boolean>(STORAGE_KEY_SOUND_ENABLED)
    return cached === undefined ? true : cached
  }

  static saveSoundEnabled(value: boolean): void {
    AppStorage.setOrCreate(STORAGE_KEY_SOUND_ENABLED, value)
    PreferencesHelper.setBoolean(STORAGE_KEY_SOUND_ENABLED, value)
  }

  // ============================================================
  // SOUND
  // ============================================================

  static getTasbihSound(): string {
    const cached = AppStorage.get<string>(STORAGE_KEY_TASBIH_SOUND)
    if (cached !== undefined && cached.length > 0) {
      return cached
    }
    return SoundOptions.DEFAULT_ID
  }

  static saveTasbihSound(id: string): void {
    AppStorage.setOrCreate(STORAGE_KEY_TASBIH_SOUND, id)
    PreferencesHelper.setString(STORAGE_KEY_TASBIH_SOUND, id)
  }

  // ============================================================
  // TASBIH SOUND SELECTION
  // ============================================================

  static getVibrationEnabled(): boolean {
    const cached = AppStorage.get<boolean>(STORAGE_KEY_VIBRATION_ENABLED)
    return cached === undefined ? true : cached
  }

  static saveVibrationEnabled(value: boolean): void {
    AppStorage.setOrCreate(STORAGE_KEY_VIBRATION_ENABLED, value)
    PreferencesHelper.setBoolean(STORAGE_KEY_VIBRATION_ENABLED, value)
  }

  // ============================================================
  // VIBRATION
  // ============================================================

  static async getTasbihRenderStyle(): Promise<string> {
    return PreferencesHelper.getString(STORAGE_KEY_TASBIH_RENDER_STYLE, 'premium')
  }

  static saveTasbihRenderStyle(style: string): void {
    PreferencesHelper.setString(STORAGE_KEY_TASBIH_RENDER_STYLE, style)
  }

  // ============================================================
  // TASBIH RENDER STYLE (premium / classic)
  // ============================================================

  static async getTasbihThemePreset(): Promise<string> {
    return PreferencesHelper.getString(STORAGE_KEY_TASBIH_THEME_PRESET, TasbihThemes.DEFAULT_PRESET_ID)
  }

  static saveTasbihThemePreset(presetId: string): void {
    PreferencesHelper.setString(STORAGE_KEY_TASBIH_THEME_PRESET, presetId)
  }

  // ============================================================
  // TASBIH THEME PRESET (global default)
  // ============================================================

  static async getAdvancedCalcSettings(): Promise<AdvancedCalcSettings> {
    const rounding =
      (await PreferencesHelper.getString(STORAGE_KEY_ROUNDING_METHOD, RoundingMethod.NEAREST)) as RoundingMethod
    const midnight =
      (await PreferencesHelper.getString(STORAGE_KEY_MIDNIGHT_METHOD, MidnightMethod.STANDARD)) as MidnightMethod
    const polar =
      (await PreferencesHelper.getString(STORAGE_KEY_POLAR_RESOLUTION, PolarResolution.UNRESOLVED)) as PolarResolution
    const shafaq = (await PreferencesHelper.getString(STORAGE_KEY_SHAFAQ, Shafaq.GENERAL)) as Shafaq

    const result: AdvancedCalcSettings = {
      rounding: rounding,
      midnight: midnight,
      polarResolution: polar,
      shafaq: shafaq
    }
    return result
  }

  static saveRounding(r: RoundingMethod): void {
    PreferencesHelper.setString(STORAGE_KEY_ROUNDING_METHOD, r)
    SettingsHelper.bumpCalcSettingsVersion()
  }

  // ============================================================
  // ADVANCED CALCULATION SETTINGS
  // ============================================================
  //
  // The CustomAngles block below is retained for forward
  // compatibility with existing stored data. The Custom method
  // itself has been removed from CalculationMethod, so no current
  // code path writes these values — they are always the defaults.

  static saveMidnight(m: MidnightMethod): void {
    PreferencesHelper.setString(STORAGE_KEY_MIDNIGHT_METHOD, m)
    SettingsHelper.bumpCalcSettingsVersion()
  }

  static savePolarResolution(p: PolarResolution): void {
    PreferencesHelper.setString(STORAGE_KEY_POLAR_RESOLUTION, p)
    SettingsHelper.bumpCalcSettingsVersion()
  }

  static saveShafaq(s: Shafaq): void {
    PreferencesHelper.setString(STORAGE_KEY_SHAFAQ, s)
    SettingsHelper.bumpCalcSettingsVersion()
  }

  static getHijriCalendarType(): string {
    const cached = AppStorage.get<string>(STORAGE_KEY_HIJRI_CALENDAR_TYPE)
    if (cached !== undefined && cached.length > 0) {
      return cached
    }
    return HijriCalendarType.UMM_AL_QURA
  }

  static saveHijriCalendarType(type: string): void {
    AppStorage.setOrCreate(STORAGE_KEY_HIJRI_CALENDAR_TYPE, type)
    PreferencesHelper.setString(STORAGE_KEY_HIJRI_CALENDAR_TYPE, type)

    const prev = AppStorage.get<number>(STORAGE_KEY_HIJRI_CALENDAR_VERSION)
    const next = (prev === undefined ? 0 : prev) + 1
    AppStorage.setOrCreate(STORAGE_KEY_HIJRI_CALENDAR_VERSION, next)
  }

  // ============================================================
  // HIJRI CALENDAR TYPE
  // ============================================================

  static getHijriCalendarTypeLabel(type: string, lang?: string): string {
    if (type === HijriCalendarType.TABULAR) {
      return L.get('hijri_calendar_tabular', lang)
    }
    return L.get('hijri_calendar_umm_al_qura', lang)
  }

  static buildHijriCalendarTypePickerItems(current: string): PickerItem[] {
    const out: PickerItem[] = []

    const uaq: PickerItem = {
      id: HijriCalendarType.UMM_AL_QURA,
      label: L.get('hijri_calendar_umm_al_qura'),
      selected: current === HijriCalendarType.UMM_AL_QURA
    }
    out.push(uaq)

    const tab: PickerItem = {
      id: HijriCalendarType.TABULAR,
      label: L.get('hijri_calendar_tabular'),
      selected: current === HijriCalendarType.TABULAR
    }
    out.push(tab)

    return out
  }

  static getEventPerspective(): string {
    const cached = AppStorage.get<string>(STORAGE_KEY_EVENT_PERSPECTIVE)
    if (cached !== undefined && cached.length > 0) {
      return cached
    }
    return SettingsHelper.EVENT_PERSPECTIVE_UNIVERSAL
  }

  static saveEventPerspective(value: string): void {
    AppStorage.setOrCreate(STORAGE_KEY_EVENT_PERSPECTIVE, value)
    PreferencesHelper.setString(STORAGE_KEY_EVENT_PERSPECTIVE, value)

    // Bump the version counter
    const prev = AppStorage.get<number>(STORAGE_KEY_EVENT_SETTINGS_VERSION)
    const next = (prev === undefined ? 0 : prev) + 1
    AppStorage.setOrCreate(STORAGE_KEY_EVENT_SETTINGS_VERSION, next)

    // Notify JS listeners
    EventPerspectiveNotifier.notify()
  }

  // ============================================================
  // EVENT PERSPECTIVE
  // ============================================================

  static getEventPerspectiveLabel(value: string, lang?: string): string {
    switch (value) {
      case SettingsHelper.EVENT_PERSPECTIVE_SUNNI:
        return L.get('event_perspective_sunni', lang)
      case SettingsHelper.EVENT_PERSPECTIVE_SHIA:
        return L.get('event_perspective_shia', lang)
      case SettingsHelper.EVENT_PERSPECTIVE_ALL:
        return L.get('event_perspective_all', lang)
      case SettingsHelper.EVENT_PERSPECTIVE_UNIVERSAL:
      default:
        return L.get('event_perspective_universal', lang)
    }
  }

  static buildEventPerspectivePickerItems(current: string): PickerItem[] {
    return [SettingsHelper.EVENT_PERSPECTIVE_UNIVERSAL, SettingsHelper.EVENT_PERSPECTIVE_SUNNI,
      SettingsHelper.EVENT_PERSPECTIVE_SHIA, SettingsHelper.EVENT_PERSPECTIVE_ALL].map((v): PickerItem => ({
      id: v, label: SettingsHelper.getEventPerspectiveLabel(v), selected: v === current
    }))
  }

  static getQuranTranslationLang(): string {
    return AppStorage.get<string>(STORAGE_KEY_QURAN_TRANSLATION_LANG) ?? 'default'
  }

  static saveQuranTranslationLang(lang: string): void {
    AppStorage.setOrCreate(STORAGE_KEY_QURAN_TRANSLATION_LANG, lang)
    PreferencesHelper.setString(STORAGE_KEY_QURAN_TRANSLATION_LANG, lang)
  }

  static getHadithTranslationLang(): string {
    return AppStorage.get<string>(STORAGE_KEY_HADITH_TRANSLATION_LANG) ?? 'default'
  }

  static saveHadithTranslationLang(lang: string): void {
    AppStorage.setOrCreate(STORAGE_KEY_HADITH_TRANSLATION_LANG, lang)
    PreferencesHelper.setString(STORAGE_KEY_HADITH_TRANSLATION_LANG, lang)
  }

  static getDuaTranslationLang(): string {
    return AppStorage.get<string>(STORAGE_KEY_DUA_TRANSLATION_LANG) ?? 'default'
  }

  static saveDuaTranslationLang(lang: string): void {
    AppStorage.setOrCreate(STORAGE_KEY_DUA_TRANSLATION_LANG, lang)
    PreferencesHelper.setString(STORAGE_KEY_DUA_TRANSLATION_LANG, lang)
  }

  static async loadFontPreferences(): Promise<void> {
    const storedArabicFont = await PreferencesHelper.getString(STORAGE_KEY_ARABIC_FONT, 'auto')
    const storedTranslationFont = await PreferencesHelper.getString(STORAGE_KEY_TRANSLATION_FONT, 'auto')
    const arabicFont = storedArabicFont === 'JameelNoori' ? 'NotoNastaliqUrdu' : storedArabicFont
    const translationFont = storedTranslationFont === 'JameelNoori' ? 'NotoNastaliqUrdu' : storedTranslationFont
    AppStorage.setOrCreate(STORAGE_KEY_ARABIC_FONT, arabicFont)
    AppStorage.setOrCreate(STORAGE_KEY_TRANSLATION_FONT, translationFont)
    if (arabicFont !== storedArabicFont) {
      PreferencesHelper.setString(STORAGE_KEY_ARABIC_FONT, arabicFont)
    }
    if (translationFont !== storedTranslationFont) {
      PreferencesHelper.setString(STORAGE_KEY_TRANSLATION_FONT, translationFont)
    }
  }

  static getArabicFont(): string {
    return AppStorage.get<string>(STORAGE_KEY_ARABIC_FONT) ?? 'auto'
  }

  static saveArabicFont(fontId: string): void {
    AppStorage.setOrCreate(STORAGE_KEY_ARABIC_FONT, fontId)
    PreferencesHelper.setString(STORAGE_KEY_ARABIC_FONT, fontId)
  }

  static getTranslationFont(): string {
    return AppStorage.get<string>(STORAGE_KEY_TRANSLATION_FONT) ?? 'auto'
  }

  static saveTranslationFont(fontId: string): void {
    AppStorage.setOrCreate(STORAGE_KEY_TRANSLATION_FONT, fontId)
    PreferencesHelper.setString(STORAGE_KEY_TRANSLATION_FONT, fontId)
  }

  private static bumpCalcSettingsVersion(): void {
    const prev = AppStorage.get<number>(STORAGE_KEY_CALC_SETTINGS_VERSION)
    const next = (prev === undefined ? 0 : prev) + 1
    AppStorage.setOrCreate(STORAGE_KEY_CALC_SETTINGS_VERSION, next)
  }

  private static bumpLocationVersion(): void {
    const prev = AppStorage.get<number>('location_version')
    const next = (prev === undefined ? 0 : prev) + 1
    AppStorage.setOrCreate('location_version', next)
  }
}
