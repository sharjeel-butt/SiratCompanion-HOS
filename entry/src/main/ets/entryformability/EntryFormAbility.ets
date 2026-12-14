import { formBindingData, FormExtensionAbility, formProvider } from '@kit.FormKit'
import { common, Want } from '@kit.AbilityKit'
import { Configuration } from '@ohos.app.ability.Configuration'
import { PreferencesHelper } from '../core/util/PreferencesHelper'
import { WidgetDataBuilder } from '../widgets/WidgetDataBuilder'
import {
  STORAGE_KEY_WIDGET_DIM_PREFIX,
  STORAGE_KEY_WIDGET_FORM_IDS,
  STORAGE_KEY_WIDGET_NAME_PREFIX,
  WidgetHelper
} from '../widgets/WidgetHelper'
import {
  STORAGE_KEY_HIJRI_CALENDAR_TYPE,
  STORAGE_KEY_HIJRI_OBS_MON_STARTS,
  STORAGE_KEY_HIJRI_OFFSET,
  STORAGE_KEY_LANGUAGE,
  STORAGE_KEY_LANGUAGE_OVERRIDE,
  STORAGE_KEY_TIME_FORMAT
} from '../core/common/StorageKeys'
import { L } from '../i18n/LocalizationHelper'
import { OfflineCityLookup } from '../location/OfflineCityLookup'
import { AppLogger } from '../core/app/AppLogger'
import { PrayerManager } from '../prayer/PrayerManager'

const FORM_DIM_KEY = 'ohos.extra.param.key.form_dimension'
const FORM_NAME_KEY = 'ohos.extra.param.key.form_name' // NEW
const FORM_ID_KEYS: string[] = ['ohos.extra.param.key.form_id', 'ohos.extra.param.key.form_identity']

const TAG = 'EntryFormAbility'
const WIDGET_PAYLOAD_PREFIX = 'widget_payload_'
const NEXT_REFRESH_MINUTES = 15

