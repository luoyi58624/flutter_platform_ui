import 'package:core_widgets/base_widgets.dart'
    show
        Button,
        Checkbox,
        Radio,
        Tag,
        TagState,
        Switch,
        Preview,
        Input,
        InputState,
        Table,
        App,
        Components,
        TokenExt;
import 'package:docs/gallery.dart' show ExampleGallery;
import 'package:core_widgets/cores.dart'
    show Div, Editable, EditableState, RenderDiv, Scroll;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/widgets.dart' show PageView;
import 'package:docs/examples/base_widgets/canvas.dart';
import 'package:docs/preview.g.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ios_ui/ios_ui.dart'
    show IosActivityIndicator, IosComponents, Slider, Switch, Input, IosVersion;
import 'package:android_ui/android_ui.dart' show Button, ButtonGroup, Checkbox;
import 'package:win_ui/win_ui.dart' show WinToggleButton;

void main() {
  Finder label(Object text) =>
      find.byWidgetPredicate((w) => w is Div && w.child == text);

  Future<void> show(WidgetTester tester, String id) async {
    final entry = exampleIndex.singleWhere((e) => e.id == id);
    Components.instance = ExampleGallery.componentsFor(id);
    await tester.pumpWidget(
      App(
        child: Directionality(
          textDirection: .ltr,
          child: Center(
            child: SizedBox(
              width: 232,
              height: entry.preview.size!.height - 48,
              child: KeyedSubtree(key: ValueKey(id), child: entry.build()),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.tapAt(tester.getCenter(label(text).first));
    await tester.pumpAndSettle();
  }

  testWidgets('iOS date rolls leap day back to the last valid day', (
    tester,
  ) async {
    await show(tester, 'iosDatePicker');
    expect(label('2024-02-29'), findsOneWidget);
    await tap(tester, '2025');
    expect(label('2025-02-28'), findsOneWidget);
    await tap(tester, '03');
    expect(label('2025-03-28'), findsOneWidget);
  });

  testWidgets('iOS wheel ignores full departures', (tester) async {
    await show(tester, 'iosPicker');
    await tap(tester, '10:00 (full)');
    expect(label('Departure: 9:00'), findsOneWidget);
    await tap(tester, '11:00');
    expect(label('Departure: 11:00'), findsOneWidget);
  });

  testWidgets('iOS removal requires confirmation', (tester) async {
    await show(tester, 'iosAlertDialog');
    await tap(tester, 'Remove ticket');
    await tap(tester, 'Cancel');
    expect(label('Kyoto to Osaka'), findsOneWidget);
    await tap(tester, 'Remove ticket');
    await tap(tester, 'Remove');
    expect(label('Ticket removed'), findsOneWidget);
    await tap(tester, 'Restore');
    expect(label('Kyoto to Osaka'), findsOneWidget);
  });

  testWidgets('iOS long press opens note commands and refreshes the menu', (
    tester,
  ) async {
    await show(tester, 'iosContextMenu');
    await tester.longPressAt(tester.getCenter(label('Travel notes')));
    await tester.pumpAndSettle();
    await tap(tester, 'Pin note');
    expect(label('Pinned'), findsOneWidget);
    await tester.longPressAt(tester.getCenter(label('Travel notes')));
    await tester.pumpAndSettle();
    expect(label('Unpin'), findsOneWidget);
    await tap(tester, 'Archive');
    await tap(tester, 'Restore note');
    expect(label('Travel notes'), findsOneWidget);
  });

  testWidgets('iOS reminder draft only commits on Save', (tester) async {
    await show(tester, 'iosListSection');
    await tap(tester, 'Time');
    await tap(tester, '10 AM');
    await tap(tester, 'Cancel');
    expect(label('9 AM'), findsOneWidget);
    await tap(tester, 'Time');
    await tap(tester, '10 AM');
    await tap(tester, 'Save');
    expect(label('10 AM'), findsOneWidget);
    await tap(tester, 'iOS 18');
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    await tap(tester, 'Time');
    expect(label('Alert time'), findsNothing);
    expect(label('10 AM'), findsOneWidget);
  });

  testWidgets('iOS edits the list name and clears only the place filter', (
    tester,
  ) async {
    await show(tester, 'iosFields');
    await tester.tap(find.byType(Input).first);
    await tester.pumpAndSettle();
    tester.testTextInput.enterText('Holiday');
    await tester.pump();
    expect(label('Holiday'), findsWidgets);
    await tester.tap(
      find.byWidgetPredicate(
        (w) => w is Input && w.inputConfiguration?.inputAction == .search,
      ),
    );
    await tester.pumpAndSettle();
    tester.testTextInput.enterText('TEA');
    await tester.pumpAndSettle();
    expect(label('Tea garden'), findsOneWidget);
    expect(label('River walk'), findsNothing);
    await tester.tap(
      find.byWidgetPredicate(
        (w) => w is Div && w.semantics?.properties.label == 'Clear search',
      ),
    );
    await tester.pumpAndSettle();
    expect(label('Holiday'), findsWidgets);
    expect(label('River walk'), findsOneWidget);
  });

  testWidgets('iOS tabs survive a preset switch and a trip to details', (
    tester,
  ) async {
    await show(tester, 'iosNavigation');
    await tap(tester, 'Favorites');
    expect(label('Osaka'), findsOneWidget);
    await tap(tester, 'iOS 18');
    await tap(tester, 'Open');
    expect(label('A day in Osaka'), findsOneWidget);
    await tester.tap(
      find.byWidgetPredicate((w) => w is Button && w.semanticLabel == 'Back'),
    );
    await tester.pumpAndSettle();
    await tap(tester, 'iOS 26');
    expect(label('Saved'), findsOneWidget);
    expect(label('Osaka'), findsOneWidget);
  });

  testWidgets('iOS list actions handle cancel, remove and restore', (
    tester,
  ) async {
    await show(tester, 'iosActionSheet');
    await tap(tester, 'List actions');
    await tap(tester, 'Pin list');
    expect(label('Pinned'), findsOneWidget);
    await tap(tester, 'List actions');
    await tap(tester, 'Cancel');
    expect(label('Pinned'), findsOneWidget);
    await tap(tester, 'List actions');
    await tap(tester, 'Remove list');
    expect(label('In Trash'), findsOneWidget);
    await tap(tester, 'Restore');
    expect(label('Pinned'), findsOneWidget);
  });

  testWidgets('iOS settings keep volume and mute state across presets', (
    tester,
  ) async {
    await show(tester, 'iosControls');
    final slider = find.byType(Slider<double>);
    final toggle = find.byType(Switch);
    final slide = await tester.startGesture(tester.getCenter(label('Bell')));
    await slide.moveTo(tester.getCenter(label('Echo')));
    await tester.pumpAndSettle();
    expect(tester.widget<Div>(label('Bell')).selected, isTrue);
    await slide.up();
    await tester.pumpAndSettle();
    expect(tester.widget<Div>(label('Echo')).selected, isTrue);
    expect(label('60%'), findsOneWidget);
    // On a narrow screen the thumb at 60% overlaps the midpoint.
    await tester.tapAt(tester.getRect(slider).centerRight.translate(-4, 0));
    await tester.pumpAndSettle();
    expect(label('100%'), findsOneWidget);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    await tap(tester, 'iOS 18');
    expect(tester.getSize(toggle), const Size(51, 44));
    expect(tester.widget<Slider<double>>(slider).disabled, isTrue);
    await tap(tester, 'iOS 26');
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(tester.widget<Slider<double>>(slider).disabled, isFalse);
    expect(tester.widget<Div>(label('Echo')).selected, isTrue);
    expect(label('100%'), findsOneWidget);
  });

  testWidgets('iOS activity indicator starts and pauses in place', (
    tester,
  ) async {
    await show(tester, 'iosActivity');
    final indicator = find.byType(IosActivityIndicator);
    final size = tester.getSize(indicator);
    await tester.tap(label('Start'));
    await tester.pump();
    await tester.pump(const .new(milliseconds: 200));
    expect(tester.widget<IosActivityIndicator>(indicator).animating, isTrue);
    await tap(tester, 'Pause');
    expect(tester.widget<IosActivityIndicator>(indicator).animating, isFalse);
    expect(tester.getSize(indicator), size);
  });

  testWidgets('Switch iOS versions without losing the cart', (tester) async {
    await show(tester, 'iosButtons');
    final navigator = tester.state(find.byType(Navigator));
    final reset = label('Reset');
    expect(label('iOS 18'), findsOneWidget);
    expect(tester.widget<Div>(reset).disabled, isTrue);
    await tap(tester, 'Add item');
    await tap(tester, 'Add item');
    expect(tester.widget<Div>(reset).disabled, isFalse);

    for (final version in const <IosVersion>[.ios26, .ios18]) {
      await tap(tester, 'Switch');
      expect(tester.state(find.byType(Navigator)), same(navigator));
      expect(IosComponents.of(navigator.context).version, version);
      expect(label(version == .ios26 ? 'iOS 26' : 'iOS 18'), findsOneWidget);
      expect(label('Items: 2'), findsOneWidget);
    }

    await tap(tester, 'Reset');
    expect(label('Items: 0'), findsOneWidget);
    expect(tester.widget<Div>(reset).disabled, isTrue);
  });

  testWidgets(
    'Share a button token and remove it without changing the accent',
    (tester) async {
      await show(tester, 'm2Theme');
      final buttons = find.byWidgetPredicate(
        (w) => w is Div && w.semantics?.properties.button == true,
      );
      final basic = find.descendant(
        of: find.byType(Button).first,
        matching: buttons,
      );
      final brand = find.byType(Button).last;
      final flat = find.descendant(of: brand, matching: buttons);
      Color? background(Finder button) => tester
          .renderObject<RenderDiv>(button)
          .committedResolvedStyle
          .box
          .bgColor;
      final group = find.byType(ButtonGroup<int>);
      await tap(tester, 'Two');
      for (final (name, height) in [('Lake', 36), ('Clay', 44), ('Plum', 52)]) {
        await tap(tester, name);
        expect(tester.getSize(basic).height, height);
        expect(tester.getSize(brand).height, height);
        expect(tester.getSize(group).height, height);
        expect(background(basic), isNotNull);
        expect(background(flat), background(basic));
      }
      final accent = Div.of(tester.element(brand)).primary;
      await tap(tester, 'Button');
      expect(tester.getSize(basic).height, 36);
      expect(tester.getSize(brand).height, 36);
      expect(tester.getSize(group).height, 36);
      expect(background(basic), const Color(0xffeeeeee));
      expect(background(flat), const Color(0xffeeeeee));
      expect(Div.of(tester.element(brand)).primary, accent);
      await tap(tester, 'Flat');
      expect(tester.getSize(basic).height, 52);
      expect(tester.getSize(brand).height, 52);
      expect(tester.getSize(group).height, 52);
      expect(tester.widget<Div>(label('Two')).selected, isTrue);
    },
  );

  testWidgets('Open a popup, dismiss it, and guard manual opening', (
    tester,
  ) async {
    await show(tester, 'popupAnchor');
    await tap(tester, 'Departure');
    expect(label('Sat 09:30 - Close'), findsOneWidget);
    await tester.tapAt(
      tester.getTopLeft(find.byType(WidgetsApp)) + const Offset(8, 8),
    );
    await tester.pumpAndSettle();
    expect(label('Sat 09:30 - Close'), findsNothing);
    await show(tester, 'popupManual');
    await tap(tester, 'Details');
    expect(label('Select a ticket first'), findsOneWidget);
    await tap(tester, 'Select ticket');
    await tap(tester, 'Details');
    await tap(tester, 'Coach 2 - Close');
    expect(label('Details'), findsOneWidget);
  });

  testWidgets('Select mounted paragraphs and clear the selection', (
    tester,
  ) async {
    await show(tester, 'selectionDocument');
    await tap(tester, 'All');
    expect(label('No selection'), findsNothing);
    await tap(tester, 'Clear');
    expect(label('No selection'), findsOneWidget);
  });

  testWidgets('Prepend a note and jump back to the new first row', (
    tester,
  ) async {
    await show(tester, 'scrollChanges');
    final top = tester.getTopLeft(label('Note 60'));
    await tester.drag(find.byType(Scroll), const .new(0, -124));
    await tester.pumpAndSettle();
    final before = tester.getTopLeft(label('Note 56').hitTestable());
    await tap(tester, 'Insert');
    expect(label('61 notes'), findsOneWidget);
    expect(tester.getTopLeft(label('Note 56')), before);
    await tap(tester, 'Top');
    expect(tester.getTopLeft(label('Note 61')), top);
    await tap(tester, 'Drop');
    expect(label('60 notes'), findsOneWidget);
  });

  testWidgets('English calendar headers follow the selected month', (
    tester,
  ) async {
    await show(tester, 'winRange');
    expect(label('Mon'), findsOneWidget);
    expect(label('Apr 2027'), findsOneWidget);
    await tap(tester, 'Apr 2027');
    expect(label('May'), findsOneWidget);
    await tap(tester, 'May');
    expect(label('May 2027'), findsOneWidget);
  });

  testWidgets('Switch a task dialog from expanded details to a decision', (
    tester,
  ) async {
    await show(tester, 'winTask');
    await tap(tester, 'Copy file');
    await tap(tester, 'Details');
    expect(label('From: USB'), findsWidgets);
    await tap(tester, 'Less');
    await tap(tester, 'Skip');
    expect(label('Skip'), findsOneWidget);
  });

  testWidgets(
    'Limit digits before filtering and keep the unit out of the text',
    (tester) async {
      await show(tester, 'editFields');
      final field = tester.state<EditableState>(find.byType(Editable).at(1));
      field.selectAll();
      field.insertText('1234');
      expect(field.text, '123');
      field.selectAll();
      field.insertText('a1234');
      expect(field.text, '12');
      field.replaceRange(0, field.text.length, 'a1234');
      expect(field.text, 'a1234');
    },
  );

  testWidgets('Edit a draft, undo and switch to read only', (tester) async {
    await show(tester, 'editDraft');
    final editor = tester.state<EditableState>(find.byType(Editable));
    final original = editor.text;
    await tap(tester, 'All');
    await tap(tester, 'Add');
    expect(editor.text, 'See you Saturday!');
    await tap(tester, 'Undo');
    expect(editor.text, original);
    await tap(tester, 'Read only');
    expect(tester.widget<Editable>(find.byType(Editable)).readOnly, isTrue);
  });

  testWidgets('Selection counts and restoring a local checkpoint', (
    tester,
  ) async {
    await show(tester, 'editCheckpoint');
    final editor = tester.state<EditableState>(find.byType(Editable));
    editor.selectAll();
    await tester.pump();
    expect(label('13 selected'), findsOneWidget);
    editor.insertText('Morning');
    await tester.pump();
    expect(label('Edited'), findsOneWidget);
    await tap(tester, 'Save');
    expect(label('Saved'), findsOneWidget);
    editor.clear();
    await tester.pump();
    await tap(tester, 'Restore');
    expect(editor.text, 'Morning');
    expect(label('Saved'), findsOneWidget);
    expect(editor.undo(), isTrue);
    expect(editor.text, isEmpty);
  });

  testWidgets(
    'Find wraps, replaces only a match and can undo the last change',
    (tester) async {
      await show(tester, 'editFind');
      final editor = tester.state<EditableState>(find.byType(Editable));
      final original = editor.text;
      expect(tester.widget<Div>(label('Replace')).disabled, isTrue);
      await tap(tester, 'Next');
      expect(editor.selection.start, 0);
      expect(editor.selection.textInside(editor.text), 'TODO');
      await tap(tester, 'Next');
      expect(editor.selection.start, original.lastIndexOf('TODO'));
      await tap(tester, 'Next');
      expect(editor.selection.start, 0);
      await tap(tester, 'Replace');
      expect(editor.text, original.replaceFirst('TODO', 'DONE'));
      expect(label('1 left'), findsOneWidget);
      await tap(tester, 'Next');
      await tap(tester, 'Replace');
      expect(label('0 left'), findsOneWidget);
      expect(tester.widget<Div>(label('Next')).disabled, isTrue);
      await tap(tester, 'Undo');
      expect(editor.text, original.replaceFirst('TODO', 'DONE'));
    },
  );

  testWidgets('Sort a numeric distance, not the formatted label', (
    tester,
  ) async {
    await show(tester, 'baseTableBasic');
    double y(String text) => tester.getCenter(label(text)).dy;
    expect(y('12 km'), lessThan(y('3 km')));
    await tap(tester, 'Distance');
    expect(y('3 km'), lessThan(y('12 km')));
    expect(y('Park'), y('3 km'));
  });

  testWidgets('Filter rows without losing selection or summing hidden stock', (
    tester,
  ) async {
    await show(tester, 'baseTableStock');
    final table = tester.widget<Table>(find.byType(Table)).controller;
    await tester.tap(find.byType(Checkbox).first);
    await tester.pumpAndSettle();
    expect(table.selectedRowKeys, {12, 24});
    expect(label('Picked: 2 / 2'), findsOneWidget);
    expect(label(17), findsOneWidget);
    await tap(tester, 'Low');
    expect(label('Picked: 1 / 2'), findsOneWidget);
    expect(label('Pen'), findsNothing);
    expect(label('Total'), findsOneWidget);
    expect(label(3), findsNWidgets(2));
    await tap(tester, 'Over 20');
    expect(label('Picked: 0 / 2'), findsOneWidget);
    expect(label('No matches'), findsOneWidget);
    expect(label('Total'), findsNothing);
    await tap(tester, 'All');
    expect(label('Picked: 2 / 2'), findsOneWidget);
    await tap(tester, 'Clear');
    expect(table.selectedRowKeys, isEmpty);
  });

  testWidgets('Edit a sorted order by ID and reopen the saved note', (
    tester,
  ) async {
    await show(tester, 'baseTableNotes');
    final table = tester.widget<Table>(find.byType(Table)).controller;
    final firstArrow = find
        .descendant(
          of: find.byType(Table),
          matching: find.byWidgetPredicate(
            (w) => w is Div && w.semantics?.properties.expanded != null,
          ),
        )
        .first;
    await tap(tester, 'ID');
    await tester.tap(firstArrow);
    await tester.pumpAndSettle();
    final editor = tester.state<EditableState>(find.byType(Editable));
    expect(editor.text, 'Side door');
    editor.selectAll();
    const note = 'Gate B\nFloor 2';
    editor.insertText(note);
    await tester.pump();
    await tap(tester, 'Save');
    expect(find.byType(Editable), findsNothing);
    expect(table.data.first['note'], 'Ring twice');
    expect(table.data.last['note'], note);
    expect(label(note), findsOneWidget);
    await tester.tap(firstArrow);
    await tester.pumpAndSettle();
    expect(tester.state<EditableState>(find.byType(Editable)).text, note);
  });

  testWidgets(
    'Choice labels toggle and the mixed checkbox restores closed tags',
    (tester) async {
      await show(tester, 'baseChoices');
      final radio = tester.renderObject<RenderDiv>(find.byType(Radio));
      final box = tester.renderObject<RenderDiv>(find.byType(Checkbox));
      final tag = tester.state<TagState>(find.byType(Tag));
      expect(radio.semantics!.properties.toggled, isTrue);
      expect(box.semantics!.properties.checked, isTrue);
      expect(tag.selected, isFalse);
      await tap(tester, 'Express');
      await tap(tester, 'Gift');
      await tap(tester, 'Priority');
      expect(radio.semantics!.properties.toggled, isFalse);
      expect(box.semantics!.properties.checked, isFalse);
      expect(tag.selected, isTrue);

      await show(tester, 'baseTags');
      await tester.tap(find.byKey(const ValueKey(#tagClose)).first);
      await tester.pumpAndSettle();
      final all = tester.renderObject<RenderDiv>(find.byType(Checkbox));
      expect(all.semantics!.properties.mixed, isTrue);
      expect(find.byType(Tag), findsNWidgets(2));
      await tap(tester, 'Select all (2 / 3)');
      expect(find.byType(Tag), findsNWidgets(3));
      expect(all.semantics!.properties.mixed, isFalse);
      expect(all.semantics!.properties.checked, isTrue);
    },
  );

  testWidgets('Raw and styled buttons and switches remain interactive', (
    tester,
  ) async {
    await show(tester, 'baseButton');
    await tester.tap(find.byType(Button));
    await tester.pump();
    expect(label('Press me (1)'), findsOneWidget);
    await show(tester, 'baseButtonStates');
    await tap(tester, 'Remove');
    expect(label('Seats: 0 / 4'), findsOneWidget);
    expect(tester.widget<Button>(find.byType(Button).first).disabled, isTrue);
    await show(tester, 'baseSwitch');
    await tap(tester, 'Off');
    expect(label('On'), findsOneWidget);
    await show(tester, 'baseSwitchTrack');
    await tap(tester, 'Alerts');
    expect(tester.widget<Switch>(find.byType(Switch).last).disabled, isTrue);
  });

  testWidgets('The master switch does not overwrite individual settings', (
    tester,
  ) async {
    await show(tester, 'baseSwitchTrack');
    Switch row(int index) => tester.widget(find.byType(Switch).at(index));
    final sound = row(1).modelValue!;
    final badges = row(2).modelValue!;

    await tap(tester, 'Sound');
    expect(sound.value, isFalse);
    expect(badges.value, isTrue);
    await tap(tester, 'Alerts');
    expect(row(1).disabled, isTrue);
    expect(row(2).disabled, isTrue);
    await tap(tester, 'Badges');
    expect(badges.value, isTrue);

    await tap(tester, 'Alerts');
    expect(row(1).disabled, isFalse);
    expect(row(1).modelValue, same(sound));
    expect(sound.value, isFalse);
    await tap(tester, 'Badges');
    expect(badges.value, isFalse);
  });

  testWidgets('The drag switch only publishes the confirmed value', (
    tester,
  ) async {
    await show(tester, 'baseSwitchDrag');
    final toggle = find.byType(Switch);
    final model = tester.widget<Switch>(toggle).modelValue!;
    await tester.tap(toggle);
    await tester.pump();
    expect(label('...'), findsOneWidget);
    expect(model.value, isFalse);
    await tester.pump(const .new(milliseconds: 700));
    expect(label('...'), findsNothing);
    expect(model.value, isTrue);
  });

  testWidgets('Validate a booking, submit it and reset the receipt', (
    tester,
  ) async {
    await show(tester, 'baseValidation');
    await tap(tester, 'Reserve');
    expect(label('No booking'), findsOneWidget);
    await tester.tap(find.byType(Input));
    await tester.pump();
    tester.testTextInput.enterText('Alex');
    await tester.pump();
    await tap(tester, 'Reserve');
    expect(label('Alex / 1'), findsOneWidget);
    await tap(tester, 'Reset');
    expect(label('No booking'), findsOneWidget);
  });

  testWidgets('Change a preview page and restore the transform', (
    tester,
  ) async {
    await show(tester, 'baseCanvas');
    final controller = tester.widget<Preview>(find.byType(Preview)).controller!;
    await tap(tester, 'Zoom');
    expect(controller.scale, closeTo(1.5, .01));
    await tap(tester, 'Reset');
    await tap(tester, 'Next');
    expect(controller.index, 1);
    expect(controller.scale, 1);
  });

  testWidgets('Keep the canvas controller until its example unmounts', (
    tester,
  ) async {
    await show(tester, 'baseCanvas');
    final controller = tester.widget<Preview>(find.byType(Preview)).controller!;
    await tap(tester, 'Zoom');
    tester.element(find.byType(BaseCanvasExample)).markNeedsBuild();
    await tester.pump();
    expect(
      tester.widget<Preview>(find.byType(Preview)).controller,
      same(controller),
    );
    expect(controller.scale, closeTo(1.5, .01));
    await show(tester, 'baseButton');
    expect(() => controller.addListener(() {}), throwsFlutterError);
  });

  testWidgets('Update the character count without replacing the editor', (
    tester,
  ) async {
    await show(tester, 'baseTextarea');
    final editor = tester.state<InputState>(find.byType(Input));
    expect(label('11 / 80'), findsOneWidget);
    await tap(tester, 'Clear');
    expect(label('0 / 80'), findsOneWidget);
    expect(tester.state(find.byType(Input)), same(editor));
    expect(editor.text, isEmpty);
  });

  testWidgets('Publish a fresh selection for individual and grouped checks', (
    tester,
  ) async {
    await show(tester, 'm2Checks');
    final checks = find.descendant(
      of: find.byType(Checkbox<String>),
      matching: find.byWidgetPredicate(
        (w) => w is Div && w.semantics?.properties.checked != null,
      ),
    );
    bool? checked(int index) {
      final props = tester.widget<Div>(checks.at(index)).semantics!.properties;
      return props.mixed == true ? null : props.checked;
    }

    expect(checked(0), isNull);
    await tester.tap(checks.at(2));
    await tester.pumpAndSettle();
    expect(checked(2), isTrue);
    await tester.tap(checks.at(3));
    await tester.pumpAndSettle();
    expect(checked(0), isTrue);
    await tester.tap(checks.first);
    await tester.pumpAndSettle();
    for (var i = 0; i < 4; i++) {
      expect(checked(i), isFalse);
    }
  });

  testWidgets('Linked tabs follow a swipe inside the narrow web preview', (
    tester,
  ) async {
    await show(tester, 'm3TabPages');
    final body = find.byType(PageView);
    final pages = tester.widget<PageView>(body).controller!;
    expect(pages.page, 2);
    await tester.drag(body, const .new(-164, 0), kind: .mouse);
    await tester.pumpAndSettle();
    expect(pages.page, 2);
    await tester.drag(body, const .new(-164, 0));
    await tester.pumpAndSettle();
    expect(label('4 / Coffee shop'), findsOneWidget);
    expect(tester.widget<Div>(label('Coffee shop')).selected, isTrue);
    pages.jumpToPage(8);
    await tester.pumpAndSettle();
    expect(label('After dark').hitTestable(), findsOneWidget);
    expect(label('9 / After dark'), findsOneWidget);
  });

  testWidgets('Ripple preview follows the visible button bounds', (
    tester,
  ) async {
    await show(tester, 'm2Ripple');
    final waves = find.byWidgetPredicate(
      (w) => w is Div && w.style?.animation?.isNotEmpty == true,
    );
    for (final (label, height) in [('Normal', 36.0), ('Tall', 72.0)]) {
      final target = find.byWidgetPredicate(
        (w) => w is Button && w.child == label,
      );
      expect(tester.getSize(target).height, height);
      final bounds = tester.getRect(target);
      final press = await tester.startGesture(
        bounds.bottomCenter - const Offset(0, 2),
      );
      await tester.pump();
      expect(waves, findsWidgets);
      await press.up();
      await tester.pumpAndSettle();
    }
    expect(label('Taps: 1'), findsNWidgets(2));
  });

  testWidgets('Leaving a pending save does not update an unmounted preview', (
    tester,
  ) async {
    await show(tester, 'm2Save');
    await tester.tap(find.byType(Button).first);
    await tester.pump();
    await show(tester, 'baseButton');
    await tester.pump(const .new(seconds: 1));
    expect(tester.takeException(), isNull);
    await show(tester, 'm2Save');
    expect(label('Version 0'), findsWidgets);
  });

  testWidgets('Brand examples update their own state', (tester) async {
    await show(tester, 'm2Save');
    await tester.tap(find.byType(Button).first);
    await tester.pump();
    expect(tester.widget<Button>(find.byType(Button).first).loading, isTrue);
    await tester.pump(const .new(seconds: 1));
    await tester.pumpAndSettle();
    expect(label('Version 1'), findsWidgets);
    await show(tester, 'winActions');
    await tester.tap(find.byType(WinToggleButton));
    await tester.pumpAndSettle();
    expect(
      tester.widget<WinToggleButton>(find.byType(WinToggleButton)).value,
      isTrue,
    );
  });
}
