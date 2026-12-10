import 'package:flutter/material.dart';

import '../core/theme.dart';
import 'discover_page.dart';

/// 独立搜索页：从首页搜索框进入，复用发现页的搜索主体。
class SearchPage extends StatelessWidget {
  const SearchPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: AppColors.page,
      body: SafeArea(child: DiscoverBody(autofocus: true, showBack: true)),
    );
  }
}
