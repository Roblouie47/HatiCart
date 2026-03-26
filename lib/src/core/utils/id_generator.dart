import 'package:uuid/uuid.dart';

class IdGenerator {
  const IdGenerator() : _uuid = const Uuid();

  final Uuid _uuid;

  String next() => _uuid.v4();
}
