import 'dart:async';

import 'package:flutter/foundation.dart';

/// 一条本机会话日程。日期按桌面当地的年月日解释，修改虚拟时区不会把全天日程移到前一天。
class const AgendaEvent._({
  required final int id,
  required final DateTime day,
  required final String title,
  required final String place,
  required final String notes,
  required final Duration? time,
  required final Duration length,
  required final bool remind,
  required final bool work,
}) {
  bool get allDay => time == null;
  DateTime get start => DateTime(day.year, day.month, day.day, time?.inHours ?? 0, (time?.inMinutes ?? 0) % 60);
  DateTime get end => allDay ? DateTime(day.year, day.month, day.day + 1) : start.add(length);
  String get clock =>
      allDay ? '全天' : '${start.hour.toString().padLeft(2, '0')}:${start.minute.toString().padLeft(2, '0')}';
  String get summary => allDay ? title : '$clock  $title';
}

/// 托盘、锁屏和日历共享的数据源。按自然日索引；编辑时对照原条目的身份，避免写回过期对话框。
/// 仅为下一个提醒设置单次计时器，校时时重算。没有日程或会话结束时不轮询。
class DesktopAgenda extends ChangeNotifier {
  DesktopAgenda({required this.now, required this.clockChanges, required this.onReminder}) {
    clockChanges.addListener(_reschedule);
  }

  final DateTime Function() now;
  final Listenable clockChanges;
  final ValueChanged<AgendaEvent> onReminder;
  final _byDay = <DateTime, List<AgendaEvent>>{};
  final _pending = <int, AgendaEvent>{};
  Timer? _alarm;
  int _sequence = 0;

  static DateTime day(DateTime time) => DateTime(time.year, time.month, time.day);
  List<AgendaEvent> on(DateTime date) => _byDay[day(date)] ?? const [];
  bool has(DateTime date) => _byDay.containsKey(day(date));

  /// 展示区日期范围含首尾。搜索匹配标题、地点和说明。
  List<AgendaEvent> between(DateTime first, DateTime last, {String query = ''}) {
    final start = day(first), end = day(last);
    final key = query.trim().toLowerCase();
    return [
      for (final entry in _byDay.entries)
        if (!entry.key.isBefore(start) && !entry.key.isAfter(end))
          for (final event in entry.value)
            if (key.isEmpty || '${event.title} ${event.place} ${event.notes}'.toLowerCase().contains(key)) event,
    ]..sort(_compare);
  }

  static int _compare(AgendaEvent a, AgendaEvent b) {
    final order = a.day.compareTo(b.day);
    if (order != 0) return order;
    if (a.allDay != b.allDay) return a.allDay ? -1 : 1;
    final time = a.start.compareTo(b.start);
    return time != 0 ? time : a.id.compareTo(b.id);
  }

  AgendaEvent save({
    AgendaEvent? previous,
    required DateTime date,
    required String title,
    String notes = '',
    String place = '',
    Duration? time,
    Duration length = const Duration(hours: 1),
    bool remind = false,
    bool work = false,
  }) {
    if (title.trim().isEmpty) throw ArgumentError('请填写事件名称。');
    if (time != null &&
        (time.isNegative || time.inDays != 0 || length.inMinutes <= 0 || length > const Duration(hours: 24))) {
      throw ArgumentError('事件时间无效。');
    }
    if (previous != null && !_unlink(previous)) throw StateError('日程已经改变，请重新选择。');
    final event = AgendaEvent._(
      id: previous?.id ?? ++_sequence,
      day: day(date),
      title: title.trim(),
      place: place.trim(),
      notes: notes.trim(),
      time: time,
      length: length,
      remind: remind && time != null,
      work: work,
    );
    _byDay[event.day] = List.unmodifiable(<AgendaEvent>[...on(date), event]..sort(_compare));
    if (event.remind && event.start.isAfter(now())) _pending[event.id] = event;
    _reschedule();
    notifyListeners();
    return event;
  }

  bool _unlink(AgendaEvent event) {
    final entries = _byDay[event.day];
    if (entries == null || !entries.contains(event)) return false;
    if (entries.length == 1) {
      _byDay.remove(event.day);
    } else {
      _byDay[event.day] = List.unmodifiable(entries.where((e) => e != event));
    }
    _pending.remove(event.id);
    return true;
  }

  bool remove(AgendaEvent event) {
    if (!_unlink(event)) return false;
    _reschedule();
    notifyListeners();
    return true;
  }

  void _reschedule() {
    _alarm?.cancel();
    _alarm = null;
    if (_pending.isEmpty) return;
    final current = now();
    DateTime? next;
    final arrived = <AgendaEvent>[];
    for (final event in _pending.values) {
      final start = event.start;
      if (!start.isAfter(current)) {
        arrived.add(event);
      } else if (next == null || start.isBefore(next)) {
        next = start;
      }
    }
    // 避免 Web 定时器超过单次最大毫秒延迟；远期提醒只在有待办时复核。
    if (next != null) {
      final delay = next.difference(current);
      _alarm = Timer(delay.inDays > 20 ? const Duration(days: 20) : delay, _reschedule);
    }
    for (final event in arrived) {
      if (_pending.remove(event.id) == event) onReminder(event);
    }
  }

  @override
  void dispose() {
    clockChanges.removeListener(_reschedule);
    _alarm?.cancel();
    super.dispose();
  }
}