export default class EntryFormAbility extends FormExtensionAbility {
  private static async doAsyncRefresh(ctx: common.Context, formId: string, dimension: string,
    formName: string): Promise<void> {
    try {
      let safeCtx = ctx
      if (!safeCtx) {
        safeCtx = PreferencesHelper.getContext() as common.Context
      }
      if (!safeCtx) {
        console.error(`[${TAG}] doAsyncRefresh: no valid context available`)
        return
      }
      try {
        await PrayerManager.primeStateMap()
        AppLogger.info(TAG, 'primeStateMap refreshed')
      } catch (e) {
        AppLogger.warn(TAG, `primeStateMap failed: ${(e as Error).message}`)
      }

      // ---- Prime the prayer-state map ----
      //
      // PrayerManager keeps an in-memory `stateMap` cache populated
      // by primeStateMap(). WidgetDataBuilder.build() reads it via
      // PrayerManager.getCheckState(dateKey) to populate the Tracker
      // widget's p1Checked..p5Checked fields.
      //
      // EntryAbility primes this in the main app process. The widget
      // process is a SEPARATE process with its OWN module instance,
      // so its stateMap stays empty unless we prime it here too.
      //
      // Without this call, getCheckState() returns an all-false
      // PrayerCheckState on every widget build, and the Tracker
      // widget renders every prayer as unchecked — even when the
      // user has marked them prayed on the main app.
      //
      // primeStateMap() is idempotent and cheap (one preferences read
      // + JSON.parse). Safe to call on every refresh — it re-reads
      // from disk each time, which also picks up any state the main
      // app wrote since the last refresh.
      try {
        await PrayerManager.primeStateMap()
      } catch (e) { // Non-fatal — the widget will still render, just with stale
        // checked state. Log so the diagnostic path exists.
        AppLogger.warn(TAG, `primeStateMap failed: ${(e as Error).message}`)
      }

      await PreferencesHelper.reloadFromDisk()
      const savedOverride: string = await PreferencesHelper.getString(STORAGE_KEY_LANGUAGE_OVERRIDE, 'system')
      const savedLang: string = await PreferencesHelper.getString(STORAGE_KEY_LANGUAGE, 'en')
      const savedFormat: string = await PreferencesHelper.getString(STORAGE_KEY_TIME_FORMAT, 'System')
      const savedHijriOffset: number = await PreferencesHelper.getNumber(STORAGE_KEY_HIJRI_OFFSET, 0)
      const savedHijriType: string = await PreferencesHelper.getString(STORAGE_KEY_HIJRI_CALENDAR_TYPE, 'UmmAlQura')
      let savedObservations: string =
        await PreferencesHelper.getHijriObservationString(safeCtx, STORAGE_KEY_HIJRI_OBS_MON_STARTS, '')
      if (savedObservations.length === 0) {
        savedObservations = await PreferencesHelper.getString(STORAGE_KEY_HIJRI_OBS_MON_STARTS, '[]')
        if (savedObservations !== '[]') {
          await PreferencesHelper.setHijriObservationString(safeCtx, STORAGE_KEY_HIJRI_OBS_MON_STARTS,
            savedObservations)
        }
      }

      AppStorage.setOrCreate(STORAGE_KEY_LANGUAGE_OVERRIDE, savedOverride)
      AppStorage.setOrCreate(STORAGE_KEY_LANGUAGE, savedLang)
      AppStorage.setOrCreate(STORAGE_KEY_TIME_FORMAT, savedFormat)
      AppStorage.setOrCreate(STORAGE_KEY_HIJRI_OFFSET, savedHijriOffset)
      AppStorage.setOrCreate(STORAGE_KEY_HIJRI_CALENDAR_TYPE, savedHijriType)
      AppStorage.setOrCreate(STORAGE_KEY_HIJRI_OBS_MON_STARTS, savedObservations)

      L.init(safeCtx)
      L.applySystemLanguage(savedOverride)
      await OfflineCityLookup.init(safeCtx)

      if (formId.length === 0) {
        return
      }

      await EntryFormAbility.addFormId(formId)
      await PreferencesHelper.setWidgetString(safeCtx, STORAGE_KEY_WIDGET_DIM_PREFIX + formId, dimension)
      await PreferencesHelper.setWidgetString(safeCtx, STORAGE_KEY_WIDGET_NAME_PREFIX + formId, formName)
      await PreferencesHelper.flushNow()

      // RENAMED variable from 'data' to 'widgetData' to prevent collision
      let widgetData: Record<string, Object>

      if (formName === 'ramadan_widget') {
        widgetData = await WidgetDataBuilder.buildRamadanWidget(dimension, savedLang)
      } else if (formName === 'hijri_date_widget') {
        widgetData = await WidgetDataBuilder.buildDateWidget(safeCtx, dimension, savedLang) // <-- Pass ctx
      } else if (formName === 'event_widget') {
        widgetData = await WidgetDataBuilder.buildEventWidget(safeCtx, dimension, savedLang) // <-- Pass ctx
      } else if (formName === 'adhkar_widget') {
        widgetData = await WidgetDataBuilder.buildAdhkarWidget(safeCtx, dimension, savedLang) // <-- Pass ctx
      } else {
        widgetData = await WidgetDataBuilder.build(dimension, savedLang)
      }
      widgetData.widgetFormName = formName
      widgetData.generatedDateKey = EntryFormAbility.todayKey()

      await PreferencesHelper.setWidgetString(safeCtx, WIDGET_PAYLOAD_PREFIX + formId, JSON.stringify(widgetData))
      const fb = WidgetDataBuilder.toFormBindingData(widgetData)
      await formProvider.updateForm(formId, fb)
      await formProvider.setFormNextRefreshTime(formId, NEXT_REFRESH_MINUTES)

      console.info(`[${TAG}] updateForm SUCCESS formId='${formId}' name='${formName}' dim='${dimension}'`)
    } catch (e) {
      console.error(`[${TAG}] doAsyncRefresh EXCEPTION: ${(e as Error).message}`)
    }
  }

