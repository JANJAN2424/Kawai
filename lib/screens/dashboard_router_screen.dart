import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:kamai/screens/admin_dashboard_screen.dart';
import 'package:kamai/screens/home_screen.dart';
import 'package:kamai/services/app_access_service.dart';

class DashboardRouterScreen extends StatefulWidget {
  const DashboardRouterScreen({super.key, this.user});

  final User? user;

  @override
  State<DashboardRouterScreen> createState() => _DashboardRouterScreenState();
}

class _DashboardRouterScreenState extends State<DashboardRouterScreen> {
  late final AppAccessProfile _accessProfile;

  @override
  void initState() {
    super.initState();
    _accessProfile = AppAccessService.localAccessProfile(user: widget.user);
    unawaited(AppAccessService.ensureCurrentUserAccess(user: widget.user));
  }

  @override
  Widget build(BuildContext context) {
    if (_accessProfile.isAdmin) {
      return const AdminDashboardScreen();
    }
    return const HomeScreen();
  }
}
