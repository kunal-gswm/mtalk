import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../theme/app_motion.dart';

import '../../features/company/presentation/company_detail_screen.dart';
import '../../features/company/presentation/peer_comparison_screen.dart';
import '../../features/discovery/presentation/discover_screen.dart';
import '../../features/market/presentation/market_screen.dart';
import '../../features/news/presentation/news_screen.dart';
import '../../features/sectors/presentation/sector_detail_screen.dart';
import '../../features/sectors/presentation/sectors_screen.dart';
import '../../features/settings/presentation/settings_screen.dart';
import '../../features/watchlist/presentation/portfolio_research_screen.dart';
import '../../features/watchlist/presentation/saved_screen.dart';
import '../../shared/widgets/app_navigation_shell.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/market',
    routes: [
      GoRoute(
        path: '/settings',
        name: 'settings',
        pageBuilder: (context, state) => AppMotion.fadeSlidePage(
          state: state,
          child: const SettingsScreen(),
        ),
      ),
      GoRoute(
        path: '/sectors/:sectorId',
        name: 'sectorDetail',
        pageBuilder: (context, state) {
          final id = int.tryParse(state.pathParameters['sectorId'] ?? '') ?? 0;
          return AppMotion.fadeSlidePage(
            state: state,
            child: SectorDetailScreen(sectorId: id),
          );
        },
      ),
      GoRoute(
        path: '/company/:symbol',
        name: 'companyDetail',
        pageBuilder: (context, state) {
          final symbol = state.pathParameters['symbol'] ?? '';
          return AppMotion.fadeSlidePage(
            state: state,
            child: CompanyDetailScreen(symbol: symbol),
          );
        },
      ),
      GoRoute(
        path: '/compare',
        name: 'peerComparison',
        pageBuilder: (context, state) => AppMotion.fadeSlidePage(
          state: state,
          child: const PeerComparisonScreen(),
        ),
      ),
      GoRoute(
        path: '/portfolio',
        name: 'portfolioResearch',
        pageBuilder: (context, state) => AppMotion.fadeSlidePage(
          state: state,
          child: const PortfolioResearchScreen(),
        ),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return AppNavigationShell(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/market',
                name: 'market',
                pageBuilder: (context, state) =>
                    const NoTransitionPage(child: MarketScreen()),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/sectors',
                name: 'sectors',
                pageBuilder: (context, state) =>
                    const NoTransitionPage(child: SectorsScreen()),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/discover',
                name: 'discover',
                pageBuilder: (context, state) =>
                    const NoTransitionPage(child: DiscoverScreen()),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/news',
                name: 'news',
                pageBuilder: (context, state) =>
                    const NoTransitionPage(child: NewsScreen()),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/saved',
                name: 'saved',
                pageBuilder: (context, state) =>
                    const NoTransitionPage(child: SavedScreen()),
              ),
            ],
          ),
        ],
      ),
    ],
  );
});