  private static dimensionFromWant(want: Want): string {
    const params: Record<string, Object> | undefined = want.parameters
    if (params === undefined) {
      return '2*2'
    }
    const raw: Object | undefined = params[FORM_DIM_KEY]
    if (typeof raw === 'number') {
      const n: number = raw as number
      if (n === 4) {
        return '4*4'
      }
      if (n === 3) {
        return '2*4'
      }
      return '2*2'
    }
    return '2*2'
  }

  private static formIdFromWant(want: Want): string {
    const params: Record<string, Object> | undefined = want.parameters
    if (params === undefined) {
      return ''
    }
    for (const key of FORM_ID_KEYS) {
      const raw: Object | undefined = params[key]
      if (typeof raw === 'string') {
        const s: string = raw as string
        if (s.length > 0) {
          return s
        }
      }
      if (typeof raw === 'number') {
        return (raw as number).toString()
      }
    }
    return ''
  }

  // NEW HELPER
  private static formNameFromWant(want: Want): string {
    const params: Record<string, Object> | undefined = want.parameters
    if (params === undefined) {
      return 'prayer_widget'
    }
    const raw: Object | undefined = params[FORM_NAME_KEY]
    if (typeof raw === 'string') {
      return raw as string
    }
    return 'prayer_widget' // Default fallback
  }

  // ----------------------------------------------------------
  // WANT PARSING
  // ----------------------------------------------------------

  private static async addFormId(formId: string): Promise<void> {
    if (formId.length === 0) {
      return
    }
    try {
      const ids: string[] = await EntryFormAbility.readFormIds()
      if (ids.indexOf(formId) === -1) {
        ids.push(formId)
        await PreferencesHelper.setWidgetString(PreferencesHelper.getContext() as common.Context,
          STORAGE_KEY_WIDGET_FORM_IDS, JSON.stringify(ids))
      }
    } catch (e) { /* swallow */
    }
  }

  private static async readFormIds(): Promise<string[]> {
    try {
      const json: string = await PreferencesHelper.getWidgetString(PreferencesHelper.getContext() as common.Context,
        STORAGE_KEY_WIDGET_FORM_IDS, '[]')
      const parsed: Object = JSON.parse(json)
      if (!Array.isArray(parsed)) {
        return []
      }
      return parsed as string[]
    } catch (e) {
      return []
    }
  }

  private static todayKey(): string {
    const now = new Date()
    return `${now.getFullYear()}-${now.getMonth() + 1}-${now.getDate()}`
  }

  private static formNameFromPersistedPayload(context: common.Context, formId: string): string {
    const json = PreferencesHelper.getWidgetStringSync(context, WIDGET_PAYLOAD_PREFIX + formId, '')
    if (json.length === 0) {
      return ''
    }
    try {
      const parsed = JSON.parse(json) as Record<string, Object>
      const name = parsed.widgetFormName
      return typeof name === 'string' ? name as string : ''
    } catch (e) {
      return ''
    }
  }

  private static persistedPayload(context: common.Context, formId: string, dimension: string): Record<string, Object> {
    if (formId.length === 0) {
      return EntryFormAbility.placeholderData(dimension)
    }
    const json = PreferencesHelper.getWidgetStringSync(context, WIDGET_PAYLOAD_PREFIX + formId, '')
    if (json.length === 0) {
      return EntryFormAbility.placeholderData(dimension)
    }
    try {
      const parsed = JSON.parse(json) as Record<string, Object>
      parsed.dimension = dimension
      return parsed
    } catch (e) {
      return EntryFormAbility.placeholderData(dimension)
    }
  }
  private static placeholderData(dimension: string): Record<string, Object> {
    const savedOverride: string = AppStorage.get<string>(STORAGE_KEY_LANGUAGE_OVERRIDE) ?? 'system'
    return WidgetDataBuilder.errorData(dimension, '', savedOverride)
  }

  // ----------------------------------------------------------
  // FORM ID ARRAY MANAGEMENT
  // ----------------------------------------------------------

