// Phase 3 plan UI tests (docs/write_todos_improvement_plan.md §2.4.3/§2.4.5).
//
// - TodoPlanSheet: empty state, items/progress, user clear confirmation and
//   the cleared state after the event is appended.
// - TodoPlanLiveDock: conversation-backed visibility — visible while the
//   active branch's latest successful plan has an incomplete item (running
//   or idle), hidden when complete/cleared/failed-without-fallback, with
//   version-selection and tool-revision rebuild contracts.
// - todoStateFromToolParts: success-only projection over in-memory parts.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:OmniChat/core/models/chat_message.dart';
import 'package:OmniChat/core/services/chat/todo_models.dart';
import 'package:OmniChat/features/chat/widgets/chat_message_widget.dart'
    show ToolUIPart;
import 'package:OmniChat/features/chat/widgets/todo_plan_sheet.dart';
import 'package:OmniChat/features/home/controllers/streaming_content_notifier.dart';
import 'package:OmniChat/icons/lucide_adapter.dart';
import 'package:OmniChat/l10n/app_localizations.dart';
import 'package:OmniChat/shared/widgets/snackbar.dart';

Widget _wrap(
  Widget child, {
  Brightness brightness = Brightness.light,
  TextScaler? textScaler,
}) => MaterialApp(
  theme: ThemeData(brightness: brightness),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  builder: textScaler == null
      ? null
      : (context, appChild) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: textScaler),
          child: appChild!,
        ),
  home: Scaffold(body: child),
);

TodoState _state({
  List<TodoItem> items = const [
    TodoItem(content: 'Draft the plan', status: todoStatusCompleted),
    TodoItem(content: 'Implement the feature', status: todoStatusInProgress),
    TodoItem(content: 'Validate the build', status: todoStatusPending),
  ],
  bool updated = true,
}) => TodoState(
  items: items,
  hasExplicitState: true,
  updatedAt: updated ? DateTime(2026, 11, 10, 14, 30) : null,
);

ToolUIPart _todoPart({
  required Object? todos,
  String? content,
  String? status,
  String id = 'call_1',
}) => ToolUIPart(
  id: id,
  toolName: todoToolName,
  arguments: <String, dynamic>{'todos': todos},
  content: content,
  loading: false,
  status: status,
);

ChatMessage _assistantMessage(
  String id, {
  String? groupId,
  int version = 0,
  DateTime? timestamp,
}) => ChatMessage(
  id: id,
  role: 'assistant',
  content: '',
  conversationId: 'c1',
  groupId: groupId,
  version: version,
  timestamp: timestamp ?? DateTime(2026, 11, 10, 14, 0),
);

Map<String, List<ToolUIPart>> _partsWith(
  String messageId,
  List<ToolUIPart> parts,
) => <String, List<ToolUIPart>>{messageId: parts};

List<Map<String, String>> _incompletePlan() => const [
  {'content': 'First step', 'status': 'completed'},
  {'content': 'Second step', 'status': 'in_progress'},
];

List<Map<String, String>> _completedPlan() => const [
  {'content': 'First step', 'status': 'completed'},
  {'content': 'Second step', 'status': 'completed'},
];

