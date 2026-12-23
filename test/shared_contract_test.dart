import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:fnb_commitment/models/task.dart';
import 'package:fnb_commitment/state/app_state.dart';
import 'package:fnb_commitment/utils/ist.dart';

import 'fakes.dart';

class _BlockRealHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    throw UnsupportedError(
      'SAFETY GUARD: real outbound HTTP call attempted during Flutter tests!',
    );
  }
}

void main() {
  late Map<String, dynamic> contract;

  setUpAll(() {
    HttpOverrides.global = _BlockRealHttpOverrides();
    final fixtureFile = File('../tests/fixtures/shared_contract.json');
    contract = jsonDecode(fixtureFile.readAsStringSync()) as Map<String, dynamic>;
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('safety guard: real HttpClient creation is blocked', () {
    expect(() => HttpClient(), throwsUnsupportedError);
  });

  test('contract: advanceDeadline24h matches shared fixture', () {
    for (final raw in contract['advance_deadline_24h'] as List<dynamic>) {
      final c = raw as Map<String, dynamic>;
      expect(
        advanceDeadline24h(c['input'] as String),
        c['expected'],
        reason: 'input=${c['input']}',
      );
    }
  });

  test('contract: IST day checks match shared fixture', () {
    for (final raw in contract['ist_day_checks'] as List<dynamic>) {
      final c = raw as Map<String, dynamic>;
      final now = DateTime.parse(c['now_utc'] as String).toUtc();
      expect(isSameIstDay(c['iso'] as String, now), c['expected_same_ist_day'], reason: c['name'] as String);
      expect(todayIstDateString(now), c['expected_today_ist'], reason: c['name'] as String);
    }
  });

  test('contract: daily progress gate matches shared fixture', () {
    for (final raw in contract['daily_progress_gate'] as List<dynamic>) {
      final c = raw as Map<String, dynamic>;
      final task = Task.fromJson(c['task'] as Map<String, dynamic>);
      final now = DateTime.parse(c['now_utc'] as String).toUtc();
      expect(task.needsProgressToday(now), c['expected_needs_progress'], reason: c['name'] as String);
    }
  });

  test('contract: word count matches shared fixture', () {
    for (final raw in contract['word_count'] as List<dynamic>) {
      final c = raw as Map<String, dynamic>;
      expect(countWords(c['text'] as String), c['expected'], reason: c['text'] as String);
    }
  });

  test('contract: color category matches shared fixture', () {
    for (final raw in contract['color_category'] as List<dynamic>) {
      final c = raw as Map<String, dynamic>;
      final task = Task.fromJson(c['task'] as Map<String, dynamic>);
      final now = DateTime.parse(c['now_utc'] as String).toUtc();
      expect(task.colorCategory(now).name, c['expected'], reason: c['name'] as String);
    }
  });

  test('contract: penalty progression and crisis daily fine match shared fixture', () async {
    for (final raw in contract['penalty_progression'] as List<dynamic>) {
      final c = raw as Map<String, dynamic>;
      final fake = FakeGithub(
        initialContent: jsonEncode({
          'penalty': {'month': '2026-08', 'miss_count': c['miss_count']},
          'crisis_mode': c['crisis_mode'],
          'tasks': [],
        }),
      );
      final app = AppState(github: fake);
      await app.refresh();
      expect(app.nextPenalty, c['expected_next_penalty']);
    }

    for (final raw in contract['crisis_daily_fine'] as List<dynamic>) {
      final c = raw as Map<String, dynamic>;
      final fake = FakeGithub(
        initialContent: jsonEncode({
          'penalty': {'month': '2026-08', 'miss_count': 0},
          'crisis_mode': true,
          'crisis_daily': {
            'date': todayIstDateString(),
            'tasks_done': c['tasks_done'],
          },
          'tasks': [],
        }),
      );
      final app = AppState(github: fake);
      await app.refresh();
      expect(app.crisisCurrentFine, c['expected_fine']);
    }
  });
}