  onAddForm(want: Want): formBindingData.FormBindingData {
    const ctx: common.Context = this.context

    L.init(ctx)
    const savedOverride: string = AppStorage.get<string>(STORAGE_KEY_LANGUAGE_OVERRIDE) ?? 'system'
    L.applySystemLanguage(savedOverride)

    PreferencesHelper.init(ctx).catch((): void => {
    })

    const dimension: string = EntryFormAbility.dimensionFromWant(want)
    const formId: string = EntryFormAbility.formIdFromWant(want)
    const formName: string = EntryFormAbility.formNameFromWant(want) // Extract name

    const retryDelays: number[] = [600, 1500, 3000]
    for (const d of retryDelays) {
      setTimeout((): void => {
        EntryFormAbility.doAsyncRefresh(ctx, formId, dimension, formName).catch((e: Error) => {
          console.error(`[${TAG}] refresh@${d}ms failed: ${e.message}`)
        })
      }, d)
    }

    const initialData: Record<string, Object> = EntryFormAbility.persistedPayload(ctx, formId, dimension)
    return WidgetDataBuilder.toFormBindingData(initialData)
  }

  onUpdateForm(formId: string): void {
    const ctx: common.Context = this.context

    L.init(ctx)
    const savedOverride: string = AppStorage.get<string>(STORAGE_KEY_LANGUAGE_OVERRIDE) ?? 'system'
    L.applySystemLanguage(savedOverride)

    PreferencesHelper.init(ctx).then(async (): Promise<void> => {
      const dim: string = await PreferencesHelper.getWidgetString(ctx, STORAGE_KEY_WIDGET_DIM_PREFIX + formId,
        '2*2') // Read the saved formName from preferences
      let formName: string = await PreferencesHelper.getWidgetString(ctx, STORAGE_KEY_WIDGET_NAME_PREFIX + formId, '')
      if (formName.length === 0) {
        formName = EntryFormAbility.formNameFromPersistedPayload(ctx, formId)
      }
      if (formName.length === 0) {
        formName = 'prayer_widget'
      }
      await EntryFormAbility.doAsyncRefresh(ctx, formId, dim, formName)
    }).catch((e: Error): void => {
      console.error(`[${TAG}] onUpdateForm init failed: ${e.message}`)
    })
  }

  onChangeFormVisibility(newStatus: Record<string, number>): void {
    const ctx: common.Context = this.context
    PreferencesHelper.init(ctx).then(async (): Promise<void> => {
      for (const formId of Object.keys(newStatus)) {
        if (newStatus[formId] > 0) {
          const dim: string =
            await PreferencesHelper.getWidgetString(ctx, STORAGE_KEY_WIDGET_DIM_PREFIX + formId, '2*2')
          let formName: string =
            await PreferencesHelper.getWidgetString(ctx, STORAGE_KEY_WIDGET_NAME_PREFIX + formId, '')
          if (formName.length === 0) {
            formName = EntryFormAbility.formNameFromPersistedPayload(ctx, formId)
          }
          if (formName.length === 0) {
            formName = 'prayer_widget'
          }
          await EntryFormAbility.doAsyncRefresh(ctx, formId, dim, formName)
        }
      }
    }).catch((e: Error): void => {
      console.error(`[${TAG}] visibility refresh failed: ${e.message}`)
    })
  }
  onConfigurationUpdate(newConfig: Configuration): void {
    console.info(`[${TAG}] System config updated, refreshing widgets...`)
    this.reResolveSystemLanguage()
    WidgetHelper.refreshAll().catch((e: Error) => {
      console.error(`[${TAG}] Config refresh failed: ${e.message}`)
    })
  }

  /**
   * If the user picked "Auto Detect" as their language, re-check
   * the device locale every time the app foregrounds or the OS
   * configuration changes.
   */
  private reResolveSystemLanguage(): void {
    const override = AppStorage.get<string>(STORAGE_KEY_LANGUAGE_OVERRIDE)
    if (override !== 'system') {
      return
    }
    const current = AppStorage.get<string>(STORAGE_KEY_LANGUAGE)
    const resolved = L.matchSystemLocale()

    if (current !== resolved) {
      AppLogger.info('EntryAbility', `System language changed → '${resolved}'`)

      L.applySystemLanguage(resolved)

      PreferencesHelper.setString(STORAGE_KEY_LANGUAGE, resolved)
    }
  }
}
