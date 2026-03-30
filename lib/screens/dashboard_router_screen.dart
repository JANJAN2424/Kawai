import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:kamai/screens/admin_dashboard_screen.dart';
import 'package:kamai/screens/home_screen.dart';
import 'package:kamai/services/app_access_service.dart';
import 'package:kamai/theme/kawai_theme.dart';

class DashboardRouterScreen extends StatefulWidget {
  const DashboardRouterScreen({super.key, this.user});

  final User? user;

  @override
  State<DashboardRouterScreen> createState() => _DashboardRouterScreenState();
}

class _DashboardRouterScreenState extends State<DashboardRouterScreen> {
  late Future<AppAccessProfile> _accessFuture;

  @override
  void initState() {
    super.initState();
    _accessFuture = AppAccessService.ensureCurrentUserAccess(user: widget.user);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<AppAccessProfile>(
      future: _accessFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(
            backgroundColor: KawAIColors.deepTeal,
            body: Center(child: CircularProgressIndicator(color: Colors.white)),
          );
        }

        final access = snapshot.data;
        if (access?.isAdmin == true) {
          return const AdminDashboardScreen();
        }
        return const HomeScreen();
      },
    );
  }
}
