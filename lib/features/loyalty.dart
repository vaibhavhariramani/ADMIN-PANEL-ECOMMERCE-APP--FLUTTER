import 'package:flutter/material.dart';

import '../core/functions.dart';
import '../core/widgets.dart';
import '../data/club_card.dart';
import '../data/repo.dart';

/// Adds one point per rupee of [total] to [cardId] for sale [orderId] and
/// returns the points added, or 0. The sale id makes a retry safe: the server
/// never awards the same sale twice. A failure offers a retry, because the
/// sale is already saved and the customer would otherwise lose the points.
Future<int> awardPoints(
  BuildContext context,
  String cardId,
  double total,
  String orderId,
) async {
  final points = pointsFor(total);
  if (cardId.isEmpty || points <= 0) return 0;
  while (true) {
    try {
      await callFunction('awardPoints', {
        'cardId': cardId,
        'amount': points,
        'referenceId': orderId,
      });
      try {
        await CustomerRepo.markPointsAwarded(orderId, points);
      } catch (_) {
        // The points are in; only the note on the sale is missing.
      }
      if (context.mounted) toast(context, '$points points added to $cardId');
      return points;
    } catch (e) {
      if (!context.mounted) return 0;
      final retry = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder:
            (context) => AlertDialog(
              title: const Text('Points not added'),
              content: Text(
                'The bill is saved, but $points points could not be added to '
                '$cardId: ${errorText(e)}',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('Skip'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('Try again'),
                ),
              ],
            ),
      );
      if (retry != true) return 0;
    }
  }
}
