#!/usr/bin/env python3
"""Generate Mornix/Resources/Localizable.xcstrings from a Python table.

Hand-writing a large .xcstrings JSON is error-prone (one misplaced quote breaks
the whole catalog and every localised string silently falls back to its key).
The strings live here as (key, en, zh-Hans, zh-Hant) tuples instead and the
catalog is emitted with json.dump, so it is always well-formed.

zh-Hant is Hong Kong wording (M8-C1): the words follow Apple's own zh-HK
strings of the Clock app, not a script conversion of the zh-Hans column —
Snooze 延遲響鬧, Lap 分圈, Split 分段, Weekdays 平日, Save 儲存.

Re-run after editing the table:
    python3 scripts/gen-strings.py
"""

import json
import os
import sys

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(REPO_ROOT, "Mornix", "Resources", "Localizable.xcstrings")

# key, English, Simplified Chinese, Traditional Chinese (Hong Kong wording)
STRINGS = [
    # ---- tabs & shared (M0) ----
    ("tab.alarms", "Alarm", "闹钟", "鬧鐘"),
    ("tab.clock", "World Clock", "世界时钟", "世界時鐘"),
    ("tab.stopwatch", "Stopwatch", "秒表", "秒錶"),
    ("tab.settings", "Settings", "设置", "設定"),
    ("ad.label", "Ad", "广告", "廣告"),
    ("page.placeholder", "Nothing here yet — coming in a later milestone.", "这里还什么都没有，后续里程碑会填上。", "這裏還甚麼都沒有，後續版本會補上。"),

    # ---- alarms page ----
    ("alarm.defaultLabel", "Alarm", "闹钟", "鬧鐘"),
    ("alarm.add", "Add alarm", "新增闹钟", "新增鬧鐘"),
    ("alarm.edit", "Edit alarm", "编辑闹钟", "編輯鬧鐘"),
    ("alarm.toggle", "Toggle", "开关", "開關"),
    ("summary.title", "Next alarm", "下一次响铃", "下一次響鬧"),
    ("summary.none", "No active alarms", "没有启用的闹钟", "沒有啟用的鬧鐘"),
    ("summary.noneHint", "Tap + to add or enable an existing alarm", "点击 + 新增，或启用一个已有闹钟", "點一下 + 新增，或啟用已有的鬧鐘"),
    ("empty.title", "No alarms yet", "还没有闹钟", "還沒有鬧鐘"),
    ("empty.hint", "Tap + to create your first alarm", "点击 + 创建第一个闹钟", "點一下 + 製作第一個鬧鐘"),

    # ---- repeat descriptions ----
    ("repeat.once", "Once", "仅一次", "只一次"),
    ("repeat.once.expired", "Once · Expired", "仅一次 · 已过期", "只一次 · 已過期"),
    ("repeat.daily", "Every day", "每天", "每日"),
    ("repeat.weekdays", "Weekdays", "周一至周五", "平日"),
    ("repeat.weekends", "Weekends", "周六、周日", "週末"),
    ("repeat.custom", "Custom", "自定义", "自訂"),
    ("repeat.none", "No repeat selected", "未设置重复", "未設定重複"),

    # ---- status pills ----
    ("pill.expired", "Expired", "已过期", "已過期"),
    ("pill.rang", "Rang", "已响", "已響鬧"),
    ("pill.noRepeat", "No repeat", "无重复", "不重複"),
    ("pill.unscheduled", "To reschedule", "待重新调度", "待重新編排"),

    # ---- relative dates ----
    ("date.today", "Today", "今天", "今天"),
    ("date.tomorrow", "Tomorrow", "明天", "明天"),

    # ---- sounds ----
    ("sound.system", "Default", "默认", "預設"),
    ("sound.dawn", "Dawn", "拂晓", "拂曉"),
    ("sound.chime", "Morning chime", "晨钟", "晨鐘"),
    ("sound.birdsong", "Birdsong", "鸟鸣", "鳥鳴"),
    ("sound.sunrise", "Sunrise", "日出", "日出"),
    ("sound.cockcrow", "Rooster", "晨鸡", "晨雞"),
    ("sound.breeze", "Morning breeze", "晨风", "晨風"),

    # ---- toasts ----
    ("toast.saved", "Alarm saved", "闹钟已保存", "鬧鐘已儲存"),
    ("toast.deleted", "Alarm deleted", "闹钟已删除", "鬧鐘已刪除"),
    ("toast.enabled", "Alarm enabled", "闹钟已启用", "鬧鐘已啟用"),
    ("toast.disabled", "Alarm disabled", "闹钟已停用", "鬧鐘已停用"),
    ("toast.needWeekday", "Select at least one weekday", "请至少选择一个星期", "請至少選擇一個星期"),
    ("toast.cannotEnable.rang", "This alarm already rang. Edit its time to use it again", "这个闹钟已经响过，请编辑时间后再启用", "這個鬧鐘已經響過，請編輯時間後再啟用"),
    ("toast.cannotEnable.expired", "This alarm has expired. Edit its time", "这个闹钟已过期，请编辑时间", "這個鬧鐘已過期，請編輯時間"),
    ("toast.cannotEnable.noTime", "This alarm has no time to ring. Edit its repeat", "这个闹钟没有可响铃的时间，请编辑重复", "這個鬧鐘沒有可響鬧的時間，請編輯重複"),

    # ---- editor ----
    ("editor.newTitle", "New Alarm", "新增闹钟", "新增鬧鐘"),
    ("editor.editTitle", "Edit Alarm", "编辑闹钟", "編輯鬧鐘"),
    ("editor.cancel", "Cancel", "取消", "取消"),
    ("editor.save", "Save", "保存", "儲存"),
    ("editor.time", "Time", "时间", "時間"),
    ("editor.repeat", "Repeat", "重复", "重複"),
    ("editor.label", "Label", "标签", "標籤"),
    ("editor.sound", "Sound", "铃声", "鈴聲"),
    ("editor.snooze", "Snooze", "贪睡", "延遲響鬧"),
    ("editor.snoozeMeta", "Delay for %lld minutes after ringing", "响铃后可延迟 %lld 分钟", "響鬧後延遲 %lld 分鐘"),
    # M9-C1: each alarm's own snooze length; "N min" reuses settings.minutes.
    ("editor.snoozeMinutes", "Snooze length", "贪睡时长", "延遲響鬧時長"),
    ("editor.delete", "Delete Alarm", "删除闹钟", "刪除鬧鐘"),
    ("editor.labelPlaceholder", "Label", "标签", "標籤"),
    # M10-B: the preview volume slider under the sound list. The caption is
    # the one thing that keeps the slider from reading as "alarm volume" —
    # the alarm's loudness is the system's, and no app can set it.
    ("editor.previewVolumeNote", "Preview volume only. The alarm itself rings at the system volume.", "仅用于试听。闹钟响起时的音量由系统决定。", "只用於試聽。鬧鐘響鬧時的音量由系統決定。"),
    # The slider's VoiceOver name (without it the slider reads "80%" alone).
    ("editor.previewVolume", "Preview volume", "试听音量", "試聽音量"),
    # Read by VoiceOver on the sound row whose sound is playing (the speaker
    # icon is decorative); read by the UI test as the "is playing" signal.
    ("editor.soundPlaying", "Playing", "正在播放", "正在播放"),

    # ---- confirm dialogs ----
    ("confirm.tomorrow.title", "Set for tomorrow?", "设为明天？", "設為明天？"),
    ("confirm.tomorrow.message", "That time has already passed today. Set it for tomorrow at %@?", "所选时间今天已经过了。要设为明天 %@ 吗？", "所選時間今天已經過了。要設為明天 %@ 嗎？"),
    ("confirm.again", "Choose again", "重新选", "重新選擇"),
    ("confirm.tomorrow", "Tomorrow", "设为明天", "設為明天"),
    ("confirm.delete.title", "Delete Alarm?", "删除闹钟？", "刪除鬧鐘？"),
    ("confirm.delete.message", "Delete this alarm? This cannot be undone.", "确定删除这个闹钟吗？此操作无法撤销。", "確定刪除這個鬧鐘嗎？此操作無法復原。"),
    ("confirm.cancel", "Cancel", "取消", "取消"),
    ("confirm.delete", "Delete", "删除", "刪除"),

    # ---- settings ----
    ("settings.group.alarm", "Alarms", "闹钟", "鬧鐘"),
    ("settings.group.general", "General", "通用", "一般"),
    ("settings.language", "Language", "语言", "語言"),
    ("settings.hourCycle", "Time format", "时间制式", "時間格式"),
    ("settings.appearance", "Appearance", "外观", "外觀"),
    ("settings.snoozeMinutes", "Default snooze", "默认贪睡", "預設延遲響鬧"),
    ("settings.minutes", "%lld min", "%lld 分钟", "%lld 分鐘"),
    ("settings.language.system", "Follow system", "跟随系统", "跟隨系統"),
    ("settings.language.zh", "Simplified Chinese", "简体中文", "簡體中文"),
    ("settings.language.en", "English", "English", "English"),
    # M8-C1: the fourth option of the Settings language menu.
    ("settings.language.zhHant", "Traditional Chinese", "繁体中文", "繁體中文"),
    ("settings.hourCycle.system", "Follow system", "跟随系统", "跟隨系統"),
    ("settings.hourCycle.12", "12-hour", "12 小时制", "12 小時制"),
    ("settings.hourCycle.24", "24-hour", "24 小时制", "24 小時制"),
    ("settings.appearance.system", "System", "跟随系统", "跟隨系統"),
    ("settings.appearance.light", "Light", "浅色", "淺色"),
    ("settings.appearance.dark", "Dark", "深色", "深色"),

    # ---- time wheel (accessibility) ----
    ("wheel.hour", "Hours", "小时", "小時"),
    ("wheel.minute", "Minutes", "分钟", "分鐘"),
    ("wheel.period", "AM / PM", "上午 / 下午", "上午 / 下午"),

    # ---- alarm permission (M2, brief §5) ----
    ("settings.group.permission", "Alarm permission", "闹钟权限", "鬧鐘權限"),
    ("settings.permission", "Alarms", "闹钟", "鬧鐘"),
    ("settings.permission.notDetermined", "Not granted", "未授权", "未授權"),
    ("settings.permission.denied", "Denied", "已拒绝", "已拒絕"),
    ("settings.permission.authorized", "Granted", "已授权", "已授權"),
    ("settings.permission.request", "Allow alarms", "请求权限", "要求權限"),
    ("settings.permission.openSettings", "Open Settings", "去系统设置", "前往系統設定"),
    ("toast.permissionDenied", "Alarm permission is off. Allow it in Settings, then enable the alarm", "闹钟权限未开启，请到系统设置里允许后再启用", "鬧鐘權限未開啟，請到系統設定允許後再啟用"),
    # M9-A: Save refused because the permission is off — a dialog that
    # offers the way to Settings, instead of the toast above.
    ("permission.dialog.title", "Alarm permission is off", "闹钟权限未开启", "鬧鐘權限未開啟"),
    ("permission.dialog.message", "Mornix needs permission to ring alarms. Allow it in Settings, then come back and tap Save.", "简醒需要闹钟权限才能响铃。请到系统设置里允许，回来再点「保存」。", "簡醒需要鬧鐘權限才能響鬧。請到系統設定裡允許，回來再點「儲存」。"),
    ("permission.dialog.go", "Open Settings", "去设置", "前往設定"),

    # ---- scheduling failures (M2, brief §3.5) ----
    ("toast.scheduleFailed", "Couldn't schedule the alarm with the system. Try again", "无法在系统中安排这个闹钟，请重试", "無法在系統中編排這個鬧鐘，請再試一次"),
    ("toast.limitReached", "The system's alarm limit is reached. Delete some alarms first", "系统闹钟数量已达上限，请先删除一些", "系統鬧鐘數量已達上限，請先刪除部分鬧鐘"),

    # ---- ringing page (M2, brief §4; text follows the design's renderRing) ----
    # M9-B: the app's name in the app's language — share cards, copied text, the Settings share row, the ringing page's brand word.
    ("app.name", "Mornix", "简醒", "簡醒"),
    ("ring.brand", "MORNIX", "简醒", "簡醒"),
    ("ring.snooze", "Snooze %lld minutes", "贪睡 %lld 分钟", "延遲響鬧 %lld 分鐘"),
    ("ring.stop", "Stop", "停止", "停止"),
    ("ring.once", "Once", "仅一次", "只一次"),
    ("ring.snoozing", "Snoozing · %@", "贪睡中 · %@", "延遲響鬧中 · %@"),
    ("ring.paused", "Paused", "已暂停", "已暫停"),

    # ---- text handed to AlarmKit (already resolved in the app's language, brief §3.2 route B) ----
    ("alarm.activity.title", "Alarm", "闹钟", "鬧鐘"),
    ("alarm.activity.snoozing", "Snoozing", "贪睡中", "延遲響鬧中"),
    ("alarm.activity.paused", "Paused", "已暂停", "已暫停"),
    ("alarm.activity.pause", "Pause", "暂停", "暫停"),
    ("alarm.activity.resume", "Resume", "继续", "繼續"),
    ("alarm.activity.snoozeButton", "Snooze", "贪睡", "延遲"),
    ("alarm.activity.stopButton", "Stop", "停止", "停止"),

    # ---- world clock (M3, brief appendix 2) ----
    ("clock.add", "Add city", "添加城市", "加入城市"),
    ("clock.title", "Add City", "添加城市", "加入城市"),
    ("clock.searchLabel", "Search city or time zone", "搜索城市或时区", "搜尋城市或時區"),
    ("clock.searchPlaceholder", "For example: Tokyo", "例如：东京", "例如：東京"),
    ("clock.noMatch", "No matching cities found", "没有找到匹配的城市", "找不到符合的城市"),
    ("clock.added", "City added", "已添加城市", "已加入城市"),
    ("clock.addedAlready", "Added", "已添加", "已加入"),
    ("clock.alreadyInList", "This city is already in the list", "这个城市已在列表中", "這個城市已在列表中"),
    ("clock.removed", "City removed", "城市已移除", "已移除城市"),
    ("clock.emptyTitle", "No cities yet", "还没有城市", "還沒有城市"),
    ("clock.emptyHint", "Tap + to add one", "点击 + 添加", "點一下 + 加入"),
    ("clock.today", "Today", "今天", "今天"),
    ("clock.tomorrow", "Tomorrow", "明天", "明天"),
    ("clock.yesterday", "Yesterday", "昨天", "昨天"),
    ("clock.remove", "Remove %@", "删除 %@", "移除 %@"),

    # ---- stopwatch (M3, brief appendix 2) ----
    ("sw.lap", "Lap", "计次", "分圈"),
    ("sw.split", "Split", "单圈", "分段"),
    ("sw.total", "Total", "累计", "總計"),
    ("sw.start", "Start", "启动", "開始"),
    ("sw.pause", "Pause", "暂停", "暫停"),
    ("sw.resume", "Resume", "继续", "繼續"),
    ("sw.reset", "Reset", "重置", "重設"),
    ("sw.share", "Share Result", "分享成绩", "分享成績"),

    # ---- share (M4) ----
    ("share.title", "Share", "分享", "分享"),
    ("share.action", "Share", "分享", "分享"),
    ("share.copyText", "Copy text", "复制文本", "複製文字"),
    ("share.clock.title", "Time Comparison", "时间对照", "時間對照"),
    ("share.stopwatch.title", "Stopwatch Result", "秒表成绩", "秒錶成績"),
    ("share.kind.clock", "World Clock", "世界时钟", "世界時鐘"),
    ("share.kind.stopwatch", "Stopwatch", "秒表", "秒錶"),
    ("share.moreLaps", "… +%lld more", "… 还有 %lld 次", "… 還有 %lld 圈"),
    # M9-B: the app's name (`app.name`) is filled in by SettingsView. No space
    # between the verb and the name in Chinese: "分享 %@" renders "分享 简醒",
    # which is not the ruled "分享简醒".
    ("share.app.subject", "%@", "%@", "%@"),
    ("share.app.message", "%@ — alarms, world clock and stopwatch", "%@ — 闹钟、世界时钟与秒表", "%@ — 鬧鐘、世界時鐘與秒錶"),
    ("settings.share", "Share %@", "分享%@", "分享%@"),
    # M8 stage A: App Store review requires an in-app privacy policy link.
    ("settings.privacy", "Privacy Policy", "隐私政策", "私隱政策"),
    # M11: the ad-consent entry point Google's UMP SDK requires (Settings).
    ("settings.privacyOptions", "Privacy Options", "隐私选项", "私隱選項"),
    # M12: the ⓘ on the banner and the ad-information panel it opens. The
    # wording is the project owner's, approved 2026-12-26 — do not "improve" it.
    ("ad.info.button", "About this ad", "关于这条广告", "關於這則廣告"),
    ("ad.panel.title", "About this ad", "关于这条广告", "關於這則廣告"),
    ("ad.panel.about", "Mornix shows ads to keep the app free. This ad was served by Google and matched to the page you are on, not to you: Mornix does not read your advertising identifier, your location or your activity, and does not track you.", "简醒靠广告保持免费。这条广告由 Google 提供，按你所在页面匹配，而不是按你本人：简醒不读取你的广告标识符、位置或使用记录，也不跟踪你。", "簡醒靠廣告保持免費。這則廣告由 Google 提供，按你所在頁面匹配，而不是按你本人：簡醒不讀取你的廣告標識符、位置或使用紀錄，也不追蹤你。"),
    ("ad.panel.manage", "Manage ad preferences", "管理广告偏好", "管理廣告偏好"),
    ("ad.panel.manage.note", "On iPhone, the advertising identifier is managed in the Settings app.", "在 iPhone 上，广告标识符在「设置」App 中管理。", "在 iPhone 上，廣告標識符在「設定」App 中管理。"),
    ("ad.panel.preferences", "Google ad preferences", "Google 广告偏好", "Google 廣告偏好"),
    ("ad.panel.report", "Report this ad", "举报这条广告", "檢舉這則廣告"),
    ("ad.panel.reason.1", "Inappropriate", "不适当", "不適當"),
    ("ad.panel.reason.2", "Not relevant to me", "与我无关", "與我無關"),
    ("ad.panel.reason.3", "Misleading", "有误导性", "有誤導性"),
    ("ad.panel.reason.4", "Shown too often", "重复出现", "重複出現"),
    ("ad.panel.confirm", "Hide this ad", "隐藏这条广告", "隱藏這則廣告"),
    ("ad.panel.cancel", "Cancel", "取消", "取消"),
    ("ad.reported.note", "This ad is hidden until Mornix restarts.", "已隐藏这条广告，重新启动简醒后恢复。", "已隱藏這則廣告，重新啟動簡醒後恢復。"),
    ("ad.reported.link", "Report to Google", "向 Google 举报", "向 Google 檢舉"),
    ("ad.panel.done", "Done", "完成", "完成"),
    # M12: the Settings row that opens the same panel without a banner behind it.
    ("settings.aboutAds", "About ads", "关于广告", "關於廣告"),
    # M8 stage A: ICP filing number, shown only once mainland China ships.
    # Empty on purpose — the Settings page hides the whole row while it is
    # empty. Fill in every language when the filing number is issued.
    ("settings.icp", "", "", ""),
    ("clock.share", "Share time comparison", "分享时间对照", "分享時間對照"),
    ("toast.copied", "Copied", "已复制", "已複製"),
]

def entry(en, zh, hant):
    return {
        "localizations": {
            "en": {"stringUnit": {"state": "translated", "value": en}},
            "zh-Hans": {"stringUnit": {"state": "translated", "value": zh}},
            "zh-Hant": {"stringUnit": {"state": "translated", "value": hant}},
        }
    }


def main():
    keys = [k for k, _, _, _ in STRINGS]
    dupes = sorted({k for k in keys if keys.count(k) > 1})
    if dupes:
        print("duplicate keys:", dupes, file=sys.stderr)
        return 1
    catalog = {
        "sourceLanguage": "en",
        "version": "1.0",
        "strings": {k: entry(en, zh, hant) for k, en, zh, hant in sorted(STRINGS)},
    }
    with open(OUT, "w", encoding="utf-8") as fh:
        json.dump(catalog, fh, ensure_ascii=False, indent=2)
        fh.write("\n")
    print(f"wrote {os.path.relpath(OUT, REPO_ROOT)}: {len(STRINGS)} strings x 3 languages")
    return 0


if __name__ == "__main__":
    sys.exit(main())
