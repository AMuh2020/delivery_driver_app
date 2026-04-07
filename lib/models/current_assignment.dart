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
    // Normalize string: uppercase and remove underscores
    final normalized = phaseString.toUpperCase().replaceAll('_', '');
    switch (normalized) {
      case 'ASSIGNED':
        return AssignmentPhase.assigned;
      case 'ENROUTEPICKUP':
        return AssignmentPhase.enRoutePickup;
      case 'READYFORPICKUP':
        return AssignmentPhase.readyForPickup;
      case 'ENROUTEDELIVERY':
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
    print("CurrentAssignment.fromJson: $json");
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
    // Convert to standard snake_case for consistency with API expectations
    String phaseStr;
    switch (phase) {
      case AssignmentPhase.assigned: phaseStr = 'ASSIGNED'; break;
      case AssignmentPhase.enRoutePickup: phaseStr = 'EN_ROUTE_PICKUP'; break;
      case AssignmentPhase.readyForPickup: phaseStr = 'READY_FOR_PICKUP'; break;
      case AssignmentPhase.enRouteDelivery: phaseStr = 'EN_ROUTE_DELIVERY'; break;
      case AssignmentPhase.delivered: phaseStr = 'DELIVERED'; break;
    }

    return {
      'orderId': orderId,
      'phase': phaseStr,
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