import 'package:flutter_test/flutter_test.dart';

import 'ownership.dart' as ownership;
import 'ownership_lifecycle.dart' as ownership_lifecycle;
import 'prevent_default_contract.dart' as prevent_default_contract;
import 'propagation_contract.dart' as propagation_contract;
import 'stop_propagation.dart' as stop_propagation;

void main() {
  group('ownership', ownership.main);
  group('ownership_lifecycle', ownership_lifecycle.main);
  group('prevent_default_contract', prevent_default_contract.main);
  group('propagation_contract', propagation_contract.main);
  group('stop_propagation', stop_propagation.main);
}
