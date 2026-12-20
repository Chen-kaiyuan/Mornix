#!/usr/bin/env python3
"""Generate Mornix/Resources/Localizable.xcstrings from a Python table.

Hand-writing a large .xcstrings JSON is error-prone (one misplaced quote breaks
the whole catalog and every localised string silently falls back to its key).
The strings live here as (key, en, zh-Hans) tuples instead and the catalog is
emitted with json.dump, so it is always well-formed.

Re-run after editing the table:
    python3 scripts/gen-strings.py
"""

import json
import os
import sys

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(REPO_ROOT, "Mornix", "Resources", "Localizable.xcstrings")

# key, English, Simplified Chinese
STRINGS = [
    # ---- tabs & shared (M0) ----
    ("tab.alarms", "Alarm", "闹钟"),
    ("tab.clock", "World Clock", "世界时钟"),
    ("tab.stopwatch", "Stopwatch", "秒表"),
    ("tab.settings", "Settings", "设置"),
    ("ad.label", "Ad", "广告"),
    ("page.placeholder", "Nothing here yet — coming in a later milestone.", "这里还什么都没有，后续里程碑会填上。"),

    # ---- alarms page ----
    ("alarm.defaultLabel", "Alarm", "闹钟"),
    ("alarm.add", "Add alarm", "新增闹钟"),
    ("alarm.edit", "Edit alarm", "编辑闹钟"),
    ("alarm.toggle", "Toggle", "开关"),
    ("summary.title", "Next alarm", "下一次响铃"),
    ("summary.none", "No active alarms", "没有启用的闹钟"),
    ("summary.noneHint", "Tap + to add or enable an existing alarm", "点击 + 新增，或启用一个已有闹钟"),
    ("empty.title", "No alarms yet", "还没有闹钟"),
    ("empty.hint", "Tap + to create your first alarm", "点击 + 创建第一个闹钟"),

    # ---- repeat descriptions ----
    ("repeat.once", "Once", "仅一次"),
    ("repeat.once.expired", "Once · Expired", "仅一次 · 已过期"),
    ("repeat.daily", "Every day", "每天"),
    ("repeat.weekdays", "Weekdays", "周一至周五"),
    ("repeat.weekends", "Weekends", "周六、周日"),
    ("repeat.custom", "Custom", "自定义"),
    ("repeat.none", "No repeat selected", "未设置重复"),

    # ---- status pills ----
    ("pill.expired", "Expired", "已过期"),
    ("pill.rang", "Rang", "已响"),
    ("pill.noRepeat", "No repeat", "无重复"),
    ("pill.unscheduled", "To reschedule", "待重新调度"),

    # ---- relative dates ----
    ("date.today", "Today", "今天"),
    ("date.tomorrow", "Tomorrow", "明天"),

    # ---- sounds ----
    ("sound.system", "Default", "默认"),

    # ---- toasts ----
    ("toast.saved", "Alarm saved", "闹钟已存储"),
    ("toast.deleted", "Alarm deleted", "闹钟已删除"),
    ("toast.enabled", "Alarm enabled", "闹钟已启用"),
    ("toast.disabled", "Alarm disabled", "闹钟已停用"),
    ("toast.needWeekday", "Select at least one weekday", "请至少选择一个星期"),
    ("toast.cannotEnable.rang", "This alarm already rang. Edit its time to use it again", "这个闹钟已经响过，请编辑时间后再启用"),
    ("toast.cannotEnable.expired", "This alarm has expired. Edit its time", "这个闹钟已过期，请编辑时间"),
    ("toast.cannotEnable.noTime", "This alarm has no time to ring. Edit its repeat", "这个闹钟没有可响铃的时间，请编辑重复"),

    # ---- editor ----
    ("editor.newTitle", "New Alarm", "新增闹钟"),
    ("editor.editTitle", "Edit Alarm", "编辑闹钟"),
    ("editor.cancel", "Cancel", "取消"),
    ("editor.save", "Save", "存储"),
    ("editor.time", "Time", "时间"),
    ("editor.repeat", "Repeat", "重复"),
    ("editor.label", "Label", "标签"),
    ("editor.sound", "Sound", "铃声"),
    ("editor.snooze", "Snooze", "贪睡"),
    ("editor.snoozeMeta", "Delay for %lld minutes after ringing", "响铃后可延迟 %lld 分钟"),
    ("editor.delete", "Delete Alarm", "删除闹钟"),
    ("editor.labelPlaceholder", "Label", "标签"),

    # ---- confirm dialogs ----
    ("confirm.tomorrow.title", "Set for tomorrow?", "设为明天？"),
    ("confirm.tomorrow.message", "That time has already passed today. Set it for tomorrow at %@?", "所选时间今天已经过了。要设为明天 %@ 吗？"),
    ("confirm.again", "Choose again", "重新选"),
    ("confirm.tomorrow", "Tomorrow", "设为明天"),
    ("confirm.delete.title", "Delete Alarm?", "删除闹钟？"),
    ("confirm.delete.message", "Delete this alarm? This cannot be undone.", "确定删除这个闹钟吗？此操作无法撤销。"),
    ("confirm.cancel", "Cancel", "取消"),
    ("confirm.delete", "Delete", "删除"),

    # ---- settings ----
    ("settings.group.alarm", "Alarms", "闹钟"),
    ("settings.group.general", "General", "通用"),
    ("settings.language", "Language", "语言"),
    ("settings.hourCycle", "Time format", "时间制式"),
    ("settings.appearance", "Appearance", "外观"),
    ("settings.snoozeMinutes", "Default snooze", "默认贪睡"),
    ("settings.minutes", "%lld min", "%lld 分钟"),
    ("settings.language.system", "Follow system", "跟随系统"),
    ("settings.language.zh", "Simplified Chinese", "简体中文"),
    ("settings.language.en", "English", "English"),
    ("settings.hourCycle.system", "Follow system", "跟随系统"),
    ("settings.hourCycle.12", "12-hour", "12 小时制"),
    ("settings.hourCycle.24", "24-hour", "24 小时制"),
    ("settings.appearance.system", "System", "跟随系统"),
    ("settings.appearance.light", "Light", "浅色"),
    ("settings.appearance.dark", "Dark", "深色"),
    ("settings.note", "No ads on Settings", "设置页不展示广告"),

    # ---- time wheel (accessibility) ----
    ("wheel.hour", "Hours", "小时"),
    ("wheel.minute", "Minutes", "分钟"),
    ("wheel.period", "AM / PM", "上午 / 下午"),

    # ---- alarm permission (M2, brief §5) ----
    ("settings.group.permission", "Alarm permission", "闹钟权限"),
    ("settings.permission", "Alarms", "闹钟"),
    ("settings.permission.notDetermined", "Not granted", "未授权"),
    ("settings.permission.denied", "Denied", "已拒绝"),
    ("settings.permission.authorized", "Granted", "已授权"),
    ("settings.permission.request", "Allow alarms", "请求权限"),
    ("settings.permission.openSettings", "Open Settings", "去系统设置"),
    ("toast.permissionDenied", "Alarm permission is off. Allow it in Settings, then enable the alarm", "闹钟权限未开启，请到系统设置里允许后再启用"),

    # ---- scheduling failures (M2, brief §3.5) ----
    ("toast.scheduleFailed", "Couldn't schedule the alarm with the system. Try again", "无法在系统中安排这个闹钟，请重试"),
    ("toast.limitReached", "The system's alarm limit is reached. Delete some alarms first", "系统闹钟数量已达上限，请先删除一些"),

    # ---- ringing page (M2, brief §4; text follows the design's renderRing) ----
    ("ring.brand", "MORNIX", "MORNIX"),
    ("ring.snooze", "Snooze %lld minutes", "贪睡 %lld 分钟"),
    ("ring.stop", "Stop", "停止"),
    ("ring.once", "Once", "仅一次"),
    ("ring.noAds", "No ads during ringing, stop, or snooze", "响铃与停止 / 贪睡流程不展示广告"),
    ("ring.snoozing", "Snoozing · %@", "贪睡中 · %@"),
    ("ring.paused", "Paused", "已暂停"),

    # ---- text handed to AlarmKit (already resolved in the app's language, brief §3.2 route B) ----
    ("alarm.activity.title", "Alarm", "闹钟"),
    ("alarm.activity.snoozing", "Snoozing", "贪睡中"),
    ("alarm.activity.paused", "Paused", "已暂停"),
    ("alarm.activity.pause", "Pause", "暂停"),
    ("alarm.activity.resume", "Resume", "继续"),
    ("alarm.activity.snoozeButton", "Snooze", "贪睡"),
    ("alarm.activity.stopButton", "Stop", "停止"),

    # ---- world clock (M3, brief appendix 2) ----
    ("clock.add", "Add city", "添加城市"),
    ("clock.title", "Add City", "添加城市"),
    ("clock.searchLabel", "Search city or time zone", "搜索城市或时区"),
    ("clock.searchPlaceholder", "For example: Tokyo", "例如：东京、 Tokyo"),
    ("clock.noMatch", "No matching cities found", "没有找到匹配的城市"),
    ("clock.added", "City added", "城市已添加"),
    ("clock.addedAlready", "Added", "已在列表中"),
    ("clock.alreadyInList", "This city is already in the list", "这个城市已在列表中"),
    ("clock.removed", "City removed", "城市已移除"),
    ("clock.emptyTitle", "No cities yet", "还没有城市"),
    ("clock.emptyHint", "Tap + to add one", "点击 + 添加"),
    ("clock.today", "Today", "今天"),
    ("clock.tomorrow", "Tomorrow", "明天"),
    ("clock.yesterday", "Yesterday", "昨天"),
    ("clock.remove", "Remove %@", "删除 %@"),

    # ---- stopwatch (M3, brief appendix 2) ----
    ("sw.lap", "Lap", "计次"),
    ("sw.split", "Split", "单圈"),
    ("sw.total", "Total", "累计"),
    ("sw.start", "Start", "启动"),
    ("sw.pause", "Pause", "暂停"),
    ("sw.resume", "Resume", "继续"),
    ("sw.reset", "Reset", "重置"),
    ("sw.share", "Share Result", "分享成绩"),

    # ---- share (M4) ----
    ("share.title", "Share", "分享"),
    ("share.action", "Share", "分享"),
    ("share.copyText", "Copy text", "复制文本"),
    ("share.clock.title", "Time Comparison", "时间对照"),
    ("share.stopwatch.title", "Stopwatch Result", "秒表成绩"),
    ("share.kind.clock", "World Clock", "世界时钟"),
    ("share.kind.stopwatch", "Stopwatch", "秒表"),
    ("share.moreLaps", "… +%lld more", "… 还有 %lld 次"),
    ("share.app.subject", "Mornix", "Mornix"),
    ("share.app.message", "Mornix — alarms, world clock and stopwatch", "Mornix — 闹钟、世界时钟与秒表"),
    ("settings.share", "Share Mornix", "分享 Mornix"),
    # M8 stage A: App Store review requires an in-app privacy policy link.
    ("settings.privacy", "Privacy Policy", "隐私政策"),
    # M8 stage A: ICP filing number, shown only once mainland China ships.
    # Empty on purpose — the Settings page hides the whole row while it is
    # empty. Fill in both languages when the filing number is issued.
    ("settings.icp", "", ""),
    ("clock.share", "Share time comparison", "分享时间对照"),
    ("toast.copied", "Copied", "已复制"),
]

def entry(en, zh):
    return {
        "localizations": {
            "en": {"stringUnit": {"state": "translated", "value": en}},
            "zh-Hans": {"stringUnit": {"state": "translated", "value": zh}},
        }
    }


def main():
    keys = [k for k, _, _ in STRINGS]
    dupes = sorted({k for k in keys if keys.count(k) > 1})
    if dupes:
        print("duplicate keys:", dupes, file=sys.stderr)
        return 1
    catalog = {
        "sourceLanguage": "en",
        "version": "1.0",
        "strings": {k: entry(en, zh) for k, en, zh in sorted(STRINGS)},
    }
    with open(OUT, "w", encoding="utf-8") as fh:
        json.dump(catalog, fh, ensure_ascii=False, indent=2)
        fh.write("\n")
    print(f"wrote {os.path.relpath(OUT, REPO_ROOT)}: {len(STRINGS)} strings x 2 languages")
    return 0


if __name__ == "__main__":
    sys.exit(main())
