import 'package:delivery_driver_app/models/customer_details.dart';
import 'package:delivery_driver_app/models/restaurant_details.dart';
import 'package:delivery_driver_app/models/order_assignment_request.dart';

/// Driver assignment phases (sub-states of ON_ASSIGNMENT)
enum AssignmentPhase {
  assigned,         // Order assigned but driver hasn't started pickup
  enRoutePickup,    // Driver is going to restaurant
  readyForPickup,   // Restaurant marked order as ready
  enRouteDelivery,  // Driver picked up order and going to customer
  delivered,        // Order has been delivered
}
/// Assignment data structure for current order information
class CurrentAssignment {
  final String orderId;
  final AssignmentPhase phase;
  final String deliveryFee;
  final String pickupTimeEstimate;
  final String deliveryTimeEstimate;
  final CustomerDetails customerDetails;
  final RestaurantDetails restaurantDetails;

  CurrentAssignment({
    required this.orderId,
    required this.phase,
    required this.deliveryFee,
    required this.pickupTimeEstimate,
    required this.deliveryTimeEstimate,
    required this.customerDetails,
    required this.restaurantDetails,
  });

  factory CurrentAssignment.fromJson(Map<String, dynamic> json) {
    print('CurrentAssignment.fromJson: $json');
    return CurrentAssignment(
      orderId: json['orderId'] ?? '',
      phase: _parsePhase(json['phase'] ?? 'assigned'),
      deliveryFee: json['deliveryFee'] ?? '0.00',
      pickupTimeEstimate: json['pickupTimeEstimate'] ?? '',
      deliveryTimeEstimate: json['deliveryTimeEstimate'] ?? '',
      customerDetails: CustomerDetails.fromJson(json['customerDetails'] ?? {}),
      restaurantDetails: RestaurantDetails.fromJson(json['restaurantDetails'] ?? {}),
    );
  }

  /// Create CurrentAssignment from OrderAssignmentRequest
  factory CurrentAssignment.fromRequest(OrderAssignmentRequest request, {AssignmentPhase phase = AssignmentPhase.assigned}) {
    return CurrentAssignment(
      orderId: request.orderId,
      phase: phase,
      deliveryFee: request.deliveryFee,
      pickupTimeEstimate: request.pickupTimeEstimate,
      deliveryTimeEstimate: request.deliveryTimeEstimate,
      customerDetails: request.customerDetails,
      restaurantDetails: request.restaurantDetails,
    );
  }

  static AssignmentPhase _parsePhase(String phaseString) {
    switch (phaseString.toUpperCase()) {
      case 'ASSIGNED':
        return AssignmentPhase.assigned;
      case 'EN_ROUTE_PICKUP':
        return AssignmentPhase.enRoutePickup;
      case 'READY_FOR_PICKUP':
        return AssignmentPhase.readyForPickup;
      case 'EN_ROUTE_DELIVERY':
        return AssignmentPhase.enRouteDelivery;
      case 'DELIVERED':
        return AssignmentPhase.delivered;
      default:
        return AssignmentPhase.assigned;
    }
  }

  Map<String, dynamic> toJson() {
    return {
      'orderId': orderId,
      'phase': phase.name.toUpperCase(),
      'deliveryFee': deliveryFee,
      'pickupTimeEstimate': pickupTimeEstimate,
      'deliveryTimeEstimate': deliveryTimeEstimate,
      'customerDetails': customerDetails.toJson(),
      'restaurantDetails': restaurantDetails.toJson(),
    };
  }

  /// Create a copy with updated phase
  CurrentAssignment copyWith({AssignmentPhase? phase}) {
    return CurrentAssignment(
      orderId: orderId,
      phase: phase ?? this.phase,
      deliveryFee: deliveryFee,
      pickupTimeEstimate: pickupTimeEstimate,
      deliveryTimeEstimate: deliveryTimeEstimate,
      customerDetails: customerDetails,
      restaurantDetails: restaurantDetails,
    );
  }
}