import 'package:flutter/widgets.dart';

/// 웹이 아닌 곳에는 iframe이 없다 — child 그대로.
class WebPointerShield extends StatelessWidget {
  final Widget child;
  const WebPointerShield({super.key, required this.child});

  @override
  Widget build(BuildContext context) => child;
}
