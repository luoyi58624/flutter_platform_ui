import 'package:flutter_test/flutter_test.dart';

import 'callback.dart' as callback;
import 'callback_order_contract.dart' as callback_order_contract;
import 'dispatch_reentrancy.dart' as dispatch_reentrancy;
import 'lifecycle_contract.dart' as lifecycle_contract;
import 'metadata.dart' as metadata;
import 'public_contract.dart' as public_contract;

void main() {
  group('callback', callback.main);
  group('callback_order_contract', callback_order_contract.main);
  group('dispatch_reentrancy', dispatch_reentrancy.main);
  group('lifecycle_contract', lifecycle_contract.main);
  group('metadata', metadata.main);
  group('public_contract', public_contract.main);
}
