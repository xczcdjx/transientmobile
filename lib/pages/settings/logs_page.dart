import 'package:flutter/material.dart';
import 'package:talker_flutter/talker_flutter.dart';

import '../../utils/app_log.dart';

class LogsPage extends StatelessWidget {
  const LogsPage({super.key});

  @override
  Widget build(BuildContext context) => TalkerScreen(
        talker: AppLog.talker,
        appBarTitle: '运行日志（本次启动）',
        appBarLeading: const BackButton(),
        theme: TalkerScreenTheme.fromTheme(Theme.of(context)),
        isLogsExpanded: false,
      );
}
