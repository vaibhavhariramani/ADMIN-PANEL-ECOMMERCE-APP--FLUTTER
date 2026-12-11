/// A camera reports the same barcode many times a second. It counts again only
/// after being out of view for [gap].
class ScanGate {
  ScanGate({this.gap = const Duration(milliseconds: 1500)});
  final Duration gap;
  String? _code;
  DateTime? _seen;

  bool accept(String code, DateTime now) {
    final held = code == _code && now.difference(_seen!) < gap;
    _code = code;
    _seen = now;
    return code.isNotEmpty && !held;
  }
}
