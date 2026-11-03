import '../utils/ist.dart';

enum TaskColorCategory {
  dueToday,
  dueNotToday,
  doneToday,
}

class Task {
  final String id;
  final String description;
  final String type;
  final String deadline;
  final String? status;
  final String? lastProgressDate;
  final List<Map<String, dynamic>>? progressLogs;
  final String? createdAt;

  Task({
    required this.id,
    required this.description,
    required this.type,
    required this.deadline,
    this.status,
    this.lastProgressDate,
    this.progressLogs,
    this.createdAt,
  });

  factory Task.fromJson(Map<String, dynamic> json) {
    return Task(
      id: json['id'] as String,
      description: json['description'] as String,
      type: json['type'] as String,
      deadline: json['deadline'] as String,
      status: json['status'] as String?,
      lastProgressDate: json['last_progress_date'] as String?,
      createdAt: json['created_at'] as String?,
      progressLogs: (json['progress_logs'] as List<dynamic>?)
          ?.map((e) => Map<String, dynamic>.from(e as Map))
          .toList(),
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{
      'id': id,
      'description': description,
      'type': type,
      'deadline': deadline,
    };
    if (status != null) map['status'] = status;
    if (lastProgressDate != null) map['last_progress_date'] = lastProgressDate;
    if (progressLogs != null) map['progress_logs'] = progressLogs;
    if (createdAt != null) map['created_at'] = createdAt;
    return map;
  }

  bool get isDaily => type == 'daily';
  bool get isTrivial => type == 'trivial';
  bool get isPenalty => type == 'penalty';
  bool get isDone => status == 'done';
  bool get isFailed => status == 'failed';
  bool get isPending => !isDaily && !isPenalty && (status == null || status == 'pending');

  String? get createdIso {
    if (createdAt != null) return createdAt;
    final parts = id.split('-');
    if (parts.length >= 2) {
      final ms = int.tryParse(parts[1]);
      if (ms != null) {
        return DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true).toIso8601String();
      }
    }
    return null;
  }

  bool requiresDailyProgress([DateTime? now]) {
    if (type != 'normal' || !isPending) return false;
    now ??= nowUtc();
    // 1. Not on the day the task is ending (deadline day)
    if (isSameIstDay(deadline, now)) return false;
    // 2. Not if past deadline
    if (isPastDeadline(deadline, now)) return false;

    // 3. Not on the day the task is created
    final cIso = createdIso;
    if (cIso != null && isSameIstDay(cIso, now)) return false;

    // 4. Must be strictly between creation day and deadline day in IST
    if (cIso != null) {
      final nowDay = todayIstDateString(now);
      final createdDay = todayIstDateString(toUtcInstant(cIso));
      if (nowDay.compareTo(createdDay) <= 0) return false;
      final deadlineDay = todayIstDateString(toUtcInstant(deadline));
      if (nowDay.compareTo(deadlineDay) >= 0) return false;
    }

    return true;
  }

  bool hasProgressToday([DateTime? now]) {
    if (lastProgressDate == null) return false;
    return lastProgressDate == todayIstDateString(now);
  }

  bool needsProgressToday([DateTime? now]) {
    return requiresDailyProgress(now) && !hasProgressToday(now);
  }

  TaskColorCategory colorCategory([DateTime? now]) {
    now ??= nowUtc();
    final late = isPastDeadline(deadline, now);
    final recurringDone = (isDaily || isPenalty) && !isDailyActionableToday(deadline, now) && !late;

    if (isDone || recurringDone) {
      return TaskColorCategory.doneToday;
    }
    if (late || isFailed || isSameIstDay(deadline, now)) {
      return TaskColorCategory.dueToday;
    }
    return TaskColorCategory.dueNotToday;
  }
}

