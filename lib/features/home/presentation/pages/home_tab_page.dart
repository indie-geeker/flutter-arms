import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:flutter_arms/i18n/strings.g.dart';

/// 首页 Tab 页。
@RoutePage()
class HomeTabPage extends StatelessWidget {
  /// 构造函数。
  const HomeTabPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(child: Text(context.t.home.home)),
    );
  }
}