void main() {
  group('TodoPlanSheet', () {
    testWidgets('no plan shows the empty state, not a fake plan', (
      tester,
    ) async {
      await tester.pumpWidget(_wrap(TodoPlanSheet(loadPlan: () async => null)));
      await tester.pumpAndSettle();

      expect(find.text('No plan yet'), findsWidgets);
      expect(
        find.textContaining('When a multi-step task starts'),
        findsOneWidget,
      );
      expect(find.text('Clear plan'), findsNothing);
    });

    testWidgets(
      'renders items in order without category sections, with progress and clear action',
      (tester) async {
        await tester.pumpWidget(
          _wrap(
            TodoPlanSheet(
              loadPlan: () async => _state(),
              clearPlan: () async => true,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Current plan'), findsOneWidget);
        expect(find.textContaining('1/3'), findsWidgets);
        expect(find.text('Draft the plan'), findsOneWidget);
        expect(find.text('Implement the feature'), findsOneWidget);
        expect(find.text('Validate the build'), findsOneWidget);
        expect(find.text('Clear plan'), findsOneWidget);

        expect(find.text('IN PROGRESS'), findsNothing);
        expect(find.text('UP NEXT'), findsNothing);
        expect(find.text('COMPLETED'), findsNothing);
        expect(find.text('In progress'), findsNothing);
        expect(find.text('Up next'), findsNothing);
        expect(find.text('Completed'), findsNothing);

        final y0 = tester.getTopLeft(find.text('Draft the plan')).dy;
        final y1 = tester.getTopLeft(find.text('Implement the feature')).dy;
        final y2 = tester.getTopLeft(find.text('Validate the build')).dy;
        expect(y0, lessThan(y1));
        expect(y1, lessThan(y2));
      },
    );

    testWidgets(
      'preserves interleaved order and renders checkmark + strikethrough only for completed items',
      (tester) async {
        final interleaved = _state(
          items: const [
            TodoItem(content: 'Pending first', status: todoStatusPending),
            TodoItem(content: 'Done second', status: todoStatusCompleted),
            TodoItem(
              content: 'Working third',
              status: todoStatusInProgress,
            ),
            TodoItem(content: 'Done fourth', status: todoStatusCompleted),
          ],
        );

        Future<void> verifyForBrightness(
          Brightness brightness,
          Color expectedCheckColor,
        ) async {
          await tester.pumpWidget(
            _wrap(
              TodoPlanSheet(loadPlan: () async => interleaved),
              brightness: brightness,
            ),
          );
          await tester.pumpAndSettle();

          final y0 = tester.getTopLeft(find.text('Pending first')).dy;
          final y1 = tester.getTopLeft(find.text('Done second')).dy;
          final y2 = tester.getTopLeft(find.text('Working third')).dy;
          final y3 = tester.getTopLeft(find.text('Done fourth')).dy;
          expect(y0, lessThan(y1));
          expect(y1, lessThan(y2));
          expect(y2, lessThan(y3));

          void expectRowIcon(
            String label,
            IconData expectedIcon, {
            Color? expectedColor,
          }) {
            final rowFinder = find.ancestor(
              of: find.text(label),
              matching: find.byType(Row),
            );
            expect(rowFinder, findsOneWidget);
            final iconFinder = find.descendant(
              of: rowFinder,
              matching: find.byIcon(expectedIcon),
            );
            expect(iconFinder, findsOneWidget);
            if (expectedColor != null) {
              expect(tester.widget<Icon>(iconFinder).color, expectedColor);
            }
          }

          expectRowIcon('Pending first', Lucide.Circle);
          expectRowIcon(
            'Done second',
            Lucide.Check,
            expectedColor: expectedCheckColor,
          );
          expectRowIcon('Working third', Lucide.Circle);
          expectRowIcon(
            'Done fourth',
            Lucide.Check,
            expectedColor: expectedCheckColor,
          );

          expect(find.byIcon(Lucide.Check), findsNWidgets(2));
          expect(find.byIcon(Lucide.Circle), findsNWidgets(2));
          // Lucide.CheckCircle and Lucide.circleDot share the same IconData.
          expect(find.byIcon(Lucide.CheckCircle), findsNothing);

          expect(
            tester.widget<Text>(find.text('Pending first')).style?.decoration,
            isNull,
          );
          expect(
            tester.widget<Text>(find.text('Done second')).style?.decoration,
            TextDecoration.lineThrough,
          );
          expect(
            tester.widget<Text>(find.text('Working third')).style?.decoration,
            isNull,
          );
          expect(
            tester.widget<Text>(find.text('Done fourth')).style?.decoration,
            TextDecoration.lineThrough,
          );
        }

        await verifyForBrightness(Brightness.light, const Color(0xFF15803D));
        await verifyForBrightness(Brightness.dark, const Color(0xFF22C55E));
      },
    );

    testWidgets(
      'centers row icons vertically against scaled first-line text',
      (tester) async {
        await tester.pumpWidget(
          _wrap(
            TodoPlanSheet(
              loadPlan: () async => _state(
                items: const [
                  TodoItem(content: 'Short done', status: todoStatusCompleted),
                  TodoItem(content: 'Short todo', status: todoStatusPending),
                ],
              ),
            ),
            textScaler: const TextScaler.linear(2.0),
          ),
        );
        await tester.pumpAndSettle();

        void expectAligned(String label, IconData expectedIcon) {
          final textFinder = find.text(label);
          final rowFinder = find.ancestor(
            of: textFinder,
            matching: find.byType(Row),
          );
          final iconFinder = find.descendant(
            of: rowFinder,
            matching: find.byIcon(expectedIcon),
          );
          expect(
            (tester.getCenter(iconFinder).dy -
                    tester.getCenter(textFinder).dy)
                .abs(),
            lessThanOrEqualTo(2.0),
          );
        }

        expectAligned('Short done', Lucide.Check);
        expectAligned('Short todo', Lucide.Circle);
      },
    );

    testWidgets('clear asks for confirmation and shows the cleared state', (
      tester,
    ) async {
      var cleared = 0;
      await tester.pumpWidget(
        _wrap(
          TodoPlanSheet(
            loadPlan: () async => _state(),
            clearPlan: () async {
              cleared++;
              return true;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Clear plan'));
      await tester.pumpAndSettle();
      expect(find.text('Clear this plan?'), findsOneWidget);

      await tester.tap(find.text('Clear plan').last);
      await tester.pumpAndSettle();

      expect(cleared, 1);
      expect(find.text('No active plan'), findsWidgets);
      // The sheet switched to the explicit cleared state; the snackbar lives
      // in the app-level toast host, outside this widget test.
      expect(find.textContaining('was cleared'), findsOneWidget);

      // Fire the toast's auto-dismiss timer, then finish the exit animation
      // before the test navigator (which owns its ticker) is disposed.
      await tester.pump(const Duration(seconds: 4));
      AppSnackBarManager().dismissAll();
      await tester.pumpAndSettle();
    });

    testWidgets('cleared state renders as cleared', (tester) async {
      await tester.pumpWidget(
        _wrap(
          TodoPlanSheet(
            loadPlan: () async =>
                const TodoState(items: <TodoItem>[], hasExplicitState: true),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('No active plan'), findsWidgets);
      expect(find.textContaining('was cleared'), findsOneWidget);
      expect(find.text('Clear plan'), findsNothing);
    });
  });

  group('TodoPlanLiveDock', () {
    testWidgets('hidden when no plan has been written', (tester) async {
      final notifier = StreamingContentNotifier();
      await tester.pumpWidget(
        _wrap(
          TodoPlanLiveDock(
            messages: [_assistantMessage('m1')],
            versionSelections: const <String, int>{},
            toolParts: _partsWith('m1', [
              _todoPart(
                todos: const [],
                content: '{"type":"tool_error","error":"invalid_todos","tool":"write_todos"}',
              ),
            ]),
            notifier: notifier,
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Current plan'), findsNothing);
    });

    testWidgets('shows the plan while a run is active and after it goes idle', (
      tester,
    ) async {
      final notifier = StreamingContentNotifier();
      final parts = _partsWith('m1', [
        _todoPart(
          todos: const [
            {'content': 'First step', 'status': 'completed'},
            {'content': 'Second step', 'status': 'in_progress'},
          ],
        ),
      ]);
      await tester.pumpWidget(
        _wrap(
          TodoPlanLiveDock(
            messages: [
              _assistantMessage('m1', timestamp: DateTime(2026, 11, 10, 12)),
            ],
            versionSelections: const <String, int>{},
            toolParts: parts,
            notifier: notifier,
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Current plan'), findsOneWidget);
      expect(find.text('Second step'), findsOneWidget);
      expect(find.text('1/2'), findsOneWidget);

      // A later tool update replaces the live snapshot; there is no run-state
      // input, so the dock keeps rendering while the plan stays incomplete.
      parts['m1'] = [
        _todoPart(
          todos: const [
            {'content': 'First step', 'status': 'completed'},
            {'content': 'Second step', 'status': 'in_progress'},
            {'content': 'Third step', 'status': 'pending'},
          ],
        ),
      ];
      notifier.notifyToolPartsUpdated('m1');
      await tester.pumpAndSettle();

      expect(find.text('Current plan'), findsOneWidget);
      expect(find.text('1/3'), findsOneWidget);
    });

    testWidgets('stays visible from an older message while idle', (
      tester,
    ) async {
      final notifier = StreamingContentNotifier();
      await tester.pumpWidget(
        _wrap(
          TodoPlanLiveDock(
            messages: [
              _assistantMessage('m1', timestamp: DateTime(2026, 11, 10, 12)),
              _assistantMessage('m2', timestamp: DateTime(2026, 11, 10, 12, 5)),
            ],
            versionSelections: const <String, int>{},
            toolParts: _partsWith('m1', [_todoPart(todos: _incompletePlan())]),
            notifier: notifier,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Current plan'), findsOneWidget);
      expect(find.text('Second step'), findsOneWidget);
    });

    testWidgets('hides once every item is completed', (tester) async {
      final notifier = StreamingContentNotifier();
      final parts = _partsWith('m1', [_todoPart(todos: _incompletePlan())]);
      await tester.pumpWidget(
        _wrap(
          TodoPlanLiveDock(
            messages: [_assistantMessage('m1')],
            versionSelections: const <String, int>{},
            toolParts: parts,
            notifier: notifier,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Current plan'), findsOneWidget);

      final completedPart = _todoPart(todos: _completedPlan(), id: 'call_2');
      parts['m1'] = [completedPart];
      notifier.notifyToolPartsUpdated('m1');
      await tester.pumpAndSettle();

      expect(find.text('Current plan'), findsNothing);
    });

    testWidgets('a newer completed plan hides an older incomplete one', (
      tester,
    ) async {
      final notifier = StreamingContentNotifier();
      await tester.pumpWidget(
        _wrap(
          TodoPlanLiveDock(
            messages: [_assistantMessage('m1'), _assistantMessage('m2')],
            versionSelections: const <String, int>{},
            toolParts: <String, List<ToolUIPart>>{
              'm1': [_todoPart(todos: _incompletePlan())],
              'm2': [_todoPart(todos: _completedPlan(), id: 'call_2')],
            },
            notifier: notifier,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Current plan'), findsNothing);
    });

    testWidgets('hides after an idle user clear via toolRevision', (
      tester,
    ) async {
      final notifier = StreamingContentNotifier();
      final parts = _partsWith('m1', [_todoPart(todos: _incompletePlan())]);
      await tester.pumpWidget(
        _wrap(
          TodoPlanLiveDock(
            messages: [_assistantMessage('m1')],
            versionSelections: const <String, int>{},
            toolParts: parts,
            notifier: notifier,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Current plan'), findsOneWidget);

      // User clear appends a successful `todos: []` event even when no stream
      // notifier exists for the message.
      parts['m1'] = [
        ...parts['m1']!,
        _todoPart(
          todos: const [],
          id: 'user_clear_1',
          content: buildTodoResultContent(
            items: const <TodoItem>[],
            changed: true,
            cleared: true,
          ),
        ),
      ];
      notifier.notifyToolPartsUpdated('m1');
      await tester.pumpAndSettle();

      expect(find.text('Current plan'), findsNothing);
    });

    testWidgets('ignores a failed retry and keeps the previous plan', (
      tester,
    ) async {
      final notifier = StreamingContentNotifier();
      await tester.pumpWidget(
        _wrap(
          TodoPlanLiveDock(
            messages: [_assistantMessage('m1'), _assistantMessage('m2')],
            versionSelections: const <String, int>{},
            toolParts: <String, List<ToolUIPart>>{
              'm1': [_todoPart(todos: _incompletePlan())],
              'm2': [
                _todoPart(
                  todos: const [],
                  id: 'call_failed',
                  content: '{"type":"tool_error","error":"invalid_todos","tool":"write_todos"}',
                ),
              ],
            },
            notifier: notifier,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Current plan'), findsOneWidget);
      expect(find.text('Second step'), findsOneWidget);
    });

    testWidgets('projects only the selected version branch', (tester) async {
      final notifier = StreamingContentNotifier();
      final messages = [
        _assistantMessage('m_old', groupId: 'g1', version: 0),
        _assistantMessage('m_new', groupId: 'g1', version: 1),
      ];
      final parts = <String, List<ToolUIPart>>{
        'm_old': [_todoPart(todos: _incompletePlan())],
        'm_new': [_todoPart(todos: _completedPlan(), id: 'call_new')],
      };

      Widget dock(Map<String, int> selections) => _wrap(
        TodoPlanLiveDock(
          messages: messages,
          versionSelections: selections,
          toolParts: parts,
          notifier: notifier,
        ),
      );

      await tester.pumpWidget(dock(const <String, int>{'g1': 0}));
      await tester.pumpAndSettle();
      expect(find.text('Current plan'), findsOneWidget);
      expect(find.text('Second step'), findsOneWidget);

      await tester.pumpWidget(dock(const <String, int>{'g1': 1}));
      await tester.pumpAndSettle();
      expect(find.text('Current plan'), findsNothing);
    });

    testWidgets(
      'defaults to expanded ordered checklist with per-row icons and strikethrough',
      (tester) async {
        final notifier = StreamingContentNotifier();
        final parts = _partsWith('m1', [
          _todoPart(
            todos: const [
              {'content': 'Pending first', 'status': 'pending'},
              {'content': 'Done second', 'status': 'completed'},
              {'content': 'Working third', 'status': 'in_progress'},
              {'content': 'Done fourth', 'status': 'completed'},
            ],
          ),
        ]);

        Future<void> verifyForBrightness(
          Brightness brightness,
          Color expectedCheckColor,
        ) async {
          await tester.pumpWidget(
            _wrap(
              TodoPlanLiveDock(
                messages: [_assistantMessage('m1')],
                versionSelections: const <String, int>{},
                toolParts: parts,
                notifier: notifier,
              ),
              brightness: brightness,
            ),
          );
          await tester.pumpAndSettle();

          final y0 = tester.getTopLeft(find.text('Pending first')).dy;
          final y1 = tester.getTopLeft(find.text('Done second')).dy;
          final y2 = tester.getTopLeft(find.text('Working third')).dy;
          final y3 = tester.getTopLeft(find.text('Done fourth')).dy;
          expect(y0, lessThan(y1));
          expect(y1, lessThan(y2));
          expect(y2, lessThan(y3));

          void expectRowIcon(
            String label,
            IconData expectedIcon, {
            Color? expectedColor,
          }) {
            final rowFinder = find.ancestor(
              of: find.text(label),
              matching: find.byType(Row),
            );
            expect(rowFinder, findsOneWidget);
            final iconFinder = find.descendant(
              of: rowFinder,
              matching: find.byIcon(expectedIcon),
            );
            expect(iconFinder, findsOneWidget);
            if (expectedColor != null) {
              expect(tester.widget<Icon>(iconFinder).color, expectedColor);
            }
          }

          expectRowIcon('Pending first', Lucide.Circle);
          expectRowIcon(
            'Done second',
            Lucide.Check,
            expectedColor: expectedCheckColor,
          );
          expectRowIcon('Working third', Lucide.Circle);
          expectRowIcon(
            'Done fourth',
            Lucide.Check,
            expectedColor: expectedCheckColor,
          );

          expect(find.byIcon(Lucide.CheckCircle), findsNothing);
          expect(
            tester.widget<Text>(find.text('Pending first')).style?.decoration,
            isNull,
          );
          expect(
            tester.widget<Text>(find.text('Done second')).style?.decoration,
            TextDecoration.lineThrough,
          );
          expect(
            tester.widget<Text>(find.text('Working third')).style?.decoration,
            isNull,
          );
          expect(
            tester.widget<Text>(find.text('Done fourth')).style?.decoration,
            TextDecoration.lineThrough,
          );
        }

        await verifyForBrightness(Brightness.light, const Color(0xFF15803D));
        await verifyForBrightness(Brightness.dark, const Color(0xFF22C55E));
      },
    );

    testWidgets('collapses and re-expands in-place on header tap', (
      tester,
    ) async {
      final notifier = StreamingContentNotifier();
      final parts = _partsWith('m1', [
        _todoPart(
          todos: const [
            {'content': 'First step', 'status': 'completed'},
            {'content': 'Second step', 'status': 'in_progress'},
            {'content': 'Third step', 'status': 'pending'},
          ],
        ),
      ]);
      await tester.pumpWidget(
        _wrap(
          TodoPlanLiveDock(
            messages: [_assistantMessage('m1')],
            versionSelections: const <String, int>{},
            toolParts: parts,
            notifier: notifier,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('First step'), findsOneWidget);
      expect(find.text('Second step'), findsOneWidget);
      expect(find.text('Third step'), findsOneWidget);
      expect(find.byIcon(Icons.expand_less), findsOneWidget);

      await tester.tap(find.text('Current plan'));
      await tester.pumpAndSettle();

      expect(find.text('First step'), findsNothing);
      expect(find.text('Third step'), findsNothing);
      expect(find.text('Second step'), findsOneWidget);
      expect(find.byIcon(Icons.expand_more), findsOneWidget);

      await tester.tap(find.text('Current plan'));
      await tester.pumpAndSettle();

      expect(find.text('First step'), findsOneWidget);
      expect(find.text('Second step'), findsOneWidget);
      expect(find.text('Third step'), findsOneWidget);
      expect(find.byIcon(Icons.expand_less), findsOneWidget);
    });

    testWidgets('updates item checkmarks and progress live via toolRevision', (
      tester,
    ) async {
      final notifier = StreamingContentNotifier();
      final parts = _partsWith('m1', [
        _todoPart(
          todos: const [
            {'content': 'First step', 'status': 'completed'},
            {'content': 'Second step', 'status': 'in_progress'},
            {'content': 'Third step', 'status': 'pending'},
          ],
        ),
      ]);
      await tester.pumpWidget(
        _wrap(
          TodoPlanLiveDock(
            messages: [_assistantMessage('m1')],
            versionSelections: const <String, int>{},
            toolParts: parts,
            notifier: notifier,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('1/3'), findsOneWidget);
      expect(
        tester.widget<Text>(find.text('Second step')).style?.decoration,
        isNull,
      );

      parts['m1'] = [
        _todoPart(
          todos: const [
            {'content': 'First step', 'status': 'completed'},
            {'content': 'Second step', 'status': 'completed'},
            {'content': 'Third step', 'status': 'in_progress'},
          ],
        ),
      ];
      notifier.notifyToolPartsUpdated('m1');
      await tester.pumpAndSettle();

      expect(find.text('2/3'), findsOneWidget);
      final secondRow = find.ancestor(
        of: find.text('Second step'),
        matching: find.byType(Row),
      );
      expect(
        find.descendant(of: secondRow, matching: find.byIcon(Lucide.Check)),
        findsOneWidget,
      );
      expect(
        tester.widget<Text>(find.text('Second step')).style?.decoration,
        TextDecoration.lineThrough,
      );
    });

    testWidgets(
      'auto-collapses when soft keyboard opens inside resizeToAvoidBottomInset Scaffold and respects manual re-expand',
      (tester) async {
        addTearDown(tester.view.resetViewInsets);
        final notifier = StreamingContentNotifier();
        final parts = _partsWith('m1', [
          _todoPart(
            todos: const [
              {'content': 'First step', 'status': 'completed'},
              {'content': 'Second step', 'status': 'in_progress'},
              {'content': 'Third step', 'status': 'pending'},
            ],
          ),
        ]);

        await tester.pumpWidget(
          _wrap(
            Column(
              children: [
                const Expanded(child: SizedBox()),
                TodoPlanLiveDock(
                  messages: [_assistantMessage('m1')],
                  versionSelections: const <String, int>{},
                  toolParts: parts,
                  notifier: notifier,
                ),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('First step'), findsOneWidget);
        expect(find.byIcon(Icons.expand_less), findsOneWidget);

        tester.view.viewInsets = const FakeViewPadding(bottom: 300);
        await tester.pumpAndSettle();

        expect(find.text('First step'), findsNothing);
        expect(find.byIcon(Icons.expand_more), findsOneWidget);

        await tester.tap(find.text('Current plan'));
        await tester.pumpAndSettle();
        expect(find.text('First step'), findsOneWidget);
        expect(find.byIcon(Icons.expand_less), findsOneWidget);

        tester.view.viewInsets = const FakeViewPadding(bottom: 320);
        await tester.pumpAndSettle();
        expect(find.text('First step'), findsOneWidget);
        expect(find.byIcon(Icons.expand_less), findsOneWidget);

        final listBoxFinder = find.byKey(const ValueKey('todo-dock-list-box'));
        final kbMaxHeight = tester
            .widget<ConstrainedBox>(listBoxFinder)
            .constraints
            .maxHeight;

        // Dismissing keyboard dynamically restores the expanded list's maxHeight.
        tester.view.viewInsets = FakeViewPadding.zero;
        await tester.pumpAndSettle();
        expect(find.text('First step'), findsOneWidget);
        final restoredMaxHeight = tester
            .widget<ConstrainedBox>(listBoxFinder)
            .constraints
            .maxHeight;
        expect(restoredMaxHeight, greaterThan(kbMaxHeight));

        // Re-opening keyboard triggers auto-collapse again.
        tester.view.viewInsets = const FakeViewPadding(bottom: 300);
        await tester.pumpAndSettle();
        expect(find.text('First step'), findsNothing);
        expect(find.byIcon(Icons.expand_more), findsOneWidget);
      },
    );

    testWidgets(
      'inline clear button is disabled while running without collapsing header and clears plan when idle',
      (tester) async {
        final notifier = StreamingContentNotifier();
        final parts = _partsWith('m1', [_todoPart(todos: _incompletePlan())]);
        var cleared = 0;

        Widget buildDock({required bool isRunning}) => _wrap(
          TodoPlanLiveDock(
            messages: [_assistantMessage('m1')],
            versionSelections: const <String, int>{},
            toolParts: parts,
            notifier: notifier,
            isRunning: isRunning,
            clearPlan: () async {
              cleared++;
              parts['m1'] = [
                ...parts['m1']!,
                _todoPart(
                  todos: const [],
                  id: 'user_clear_dock',
                  content: buildTodoResultContent(
                    items: const <TodoItem>[],
                    changed: true,
                    cleared: true,
                  ),
                ),
              ];
              notifier.notifyToolPartsUpdated('m1');
              return true;
            },
          ),
        );

        await tester.pumpWidget(buildDock(isRunning: true));
        await tester.pumpAndSettle();

        final clearFinder = find.byKey(const ValueKey('todo-dock-clear-button'));
        expect(clearFinder, findsOneWidget);
        expect(tester.widget<IconButton>(clearFinder).onPressed, isNull);

        // Tapping disabled clear icon must not collapse the dock header.
        await tester.tap(clearFinder);
        await tester.pumpAndSettle();
        expect(find.text('First step'), findsOneWidget);
        expect(find.byIcon(Icons.expand_less), findsOneWidget);
        expect(find.text('Clear this plan?'), findsNothing);

        await tester.pumpWidget(buildDock(isRunning: false));
        await tester.pumpAndSettle();
        expect(tester.widget<IconButton>(clearFinder).onPressed, isNotNull);

        await tester.tap(clearFinder);
        await tester.pumpAndSettle();
        expect(find.text('Clear this plan?'), findsOneWidget);

        await tester.tap(find.text('Clear plan'));
        await tester.pumpAndSettle();

        expect(cleared, 1);
        expect(find.text('Current plan'), findsNothing);

        await tester.pump(const Duration(seconds: 4));
        AppSnackBarManager().dismissAll();
        await tester.pumpAndSettle();
      },
    );

    testWidgets('recovers clearing spinner when clearPlan throws', (
      tester,
    ) async {
      final notifier = StreamingContentNotifier();
      final parts = _partsWith('m1', [_todoPart(todos: _incompletePlan())]);

      await tester.pumpWidget(
        _wrap(
          TodoPlanLiveDock(
            messages: [_assistantMessage('m1')],
            versionSelections: const <String, int>{},
            toolParts: parts,
            notifier: notifier,
            clearPlan: () async => throw StateError('boom'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('todo-dock-clear-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Clear plan'));
      await tester.pumpAndSettle();

      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.byIcon(Lucide.Eraser), findsOneWidget);
      expect(
        tester
            .widget<IconButton>(
              find.byKey(const ValueKey('todo-dock-clear-button')),
            )
            .onPressed,
        isNotNull,
      );
      expect(
        AppSnackBarManager().activeToasts.any(
          (entry) =>
              entry.notification.message == "Couldn't clear the plan" &&
              entry.notification.type == NotificationType.error,
        ),
        isTrue,
      );

      await tester.pump(const Duration(seconds: 4));
      AppSnackBarManager().dismissAll();
      await tester.pumpAndSettle();
    });

    testWidgets(
      'aborts pending clear if conversationId switches while dialog is open',
      (tester) async {
        final notifier = StreamingContentNotifier();
        final convId = ValueNotifier<String>('c1');
        addTearDown(convId.dispose);
        final parts = _partsWith('m1', [_todoPart(todos: _incompletePlan())]);
        var cleared = 0;

        await tester.pumpWidget(
          _wrap(
            ValueListenableBuilder<String>(
              valueListenable: convId,
              builder: (context, cid, _) => TodoPlanLiveDock(
                conversationId: cid,
                messages: [_assistantMessage('m1')],
                versionSelections: const <String, int>{},
                toolParts: parts,
                notifier: notifier,
                clearPlan: () async {
                  cleared++;
                  return true;
                },
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('todo-dock-clear-button')));
        await tester.pumpAndSettle();
        expect(find.text('Clear this plan?'), findsOneWidget);

        convId.value = 'c2';
        await tester.pumpAndSettle();

        await tester.tap(find.text('Clear plan'));
        await tester.pumpAndSettle();

        expect(cleared, 0);
      },
    );

    testWidgets(
      'resets collapsed state when a new plan starts after previous plan completed in same conversation',
      (tester) async {
        final notifier = StreamingContentNotifier();
        final parts = _partsWith('m1', [_todoPart(todos: _incompletePlan())]);

        await tester.pumpWidget(
          _wrap(
            TodoPlanLiveDock(
              conversationId: 'c1',
              messages: [_assistantMessage('m1')],
              versionSelections: const <String, int>{},
              toolParts: parts,
              notifier: notifier,
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Current plan'));
        await tester.pumpAndSettle();
        expect(find.text('First step'), findsNothing);

        parts['m1'] = [_todoPart(todos: _completedPlan(), id: 'call_done')];
        notifier.notifyToolPartsUpdated('m1');
        await tester.pumpAndSettle();
        expect(find.text('Current plan'), findsNothing);

        parts['m1'] = [
          ...parts['m1']!,
          _todoPart(
            todos: const [
              {'content': 'Plan two first', 'status': 'completed'},
              {'content': 'Plan two second', 'status': 'in_progress'},
            ],
            id: 'call_plan2',
          ),
        ];
        notifier.notifyToolPartsUpdated('m1');
        await tester.pumpAndSettle();

        expect(find.text('Plan two first'), findsOneWidget);
        expect(find.text('Plan two second'), findsOneWidget);
        expect(find.byIcon(Icons.expand_less), findsOneWidget);
      },
    );

    testWidgets('conversation switch resets collapsed dock back to expanded', (
      tester,
    ) async {
      final notifier = StreamingContentNotifier();
      final parts = _partsWith('m1', [
        _todoPart(
          todos: const [
            {'content': 'First step', 'status': 'completed'},
            {'content': 'Second step', 'status': 'in_progress'},
          ],
        ),
      ]);

      Widget buildDock(String conversationId) => _wrap(
        TodoPlanLiveDock(
          conversationId: conversationId,
          messages: [_assistantMessage('m1')],
          versionSelections: const <String, int>{},
          toolParts: parts,
          notifier: notifier,
        ),
      );

      await tester.pumpWidget(buildDock('c1'));
      await tester.pumpAndSettle();
      expect(find.text('First step'), findsOneWidget);

      await tester.tap(find.text('Current plan'));
      await tester.pumpAndSettle();
      expect(find.text('First step'), findsNothing);

      await tester.pumpWidget(buildDock('c2'));
      await tester.pumpAndSettle();
      expect(find.text('First step'), findsOneWidget);
    });

    testWidgets(
      'centers dock row icons vertically against scaled first-line text',
      (tester) async {
        final notifier = StreamingContentNotifier();
        await tester.pumpWidget(
          _wrap(
            TodoPlanLiveDock(
              messages: [_assistantMessage('m1')],
              versionSelections: const <String, int>{},
              toolParts: _partsWith('m1', [
                _todoPart(
                  todos: const [
                    {'content': 'Short done', 'status': 'completed'},
                    {'content': 'Short todo', 'status': 'pending'},
                  ],
                ),
              ]),
              notifier: notifier,
            ),
            textScaler: const TextScaler.linear(2.0),
          ),
        );
        await tester.pumpAndSettle();

        void expectAligned(String label, IconData expectedIcon) {
          final textFinder = find.text(label);
          final rowFinder = find.ancestor(
            of: textFinder,
            matching: find.byType(Row),
          );
          final iconFinder = find.descendant(
            of: rowFinder,
            matching: find.byIcon(expectedIcon),
          );
          expect(
            (tester.getCenter(iconFinder).dy -
                    tester.getCenter(textFinder).dy)
                .abs(),
            lessThanOrEqualTo(2.0),
          );
        }

        expectAligned('Short done', Lucide.Check);
        expectAligned('Short todo', Lucide.Circle);
      },
    );
  });

  group('todoStateFromToolParts', () {
    test('ignores failed and interrupted parts', () {
      expect(
        todoStateFromToolParts([
          _todoPart(
            todos: const [
              {'content': 'A', 'status': 'pending'},
            ],
            status: 'interrupted',
          ),
        ]),
        isNull,
      );
      expect(
        todoStateFromToolParts([
          _todoPart(
            todos: const [
              {'content': 'A', 'status': 'pending'},
            ],
            content: '{"type":"tool_error","error":"invalid_todos","tool":"write_todos"}',
          ),
        ]),
        isNull,
      );
    });

    test('last successful part wins', () {
      final state = todoStateFromToolParts([
        _todoPart(
          todos: const [
            {'content': 'old', 'status': 'pending'},
          ],
        ),
        _todoPart(
          todos: const [
            {'content': 'new', 'status': 'completed'},
          ],
        ),
      ]);
      expect(state, isNotNull);
      expect(state!.items.single.content, 'new');
    });

    test('cleared snapshot projects an explicit empty state', () {
      final state = todoStateFromToolParts([
        _todoPart(
          todos: const [],
          content: buildTodoResultContent(
            items: const <TodoItem>[],
            changed: true,
            cleared: true,
          ),
        ),
      ]);
      expect(state, isNotNull);
      expect(state!.isCleared, isTrue);
    });
  });

  group('StreamingContentNotifier toolRevision', () {
    test('bumps for tool updates without a per-message notifier and on clear', () {
      final notifier = StreamingContentNotifier();
      var revisions = 0;
      notifier.toolRevision.addListener(() => revisions++);

      notifier.notifyToolPartsUpdated('not-streaming');
      expect(revisions, 1);

      notifier.clear();
      expect(revisions, 2);

      notifier.dispose();
    });

    test('ignores tool updates after dispose', () {
      final notifier = StreamingContentNotifier();
      notifier.dispose();

      expect(() => notifier.notifyToolPartsUpdated('m1'), returnsNormally);
    });
  });
}
