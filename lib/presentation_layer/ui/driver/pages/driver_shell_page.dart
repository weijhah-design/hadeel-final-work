

import 'package:flutter/material.dart';

import '../../driver/widgets/pill_bottom_nav.dart';

import 'driver_home_page.dart';
import 'driver_trips_page.dart';
import 'driver_account_page.dart';

class DriverShellPage extends StatefulWidget {
  const DriverShellPage({
    super.key,
    required this.driverId,
  });

  final String driverId;

  @override
  State<DriverShellPage> createState() => _DriverShellPageState();
}

class _DriverShellPageState extends State<DriverShellPage> {
  int _index = 2;

  late final List<Widget> _pages;

  @override
  void initState() {
    super.initState();

    _pages = [
      const DriverAccountPage(),
      DriverTripsPage(driverId: widget.driverId),
      const DriverHomePage(),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: _pages,
      ),
      bottomNavigationBar: PillBottomNav(
        currentIndex: _index,
        onTap: (i) => setState(() => _index = i),
      ),
    );
  }
}