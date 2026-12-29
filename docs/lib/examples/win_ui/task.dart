import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:win_ui/win_ui.dart';

/// Read the chosen action and checkbox in one result.
class const WinTaskExample({super.key}) extends StatefulWidget {
  @override
  State<WinTaskExample> createState() => _WinTaskState();
}

class _WinTaskState extends State<WinTaskExample> {
  String result = 'No action';
  bool remember = false;

  Future<void> resolve() async {
    final choice = await WinTaskDialog<String>(
      title: 'Copy',
      message: 'Plan.txt already exists.',
      links: const [
        .new('Replace', 'Replace file', note: 'Use the new version'),
        .new('Keep', 'Keep both', note: 'Create Plan (2).txt'),
      ],
      buttons: const [.new('Skip', 'Skip')],
      verification: 'Remember',
      initiallyChecked: remember,
      details: const Text('From: USB'),
      expandLabel: 'Details',
      collapseLabel: 'Less',
    ).show(context);
    if (choice == null || !mounted) return;
    setState(() {
      remember = choice.checked;
      result = choice.value;
    });
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: .min,
    spacing: 12,
    children: [
      WinButton(primary: true, onTap: (_) => resolve(), child: 'Copy file'),
      Text(remember ? '$result (saved)' : result),
    ],
  );
}
