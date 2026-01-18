import 'package:finalproject/features/parent/pages/parent_rewards_page.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'core/firebase/firebase_init.dart';
import 'providers/session_provider.dart';
import 'features/auth/pages/auth_gate.dart';
import 'features/auth/pages/choose_child_page.dart';
import 'features/auth/pages/child_pin_page.dart';
import 'features/child/pages/child_dashboard_page.dart';
import 'features/parent/pages/parent_dashboard_page.dart';
import 'features/child/pages/child_achievements_list_page.dart';
import 'features/child/pages/child_tasks_page.dart';
import 'features/child/pages/child_rewards_page.dart';
import 'features/child/pages/child_completed_tasks_page.dart';
import 'features/parent/pages/parent_shell.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await FirebaseInit.init();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => SessionProvider()..load()),
      ],
      child: const MyApp(),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(

      debugShowCheckedModeBanner: false,
      initialRoute: '/',


      routes: {
        '/': (context) => const AuthGate(),


        '/choose_child': (context) => const ChooseChildPage(),
        '/child_pin': (context) => const ChildPinPage(),


        '/child_dashboard': (context) => const ChildDashboardPage(),
        '/parent': (context) => const ParentShell(),


        '/child': (context) => const ChildDashboardPage(),


         '/child_tasks': (context) => const ChildTasksPage(),
        '/child_rewards': (context) => const ChildRewardsPage(),
        '/child_completed_tasks': (context) => const ChildCompletedTasksPage(),

        '/parent_rewards': (context) => const ParentRewardsPage(),
      },


      onGenerateRoute: (settings) {
        if (settings.name == '/child_achievements') {
          final args =
              (settings.arguments as Map?)?.cast<String, dynamic>() ?? {};
          final familyId = (args['familyId'] ?? '').toString();
          final childId = (args['childId'] ?? '').toString();

          return MaterialPageRoute(
            builder: (_) => ChildAchievementsListPage(
              familyId: familyId,
              childId: childId,
            ),
          );
        }

        return null;
      },


      onUnknownRoute: (settings) {

        return MaterialPageRoute(
          builder: (_) => Scaffold(
            body: Center(
              child: Text(
                'Route not found: ${settings.name}',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ),
        );
      },
    );
  }
}
