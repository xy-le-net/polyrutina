// Field state and operations exposed to other feature layers.

import 'package:polyrutina/features/fields/domain/field_node.dart';

abstract interface class FieldAccess {
  Map<int, field> get nodes;
  int? get rootId;
}
