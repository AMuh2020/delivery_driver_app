import 'package:delivery_driver_app/pages/home_page.dart';
import 'package:delivery_driver_app/pages/delivery_history_page.dart';
import 'package:delivery_driver_app/pages/settings_page.dart';
import 'package:delivery_driver_app/services/ws_service.dart';
import 'package:flutter/material.dart';

class MainPage extends StatefulWidget {
  const MainPage({super.key});

  @override
  State<MainPage> createState() => _MainPageState();
}

class _MainPageState extends State<MainPage> with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final TabController _controller;
  final _wsService = WsService(); // Manage WebSocket at this level

  @override
  void initState(){
    super.initState();
    _controller = TabController(length: 3, vsync: this);
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    // Only disconnect WebSocket when the entire app is closing
    _wsService.forceDisconnect();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    
    switch (state) {
      case AppLifecycleState.resumed:
        // App is back in foreground - try to reconnect if needed
        print('App resumed - checking WebSocket connection');
        _wsService.onAppForeground();
        break;
      case AppLifecycleState.paused:
        // App is in background - WebSocket should stay connected for location updates
        print('App paused - WebSocket maintaining connection for background location');
        _wsService.onAppBackground();
        break;
      case AppLifecycleState.detached:
        // App is being terminated - disconnect WebSocket
        print('App detached - disconnecting WebSocket');
        _wsService.forceDisconnect();
        break;
      default:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('GbeWa Driver'),
        backgroundColor: Theme.of(context).primaryColor,
        foregroundColor: Colors.white,
      ),
      bottomNavigationBar: TabBar(
        controller: _controller,
        tabs: const [
          Tab(icon: Icon(Icons.home), text: 'Home'),
          Tab(icon: Icon(Icons.history), text: 'History'),
          Tab(icon: Icon(Icons.settings), text: 'Settings'),
        ],
      ),
      body: TabBarView(
        controller: _controller,
        children: [
          HomePage(wsService: _wsService), // Pass WebSocket service to MainPage (the delivery page)
          const DeliveryHistoryPage(),
          const SettingsPage(),
        ],
      ),
    );
  }
}