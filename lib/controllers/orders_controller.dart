import 'package:flutter/material.dart';
import 'package:delivery_driver_app/services/order_api_service.dart';
import 'package:delivery_driver_app/models/order.dart';

class OrdersController extends ChangeNotifier {
  final OrderApiService _orderApiService = OrderApiService();
  
  List<HistoryOrder> _orderHistory = [];
  bool _isLoading = false;
  String? _error;

  List<HistoryOrder> get orderHistory => _orderHistory;
  bool get isLoading => _isLoading;
  String? get error => _error;

  OrdersController() {
    fetchOrders();
  }

  Future<void> fetchOrders() async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      _orderHistory = await _orderApiService.getOrderHistory();
    } catch (e) {
      _error = 'Failed to load order history: $e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }
}
