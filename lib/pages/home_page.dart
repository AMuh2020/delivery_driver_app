import 'package:flutter/material.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with SingleTickerProviderStateMixin {
  late final TabController _controller;

  @override
  void initState(){
    super.initState();
    _controller = TabController(length: 3, vsync: this);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Delivery Driver App'),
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
          Center(child: Text('Home Tab')),
          Center(child: Text('History Tab')),
          Center(child: Text('Settings Tab')),
        ],
      ),
    );
  }
}