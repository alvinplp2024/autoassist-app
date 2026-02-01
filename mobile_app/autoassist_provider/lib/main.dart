import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:socket_io_client/socket_io_client.dart' as IO;

import 'screens/splash_screen.dart';
import 'screens/provider/provider_home_screen.dart';
import 'services/storage_service.dart';
import 'constants/colors.dart';

late IO.Socket socket;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await dotenv.load(fileName: ".env");

  // Initialize socket connection
  initSocket();

  // Set status bar style
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
    ),
  );

  runApp(const AutoAssistProviderApp());
}

void initSocket() {
  final baseUrl =
      dotenv.env['API_BASE_URL']?.replaceFirst('/api', '') ??
      'http://localhost:5000';

  socket = IO.io(baseUrl, <String, dynamic>{
    'transports': ['websocket'],
    'autoConnect': true,
  });

  socket.onConnect((_) => print('✅ Socket connected'));
  socket.onDisconnect((_) => print('❌ Socket disconnected'));

  socket.on('new_request', (data) {
    print('🔔 New service request received: $data');
    // TODO: Show in-app alert or push notification
  });
}

class AutoAssistProviderApp extends StatelessWidget {
  const AutoAssistProviderApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'AutoAssist Provider',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        primaryColor: AppColors.primary,
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppColors.primary,
          primary: AppColors.primary,
        ),
        scaffoldBackgroundColor: AppColors.background,
        appBarTheme: const AppBarTheme(
          backgroundColor: AppColors.primary,
          elevation: 0,
          centerTitle: true,
        ),
        useMaterial3: true,
      ),
      home: FutureBuilder<bool>(
        future: StorageService.isLoggedIn(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const SplashScreen();
          }
          return snapshot.data!
              ? const ProviderHomeScreen()
              : const SplashScreen();
        },
      ),
    );
  }
}
