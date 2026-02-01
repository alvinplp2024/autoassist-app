import 'package:flutter/material.dart';
import 'screens/admin_login_screen.dart';

void main() async {
  runApp(const AutoAssistAdminApp());
}

class AutoAssistAdminApp extends StatelessWidget {
  const AutoAssistAdminApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'AutoAssist Admin',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(primarySwatch: Colors.blue),
      home: const AdminLoginScreen(),
    );
  }
}
