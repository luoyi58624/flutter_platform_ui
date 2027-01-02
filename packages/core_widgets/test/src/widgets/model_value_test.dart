import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:core_widgets/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../cores/div/support/el_finders.dart' show ElTextFinders;

void main() {
  testWidgets('value：用户只请求改变；父级接受、拒绝或修正都不回调', (tester) async {
    final changes = <int>[];
    final log = <String>[];
    final rendered = <int>[];
    Widget scene(int value) => _app(_Counter(value: value, onChanged: changes.add, log: log, renderedValues: rendered));

    await tester.pumpWidget(scene(1));
    expect(find.elText('1'), findsOneWidget);
    expect(log, isEmpty);
    expect(changes, isEmpty);

    await tester.tap(find.byType(_Counter));
    await tester.pump();
    expect(find.elText('1'), findsOneWidget);
    expect(changes, [2]);
    expect(log, isEmpty);

    // 父级拒绝：即使重建传入的还是原值，再次操作也从该值发起。
    await tester.pumpWidget(scene(1));
    expect(find.elText('1'), findsOneWidget);
    await tester.tap(find.byType(_Counter));
    expect(changes, [2, 2]);
    expect(log, isEmpty);

    // 父级接受请求后才同步组件状态。
    await tester.pumpWidget(scene(2));
    expect(find.elText('2'), findsOneWidget);
    expect(log, ['1→2']);
    expect(changes, [2, 2]);

    rendered.clear();
    await tester.tap(find.byType(_Counter));
    await tester.pumpWidget(scene(10));
    expect(find.elText('10'), findsOneWidget);
    expect(rendered, [10]);
    expect(log, ['1→2', '2→10']);
    expect(changes, [2, 2, 3]);
    await tester.pump();
    expect(rendered, [10], reason: '受控值已在当帧生效，无需再构建一次');
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('固定 value 不自行切换，移除绑定后可自行切换，再受控时交还外部', (tester) async {
    await tester.pumpWidget(_app(const _Counter(value: 5)));
    final counter = find.byType(_Counter);
    await tester.tap(counter);
    await tester.pump();
    expect(find.elText('5'), findsOneWidget);
    await tester.pumpWidget(_app(const _Counter()));
    await tester.tap(counter);
    await tester.pump();
    expect(find.elText('6'), findsOneWidget);
    await tester.pumpWidget(_app(const _Counter(value: 5)));
    expect(find.elText('5'), findsOneWidget);
  });

  testWidgets('modelValue 没有 onChanged 也能双向同步', (tester) async {
    final model = ValueNotifier(3);
    addTearDown(model.dispose);
    await tester.pumpWidget(_app(_Counter(modelValue: model)));
    await tester.tap(find.byType(_Counter));
    expect(model.value, 4);
    model.value = 8;
    await tester.pump();
    expect(find.elText('8'), findsOneWidget);
  });

  testWidgets('modelValue：用户操作写回模型并报告一次；外部改模型组件跟随并报告一次', (tester) async {
    final model = ValueNotifier(0);
    addTearDown(model.dispose);
    final changes = <int>[];
    await tester.pumpWidget(_app(_Counter(modelValue: model, onChanged: changes.add)));

    await tester.tap(find.byType(_Counter));
    await tester.pump();
    expect(model.value, 1);
    expect(find.elText('1'), findsOneWidget);
    expect(changes, [1]);

    model.value = 7;
    await tester.pump();
    expect(find.elText('7'), findsOneWidget);
    expect(changes, [1, 7]);
  });

  testWidgets('都不传时使用 defaultValue；可空类型缺省为 null', (tester) async {
    await tester.pumpWidget(_app(const Column(children: [_Counter(), _Nullable()])));
    expect(find.elText('0'), findsOneWidget);
    expect(find.elText('null'), findsOneWidget);
  });

  testWidgets('父级清空可空值不触发回调，空模型仍能双向同步', (tester) async {
    final model = ValueNotifier<int?>(null);
    addTearDown(model.dispose);
    final changes = <int?>[];
    await tester.pumpWidget(_app(_Nullable(value: 4, onChanged: changes.add)));
    await tester.pumpWidget(_app(_Nullable(value: null, onChanged: changes.add)));
    expect(find.elText('null'), findsOneWidget);
    expect(changes, isEmpty);
    await tester.pumpWidget(_app(_Nullable(modelValue: model, onChanged: changes.add)));
    final state = tester.state<_NullableState>(find.byType(_Nullable));
    state.setValue(2);
    expect(model.value, 2);
    model.value = null;
    await tester.pump();
    expect(state.value, isNull);
    expect(changes, [2, null]);
  });

  testWidgets('同一个模型绑定两个组件：互相跟随，各报告一次', (tester) async {
    final model = ValueNotifier(0);
    addTearDown(model.dispose);
    final a = <int>[], b = <int>[];
    await tester.pumpWidget(
      _app(
        Column(
          children: [
            _Counter(key: Key('a'), modelValue: model, onChanged: a.add),
            _Counter(key: Key('b'), modelValue: model, onChanged: b.add),
          ],
        ),
      ),
    );

    await tester.tap(find.byKey(Key('a')));
    await tester.pump();
    expect(find.elText('1'), findsNWidgets(2));
    expect(a, [1]);
    expect(b, [1]);
  });

  testWidgets('同一个 ValueNotifier 供模型绑定与受控组件共用，两路用户操作均可写回', (tester) async {
    final model = ValueNotifier(1);
    addTearDown(model.dispose);
    final bound = Key('bound');
    final controlled = Key('controlled');
    final boundChanges = <int>[];
    final controlledChanges = <int>[];
    await tester.pumpWidget(
      _app(
        ValueListenableBuilder(
          valueListenable: model,
          builder: (_, current, _) {
            return Column(
              children: [
                _Counter(key: bound, modelValue: model, onChanged: boundChanges.add),
                _Counter(
                  key: controlled,
                  value: current,
                  onChanged: (value) {
                    controlledChanges.add(value);
                    model.value = value;
                  },
                ),
              ],
            );
          },
        ),
      ),
    );
    expect(find.elText('1'), findsNWidgets(2));

    await tester.tap(find.byKey(bound));
    await tester.pump();
    expect(find.elText('2'), findsNWidgets(2));
    expect(boundChanges, [2]);
    expect(controlledChanges, isEmpty, reason: '父级回传受控值不会引发回调');

    await tester.tap(find.byKey(controlled));
    await tester.pump();
    expect(find.elText('3'), findsNWidgets(2));
    expect(boundChanges, [2, 3]);
    expect(controlledChanges, [3]);
  });

  testWidgets('换 modelValue：监听转移到新模型，显示新模型的值，不触发 onChanged', (tester) async {
    final first = _Model(1), second = _Model(5);
    addTearDown(first.dispose);
    addTearDown(second.dispose);
    final changes = <int>[];
    final rendered = <int>[];
    Widget scene(ValueNotifier<int> model) =>
        _app(_Counter(modelValue: model, onChanged: changes.add, renderedValues: rendered));

    await tester.pumpWidget(scene(first));
    expect(find.elText('1'), findsOneWidget);
    expect(first.listening, isTrue);
    expect(changes, isEmpty);
    rendered.clear();
    await tester.pumpWidget(scene(second));
    expect(find.elText('5'), findsOneWidget);
    expect(first.listening, isFalse);
    expect(second.listening, isTrue);
    expect(changes, isEmpty);
    await tester.pump();
    expect(rendered, [5], reason: '换绑已在当帧生效，无需再构建一次');

    first.value = 9;
    await tester.pump();
    expect(find.elText('5'), findsOneWidget);

    second.value = 6;
    await tester.pump();
    expect(find.elText('6'), findsOneWidget);
    expect(changes, [6]);
  });

  testWidgets('受控值与 modelValue 之间切换静默生效，离开模型后解除监听', (tester) async {
    final model = _Model(3);
    addTearDown(model.dispose);
    final changes = <int>[];
    await tester.pumpWidget(_app(_Counter(value: 1, onChanged: changes.add)));

    await tester.pumpWidget(_app(_Counter(modelValue: model, onChanged: changes.add)));
    expect(find.elText('3'), findsOneWidget);
    expect(model.listening, isTrue);
    expect(changes, isEmpty);

    model.value = 4;
    await tester.pump();
    expect(find.elText('4'), findsOneWidget);
    expect(changes, [4]);

    await tester.pumpWidget(_app(_Counter(value: 8, onChanged: changes.add)));
    expect(find.elText('8'), findsOneWidget);
    expect(model.listening, isFalse);
    expect(changes, [4]);

    model.value = 9;
    await tester.pump();
    expect(find.elText('8'), findsOneWidget);
    expect(changes, [4]);
  });

  testWidgets('卸载后不再监听模型，保留的写入回调也不能提交', (tester) async {
    final model = _Model(0);
    addTearDown(model.dispose);
    final changes = <int>[];
    await tester.pumpWidget(_app(_Counter(modelValue: model, onChanged: changes.add)));
    expect(model.listening, isTrue);
    final write = tester.state<_CounterState>(find.byType(_Counter)).setValue;
    await tester.pumpWidget(_app(Div()));
    expect(model.listening, isFalse);
    write(7);
    expect(model.value, 0);
    model.value = 1;
    await tester.pump();
    expect(changes, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('用户改值先更新组件再写回模型，用户和外部改值都在同步后报告', (tester) async {
    final model = ValueNotifier(3);
    addTearDown(model.dispose);
    final key = GlobalKey<_CounterState>();
    final log = <String>[];
    await tester.pumpWidget(
      _app(
        _Counter(
          key: key,
          modelValue: model,
          log: log,
          onChanged: (value) => log.add('通知 $value 时模型为 ${model.value}，组件为 ${key.currentState!.value}'),
        ),
      ),
    );
    expect(find.elText('3'), findsOneWidget);
    expect(log, isEmpty, reason: '从模型读取初始值时不触发变化通知');

    void recordWriteback() => log.add('写回 ${model.value} 时组件为 ${key.currentState!.value}');
    model.addListener(recordWriteback);
    await tester.tap(find.byType(_Counter));
    expect(log, ['3→4', '写回 4 时组件为 4', '通知 4 时模型为 4，组件为 4']);
    model.removeListener(recordWriteback);

    log.clear();
    model.value = 5;
    expect(log, ['4→5', '通知 5 时模型为 5，组件为 5']);
    key.currentState!.setValue(5);
    model.value = 5;
    expect(log, ['4→5', '通知 5 时模型为 5，组件为 5'], reason: '写入同值不会再次通知');
    await tester.pump();
    expect(find.elText('5'), findsOneWidget);
  });

  testWidgets('外部监听在值送达组件前更新模型，组件对读到的新值报告一次', (tester) async {
    final model = ValueNotifier(0);
    addTearDown(model.dispose);
    model.addListener(() {
      if (model.value == 1) model.value = 2;
    });
    final changes = <int>[];
    await tester.pumpWidget(_app(_Counter(modelValue: model, onChanged: changes.add)));

    model.value = 1;
    expect(model.value, 2);
    expect(changes, [2]);
    await tester.pump();
    expect(find.elText('2'), findsOneWidget);
  });

  testWidgets('写回触发同步校正时，只报告已经同步的值，不能在最后重报旧请求', (tester) async {
    final model = ValueNotifier(0);
    addTearDown(model.dispose);
    final changes = <int>[];
    await tester.pumpWidget(_app(_Counter(modelValue: model, onChanged: changes.add)));

    // 第一次改为 1 被校正为 2；第二次先改为 4 再回到请求值 3。
    void correct() {
      if (model.value == 1) model.value = 2;
      if (model.value != 3) return;
      model.removeListener(correct);
      model.value = 4;
      model.value = 3;
    }

    model.addListener(correct);
    await tester.tap(find.byType(_Counter));
    expect(model.value, 2);
    expect(changes, [2]);
    await tester.tap(find.byType(_Counter));
    expect(model.value, 3);
    expect(changes, [2, 4, 3]);
  });

  testWidgets('receiveValue：更新组件，不写回模型，不触发 onChanged', (tester) async {
    final model = ValueNotifier(0);
    addTearDown(model.dispose);
    final changes = <int>[];
    final key = GlobalKey<_CounterState>();
    await tester.pumpWidget(_app(_Counter(key: key, modelValue: model, onChanged: changes.add)));

    key.currentState!.receive(4);
    await tester.pump();
    expect(find.elText('4'), findsOneWidget);
    expect(model.value, 0);
    expect(changes, isEmpty);
  });
}

class _Model<T> extends ValueNotifier<T> {
  _Model(super.value);

  bool get listening => hasListeners;
}

Widget _app(Widget child) => Directionality(textDirection: .ltr, child: child);

class _Counter extends ModelValue<int> {
  const _Counter({super.key, super.value, super.modelValue, super.onChanged, this.log, this.renderedValues});

  final List<String>? log;
  final List<int>? renderedValues;

  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState extends State<_Counter> with ModelValueMixin<_Counter, int> {
  @override
  int get defaultValue => 0;

  void receive(int next) => receiveValue(next);

  @override
  void didChangeValue(int previous) => widget.log?.add('$previous→$value');

  @override
  Widget build(BuildContext context) {
    widget.renderedValues?.add(value);
    return Div(
      style: const Style(width: 40, height: 20),
      event: Event(onTap: (_) => setValue(value + 1)),
      child: Text('$value'),
    );
  }
}

class _Nullable extends ModelValue<int?> {
  const _Nullable({super.value, super.modelValue, super.onChanged});

  @override
  State<_Nullable> createState() => _NullableState();
}

class _NullableState extends State<_Nullable> with ModelValueMixin<_Nullable, int?> {
  @override
  Widget build(BuildContext context) => Text('$value');
}
