import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nexus/firebase_options.dart';
import 'package:nexus/providers/app_providers.dart';
import 'package:nexus/screens/main_shell.dart';
import 'package:nexus/utils/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  var firebaseConfigured = false;
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    ).timeout(const Duration(seconds: 8));
    FirebaseFirestore.instance.settings = const Settings(
      persistenceEnabled: true,
    );
    firebaseConfigured = true;
  } on FirebaseException catch (error) {
    debugPrint('Firebase is not configured yet: ${error.message}');
  } catch (error) {
    debugPrint('Firebase initialization failed: $error');
  }
  runApp(
    ProviderScope(
      overrides: [firebaseReadyProvider.overrideWithValue(firebaseConfigured)],
      child: const NexusApp(),
    ),
  );
}

class NexusApp extends StatelessWidget {
  const NexusApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Nexus',
    debugShowCheckedModeBanner: false,
    theme: buildNexusTheme(),
    home: const MainShell(),
  );
}
