import '../../analytics/models/sector_rotation.dart';
import 'market_intelligence_models.dart';

/// Detects deterministic transitions between consecutive sector rotation states.
class RotationTransitionAnalyzer {
  const RotationTransitionAnalyzer();

  RotationTransition classify({
    required String sectorCode,
    required SectorRotationState previous,
    required SectorRotationState current,
  }) {
    final RotationTransitionType transition;
    if (previous == SectorRotationState.insufficientData ||
        current == SectorRotationState.insufficientData) {
      transition = RotationTransitionType.unchanged;
    } else if (previous == current) {
      transition = current == SectorRotationState.leading
          ? RotationTransitionType.persistentLeader
          : RotationTransitionType.unchanged;
    } else if (current == SectorRotationState.leading) {
      transition = RotationTransitionType.enteringLeadership;
    } else if (previous == SectorRotationState.leading) {
      transition = RotationTransitionType.losingLeadership;
    } else if (current == SectorRotationState.improving) {
      transition = RotationTransitionType.recovering;
    } else if (current == SectorRotationState.weakening ||
        current == SectorRotationState.lagging) {
      transition = RotationTransitionType.deteriorating;
    } else {
      transition = RotationTransitionType.unchanged;
    }

    return RotationTransition(
      sectorCode: sectorCode,
      previousState: previous,
      currentState: current,
      transition: transition,
    );
  }
}
