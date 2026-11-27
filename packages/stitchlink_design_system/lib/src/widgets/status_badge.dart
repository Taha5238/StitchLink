import 'package:flutter/material.dart';

import '../format.dart';
import '../tokens.dart';

/// Pill whose colour follows the meaning of an API status value.
class SlStatusBadge extends StatelessWidget {
  const SlStatusBadge(this.status, {super.key, this.label});

  final Object? status;
  final String? label;

  static const _good = {
    'active', 'approved', 'completed', 'delivered', 'paid', 'verified', 'resolved', 'sent', 'succeeded', //
    'success', 'available', 'accepted', 'operational', 'online', 'processed', 'perfect', 'low',
  };
  static const _waiting = {
    'pending', 'submitted', 'in_progress', 'in_production', 'assigned', 'offered', 'processing', 'medium', //
    'awaiting_acceptance', 'quality_check', 'escalated', 'in_resolution', 'limited', 'scheduled', 'requested',
    'en_route_to_origin', 'en_route_to_destination', 'partially_refunded', 'draft', 'running', 'approaching',
  };
  static const _bad = {
    'rejected', 'suspended', 'cancelled', 'failed', 'deactivated', 'inactive', 'high', 'delayed', 'down', //
    'overloaded', 'deleted', 'expired', 'closed', 'unpaid', 'at_risk', 'escalation',
  };

  static Color colorFor(Object? status) {
    final key = '$status'.toLowerCase();
    if (_good.contains(key)) return SlColors.success;
    if (_waiting.contains(key)) return const Color(0xFFB45309); // amber text readable on its tint
    if (_bad.contains(key)) return SlColors.error;
    return SlColors.info;
  }

  @override
  Widget build(BuildContext context) {
    final color = colorFor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: SlSpace.sm - 2, vertical: 3),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(99)),
      child: Text(
        label ?? SlFormat.title(status),
        style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600),
      ),
    );
  }
}
