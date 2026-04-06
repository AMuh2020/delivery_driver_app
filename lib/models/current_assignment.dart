import 'package:delivery_driver_app/models/customer_details.dart';
import 'package:delivery_driver_app/models/business_details.dart';

/// Driver assignment phases (sub-states of ON_ASSIGNMENT)
enum AssignmentPhase {
  assigned,         // Order assigned but driver hasn't started pickup
  enRoutePickup,    // Driver is going to business
  readyForPickup,   // Business marked order as ready
  enRouteDelivery,  // Driver picked up order and going to customer
  delivered;        // Order has been delivered

  static AssignmentPhase fromString(String phaseString) {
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
}

/// Assignment data structure for current order information
class CurrentAssignment {
  final String orderId;
  final AssignmentPhase phase;
  final String deliveryFee;
  final String pickupTimeEstimate;
  final String deliveryTimeEstimate;
  final CustomerDetails customerDetails;
  final BusinessDetails businessDetails;

  CurrentAssignment({
    required this.orderId,
    required this.phase,
    required this.deliveryFee,
    required this.pickupTimeEstimate,
    required this.deliveryTimeEstimate,
    required this.customerDetails,
    required this.businessDetails,
  });

  factory CurrentAssignment.fromJson(Map<String, dynamic> json) {
    return CurrentAssignment(
      orderId: json['orderId'] ?? '',
      phase: AssignmentPhase.fromString(json['phase'] ?? 'assigned'),
      deliveryFee: json['deliveryFee'] ?? '0.00',
      pickupTimeEstimate: json['pickupTimeEstimate'] ?? '',
      deliveryTimeEstimate: json['deliveryTimeEstimate'] ?? '',
      customerDetails: CustomerDetails.fromJson(json['customerDetails'] ?? {}),
      businessDetails: BusinessDetails.fromJson(json['businessDetails'] ?? json['restaurantDetails'] ?? {}),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'orderId': orderId,
      'phase': phase.name.toUpperCase(),
      'deliveryFee': deliveryFee,
      'pickupTimeEstimate': pickupTimeEstimate,
      'deliveryTimeEstimate': deliveryTimeEstimate,
      'customerDetails': customerDetails.toJson(),
      'businessDetails': businessDetails.toJson(),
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
      businessDetails: businessDetails,
    );
  }
}